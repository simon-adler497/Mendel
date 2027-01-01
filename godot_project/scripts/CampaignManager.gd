class_name CampaignManager
extends RefCounted
## Verwaltet Kapitel, Freischaltungen, alle 12 Bestellaufträge, Sterne-Bewertung,
## Sprachmodus ('entdecker' / 'forscher'), Lehrkraft-Schalter und lokales Speichern.

const DATA_PATH := "res://data/game_data.json"
const SAVE_PATH := "user://mendels_kreaturen_save.json"

var data: Dictionary = {}
var chapters: Array = []
var customers: Dictionary = {}
var orders: Array = []

# Persistenter Zustand
var language_mode: String = "forscher" # Nur noch Forscher-Modus aktiv
var predictions_enabled: bool = true
var teacher_unlock_all: bool = false
var has_completed_tutorial: bool = false
var order_stars: Dictionary = {} # order_id -> int (1..3)
var reflection_notes: Dictionary = {} # chapter_id -> Array[String]
var total_predictions: int = 0
var correct_predictions: int = 0

# Laufender Auftrags-/Sitzungszustand
var game_mode: String = "campaign" # "campaign" | "free_lab"
var active_chapter_id: String = GeneticsEngine.CHAPTER_DOM_REC
var active_order_id: String = "ord_01"

var current_order_breedings: int = 0
var current_order_used_punnett: bool = false
var current_order_prediction_hit: bool = false
var current_order_used_hint: bool = false
var current_order_completed_popup_shown: bool = false

# Persistenter Freies-Labor-Bestand (nach Kapitel getrennt)
var free_lab_rosters: Dictionary = {}


func load_all() -> void:
	var f := FileAccess.open(DATA_PATH, FileAccess.READ)
	if f != null:
		var parsed = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			data = parsed
			chapters = data.get("chapters", [])
			customers = data.get("customers", {})
			orders = data.get("orders", [])
	load_save()


func get_chapter(chapter_id: String) -> Dictionary:
	for ch in chapters:
		if str(ch["id"]) == chapter_id:
			return ch
	return chapters[0] if chapters.size() > 0 else {}


func get_order(order_id: String) -> Dictionary:
	for o in orders:
		if str(o["id"]) == order_id:
			return o
	return orders[0] if orders.size() > 0 else {}


func get_orders_for_chapter(chapter_id: String) -> Array:
	var list: Array = []
	for o in orders:
		if str(o["chapter"]) == chapter_id:
			list.append(o)
	return list


func get_completed_count_in_chapter(chapter_id: String) -> int:
	var n := 0
	for o in get_orders_for_chapter(chapter_id):
		if int(order_stars.get(str(o["id"]), 0)) > 0:
			n += 1
	return n


func is_chapter_unlocked(chapter_id: String) -> bool:
	if teacher_unlock_all:
		return true
	var ch := get_chapter(chapter_id)
	var prev: String = str(ch.get("unlock_after_chapter", ""))
	var req: int = int(ch.get("unlock_required_orders", 0))
	if prev == "" or req <= 0:
		return true
	return get_completed_count_in_chapter(prev) >= req


func chapter_unlock_hint(chapter_id: String) -> String:
	var ch := get_chapter(chapter_id)
	var prev: String = str(ch.get("unlock_after_chapter", ""))
	var req: int = int(ch.get("unlock_required_orders", 0))
	var have := get_completed_count_in_chapter(prev)
	var prev_idx := 1 if prev == GeneticsEngine.CHAPTER_DOM_REC else 2
	return "Schließe %d Aufträge in Kapitel %d ab (%d/%d) – oder aktiviere den Lehrkraft-Schalter." % [req, prev_idx, have, req]


func is_order_unlocked(order_id: String) -> bool:
	if teacher_unlock_all:
		return true
	var order_item := get_order(order_id)
	var ch_id := str(order_item.get("chapter", ""))
	if not is_chapter_unlocked(ch_id):
		return false
	var ch_orders := get_orders_for_chapter(ch_id)
	for i in range(ch_orders.size()):
		if str(ch_orders[i]["id"]) == order_id:
			if i == 0:
				return true
			var prev_id := str(ch_orders[i - 1]["id"])
			return int(order_stars.get(prev_id, 0)) > 0
	return false


func order_unlock_hint(order_id: String) -> String:
	var order_item := get_order(order_id)
	var ch_orders := get_orders_for_chapter(str(order_item.get("chapter", "")))
	for i in range(ch_orders.size()):
		if str(ch_orders[i]["id"]) == order_id and i > 0:
			return "Schließe zuerst Auftrag %d ab!" % int(ch_orders[i - 1]["number"])
	return ""


func get_total_stars() -> int:
	var s := 0
	for k in order_stars.keys():
		s += int(order_stars[k])
	return s


func get_max_stars() -> int:
	return orders.size() * 3


func get_text(dict: Dictionary, base_key: String) -> String:
	var k := "%s_%s" % [base_key, language_mode]
	if dict.has(k):
		return str(dict[k])
	return str(dict.get("%s_entdecker" % base_key, ""))


func is_punnett_required_for_active_order() -> bool:
	if teacher_unlock_all or game_mode != "campaign":
		return false
	var order_item := get_order(active_order_id)
	return bool(order_item.get("punnett_required", false))


func reset_order_tracking() -> void:
	current_order_breedings = 0
	current_order_used_punnett = false
	current_order_prediction_hit = false
	current_order_used_hint = false
	current_order_completed_popup_shown = false


func create_starter_creatures_for_order(order_id: String, start_id: int = 1) -> Array:
	var order_item := get_order(order_id)
	var ch_id := str(order_item.get("chapter", GeneticsEngine.CHAPTER_DOM_REC))
	var result: Array = []
	var cid := start_id
	for s in order_item.get("starters", []):
		var hidden: Array = s.get("hidden_traits", [])
		result.append(GeneticsEngine.make_creature(
			cid,
			str(s["name"]),
			s["coat"],
			s["ears"],
			s["tail"],
			ch_id,
			0,
			-1,
			-1,
			hidden,
			float(cid) * 1.9 + 0.7
		))
		cid += 1
	return result


func create_default_free_lab_creatures(chapter_id: String, start_id: int = 1) -> Array:
	return [
		GeneticsEngine.make_creature(start_id, "Blau-Spitz", ["F", "F"], ["O", "O"], ["S", "S"], chapter_id, 0, -1, -1, [], 1.5),
		GeneticsEngine.make_creature(start_id + 1, "Gelb-Rund", ["f", "f"], ["o", "o"], ["s", "s"], chapter_id, 0, -1, -1, [], 3.2),
		GeneticsEngine.make_creature(start_id + 2, "Misch-Profi", ["F", "f"], ["O", "o"], ["S", "s"], chapter_id, 0, -1, -1, [], 5.7),
	]


func evaluate_order_goal(order_id: String, creatures: Array) -> Dictionary:
	## Prüft das Auftragsziel und gibt {completed: bool, progress_text: String} zurück.
	var order_item := get_order(order_id)
	var goal: Dictionary = order_item.get("goal", {})
	var gtype: String = str(goal.get("type", ""))

	match gtype:
		"count_generation_match":
			var min_gen: int = int(goal.get("min_gen", 1))
			var min_count: int = int(goal.get("min_count", 1))
			var req_p: Dictionary = goal.get("required_phenotype", {})
			var req_het: bool = bool(goal.get("require_heterozygous_coat", false))
			var found := 0
			for c in creatures:
				if int(c.get("gen_num", 0)) < min_gen:
					continue
				if _matches_pheno(c["phenotype"], req_p):
					if not req_het or not GeneticsEngine.is_homozygous(c["genotype"]["coat"]):
						found += 1
			return {
				"completed": found >= min_count,
				"progress_text": "Fortschritt: %d / %d passende Nachkommen" % [mini(found, min_count), min_count],
			}

		"breed_phenotype":
			var min_gen: int = int(goal.get("min_gen", 1))
			var min_count: int = int(goal.get("min_count", 1))
			var req_p: Dictionary = goal.get("required_phenotype", {})
			var found := 0
			for c in creatures:
				if int(c.get("gen_num", 0)) < min_gen:
					continue
				if _matches_pheno(c["phenotype"], req_p):
					found += 1
			return {
				"completed": found >= min_count,
				"progress_text": "Fortschritt: %d / %d Wunsch-Plüschi gezüchtet" % [mini(found, min_count), min_count],
			}

		"all_coat_phenotypes":
			var min_gen: int = int(goal.get("min_gen", 1))
			var req_coats: Array = goal.get("required_coats", [])
			var seen: Dictionary = {}
			for c in creatures:
				if int(c.get("gen_num", 0)) < min_gen:
					continue
				var coat := str(c["phenotype"]["coat"])
				if req_coats.has(coat):
					seen[coat] = true
			var parts: Array[String] = []
			for rc in req_coats:
				var mark := "OK" if seen.has(rc) else "-"
				parts.append("%s %s" % [mark, GeneticsEngine.coat_short_label(str(rc))])
			return {
				"completed": seen.size() >= req_coats.size(),
				"progress_text": "Nachgewiesen: " + " · ".join(parts),
			}

		"diagnose_mystery":
			var mname: String = str(goal.get("mystery_name", ""))
			var req_traits: Array = goal.get("traits", [])
			var solved := 0
			for c in creatures:
				if str(c.get("name", "")) == mname:
					var diag: Dictionary = c.get("diagnosed_traits", {})
					for tk in req_traits:
						if bool(diag.get(tk, false)):
							solved += 1
					break
			return {
				"completed": solved >= req_traits.size(),
				"progress_text": "Diagnose: %d / %d Merkmale entlarvt (Steckbrief öffnen)" % [solved, req_traits.size()],
			}

	return {"completed": false, "progress_text": ""}


func _matches_pheno(pheno: Dictionary, req: Dictionary) -> bool:
	for k in req.keys():
		if str(pheno.get(k, "")) != str(req[k]):
			return false
	return true


func compute_stars_for_current_order() -> int:
	var order_item := get_order(active_order_id)
	var stars := 1 # 1 Stern: Auftrag erfüllt
	if current_order_used_punnett or current_order_prediction_hit:
		stars += 1 # +1 Stern: Kreuzungsquadrat genutzt oder Vorhersage getroffen
	var target_b := int(order_item.get("target_breedings_star", 3))
	if not current_order_used_hint and current_order_breedings <= target_b + 1:
		stars += 1 # +1 Stern: Effizient & ohne Voll-Tipp gelöst
	return clampi(stars, 1, 3)


func record_order_completion(order_id: String, stars: int) -> bool:
	## Speichert Bestwert. Gibt true zurück, falls dadurch ein neues Kapitel freigeschaltet wurde.
	var ch2_before := is_chapter_unlocked(GeneticsEngine.CHAPTER_INTERMEDIATE)
	var ch3_before := is_chapter_unlocked(GeneticsEngine.CHAPTER_CODOMINANT)

	var prev := int(order_stars.get(order_id, 0))
	order_stars[order_id] = maxi(prev, stars)
	save_state()

	var ch2_after := is_chapter_unlocked(GeneticsEngine.CHAPTER_INTERMEDIATE)
	var ch3_after := is_chapter_unlocked(GeneticsEngine.CHAPTER_CODOMINANT)
	return (not ch2_before and ch2_after) or (not ch3_before and ch3_after)


func save_state() -> void:
	var payload := {
		"language_mode": language_mode,
		"predictions_enabled": predictions_enabled,
		"teacher_unlock_all": teacher_unlock_all,
		"has_completed_tutorial": has_completed_tutorial,
		"order_stars": order_stars,
		"reflection_notes": reflection_notes,
		"total_predictions": total_predictions,
		"correct_predictions": correct_predictions,
		"free_lab_rosters": free_lab_rosters,
		"muted": AudioMgr.muted if AudioMgr != null else false,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))


func load_save() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return
	language_mode = "forscher"
	predictions_enabled = bool(parsed.get("predictions_enabled", true))
	teacher_unlock_all = bool(parsed.get("teacher_unlock_all", false))
	has_completed_tutorial = bool(parsed.get("has_completed_tutorial", false))
	order_stars = parsed.get("order_stars", {})
	reflection_notes = parsed.get("reflection_notes", {})
	total_predictions = int(parsed.get("total_predictions", 0))
	correct_predictions = int(parsed.get("correct_predictions", 0))
	free_lab_rosters = parsed.get("free_lab_rosters", {})
	if AudioMgr != null and parsed.has("muted"):
		AudioMgr.set_muted(bool(parsed["muted"]))


func reset_all_progress() -> void:
	order_stars.clear()
	reflection_notes.clear()
	free_lab_rosters.clear()
	total_predictions = 0
	correct_predictions = 0
	teacher_unlock_all = false
	has_completed_tutorial = false
	active_chapter_id = GeneticsEngine.CHAPTER_DOM_REC
	active_order_id = "ord_01"
	reset_order_tracking()
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	save_state()
