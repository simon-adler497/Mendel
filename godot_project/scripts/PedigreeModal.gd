class_name PedigreeModal
extends Control
## Grafische Stammbaum-Ansicht (2-3 Generationen: P -> F1 -> F2):
## - Zeichnet farbige Mini-Badges, bekannte oder F?-Genotypen & Verbindungslinien
## - Klick auf einen Vorfahren wählt diesen direkt im Diorama aus
## - Hebt automatisch hervor, wenn ein rezessives Merkmal eine Generation überspringt!

signal ancestor_selected(creature_id: int)
signal closed()

var _title_lbl: Label
var _skip_banner: PanelContainer
var _skip_lbl: Label
var _canvas: PedigreeCanvas


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(760, 480)
	var sb := UITheme.make_box(Color(1.0, 1.0, 1.0, 1.0), Color(0.84, 0.88, 0.92, 1.0), 18, 1, 20, 18)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 20
	sb.shadow_offset = Vector2(0, 8)
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.text = "Stammbaum (P -> F1 -> F2)"
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "X Schließen"
	close_btn.custom_minimum_size = Vector2(110, 36)
	close_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	# Automatisches Highlight bei Generationen-Übersprung eines rezessiven Merkmals
	_skip_banner = PanelContainer.new()
	_skip_banner.add_theme_stylebox_override("panel", UITheme.make_box(Color(1.0, 0.95, 0.80), UITheme.ACCENT_GOLD, 10, 2, 12, 8))
	_skip_banner.visible = false
	_skip_lbl = Label.new()
	_skip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_skip_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_skip_banner.add_child(_skip_lbl)
	vbox.add_child(_skip_banner)

	var hint := Label.new()
	hint.text = "Tipp: Klicke auf einen Vorfahren im Stammbaum, um ihn direkt auszuwählen!"
	hint.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	hint.add_theme_font_size_override("font_size", 13)
	vbox.add_child(hint)

	_canvas = PedigreeCanvas.new()
	_canvas.custom_minimum_size = Vector2(740, 360)
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.node_clicked.connect(func(cid: int) -> void:
		AudioMgr.play_sfx("select_pop")
		visible = false
		ancestor_selected.emit(cid)
	)
	vbox.add_child(_canvas)


func open_for_creature(creature_id: int, all_creatures_dict: Dictionary, _lang_mode: String, visible_traits: Array = ["coat", "ears", "tail"]) -> void:
	if not all_creatures_dict.has(creature_id):
		return
	var focus: Dictionary = all_creatures_dict[creature_id]
	_title_lbl.text = "Stammbaum von %s (%s)" % [str(focus["name"]), str(focus["generation"])]

	# Prüfen auf Generationen-Übersprung (nur für sichtbare Merkmale des Auftrags!)
	var skips: Array[String] = []
	var check_ids: Array[int] = [creature_id]
	var pa_id := int(focus.get("parent_a_id", -1))
	var pb_id := int(focus.get("parent_b_id", -1))
	if all_creatures_dict.has(pa_id): check_ids.append(pa_id)
	if all_creatures_dict.has(pb_id): check_ids.append(pb_id)

	var skipped_node_ids: Dictionary = {}
	for cid in check_ids:
		for tk in visible_traits:
			if GeneticsEngine.has_recessive_skip(cid, all_creatures_dict, str(tk)):
				skipped_node_ids[cid] = true
				var tname := "Gelbes Fell" if tk == "coat" else ("Runde Ohren" if tk == "ears" else "Glatter Schwanz")
				var cname := str(all_creatures_dict[cid]["name"])
				skips.append("Generationen-Übersprung erkannt bei %s: Rezessiver Phänotyp „%s“ aus zwei heterozygoten Konduktor-Eltern!" % [cname, tname])

	_skip_banner.visible = not skips.is_empty()
	if not skips.is_empty():
		_skip_lbl.text = skips[0]

	_canvas.set_pedigree(creature_id, all_creatures_dict, skipped_node_ids, visible_traits)
	visible = true


class PedigreeCanvas extends Control:
	signal node_clicked(creature_id: int)

	var _focus_id: int = -1
	var _all: Dictionary = {}
	var _skipped_ids: Dictionary = {}
	var _visible_traits: Array = ["coat", "ears", "tail"]
	var _rects: Array = [] # [{id, rect, creature, role}]

	func set_pedigree(focus_id: int, all_dict: Dictionary, skipped_ids: Dictionary, visible_traits: Array = ["coat", "ears", "tail"]) -> void:
		_focus_id = focus_id
		_all = all_dict
		_skipped_ids = skipped_ids
		_visible_traits = visible_traits
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			for entry in _rects:
				if (entry["rect"] as Rect2).has_point(event.position):
					node_clicked.emit(int(entry["id"]))
					return

	func _draw() -> void:
		_rects.clear()
		if not _all.has(_focus_id):
			return
		var font := ThemeDB.fallback_font
		var w := size.x
		var h := size.y
		draw_rect(Rect2(0, 0, w, h), Color(0.96, 0.98, 0.99), true)
		draw_rect(Rect2(0, 0, w, h), UITheme.BORDER_SOFT, false, 1.0)

		var focus: Dictionary = _all[_focus_id]
		var pa_id := int(focus.get("parent_a_id", -1))
		var pb_id := int(focus.get("parent_b_id", -1))
		var has_parents := _all.has(pa_id) and _all.has(pb_id)

		var gp_ids: Array[int] = [-1, -1, -1, -1]
		var has_gp := false
		if has_parents:
			var pa: Dictionary = _all[pa_id]
			var pb: Dictionary = _all[pb_id]
			gp_ids = [
				int(pa.get("parent_a_id", -1)),
				int(pa.get("parent_b_id", -1)),
				int(pb.get("parent_a_id", -1)),
				int(pb.get("parent_b_id", -1)),
			]
			for gid in gp_ids:
				if _all.has(gid):
					has_gp = true

		var card_w := 152.0
		var card_h := 72.0
		var y_gp := 22.0
		var y_par := 134.0 if has_gp else 48.0
		var y_foc := 252.0 if has_gp else (205.0 if has_parents else 130.0)

		# Ebenen-Beschriftungen links
		if has_gp:
			draw_string(font, Vector2(10, y_gp + 40), "P / Großeltern", HORIZONTAL_ALIGNMENT_LEFT, 100, 11, UITheme.TEXT_MUTED)
		if has_parents:
			draw_string(font, Vector2(10, y_par + 40), "Eltern", HORIZONTAL_ALIGNMENT_LEFT, 100, 11, UITheme.TEXT_MUTED)
		draw_string(font, Vector2(10, y_foc + 40), "Auswahl", HORIZONTAL_ALIGNMENT_LEFT, 100, 11, UITheme.ACCENT_BLUE)

		var cx := w * 0.5 + 32.0
		var r_focus := Rect2(cx - card_w * 0.5, y_foc, card_w, card_h)

		# Großeltern zeichnen + Linien zu Eltern
		var r_pa := Rect2(cx - 175.0 - card_w * 0.5, y_par, card_w, card_h)
		var r_pb := Rect2(cx + 175.0 - card_w * 0.5, y_par, card_w, card_h)

		if has_gp:
			var gp_xs := [cx - 260.0, cx - 90.0, cx + 90.0, cx + 260.0]
			var gp_w := 142.0
			for i in range(4):
				var gid := gp_ids[i]
				if _all.has(gid):
					var gr := Rect2(gp_xs[i] - gp_w * 0.5, y_gp, gp_w, card_h)
					var target_r := r_pa if i < 2 else r_pb
					_draw_connector(gr, target_r)
					_draw_node_card(gr, _all[gid], false)

		if has_parents:
			_draw_connector(r_pa, r_focus)
			_draw_connector(r_pb, r_focus)
			_draw_node_card(r_pa, _all[pa_id], false)
			_draw_node_card(r_pb, _all[pb_id], false)
		else:
			draw_string(font, Vector2(0, y_foc - 28), "Starttier (Generation P – keine Vorfahren im Gehege)", HORIZONTAL_ALIGNMENT_CENTER, w, 13, UITheme.TEXT_MUTED)

		_draw_node_card(r_focus, focus, true)

	func _draw_connector(from_r: Rect2, to_r: Rect2) -> void:
		var p1 := Vector2(from_r.position.x + from_r.size.x * 0.5, from_r.end.y)
		var p2 := Vector2(to_r.position.x + to_r.size.x * 0.5, to_r.position.y)
		var mid_y := (p1.y + p2.y) * 0.5
		var col := Color(0.42, 0.52, 0.62, 0.85)
		draw_line(p1, Vector2(p1.x, mid_y), col, 2.2)
		draw_line(Vector2(p1.x, mid_y), Vector2(p2.x, mid_y), col, 2.2)
		draw_line(Vector2(p2.x, mid_y), p2, col, 2.2)

	func _draw_node_card(rect: Rect2, cdata: Dictionary, is_focus: bool) -> void:
		var font := ThemeDB.fallback_font
		var cid := int(cdata["id"])
		var is_skip := _skipped_ids.has(cid)
		var border := UITheme.ACCENT_GOLD if is_skip else (UITheme.ACCENT_BLUE if is_focus else UITheme.BORDER_SOFT)
		var bg := Color(1.0, 0.98, 0.90) if is_skip else (Color(0.92, 0.96, 1.0) if is_focus else Color(1, 1, 1))
		draw_rect(rect, bg, true)
		draw_rect(rect, border, false, 2.5 if (is_focus or is_skip) else 1.5)

		# Farb-/Muster-Badge links
		var sw := Rect2(rect.position.x + 8, rect.position.y + 12, 22, 22)
		var coat := str(cdata["phenotype"]["coat"])
		if coat == "spotted":
			draw_rect(sw, GeneticsEngine.COLOR_BLUE, true)
			draw_circle(Vector2(sw.position.x + 7, sw.position.y + 8), 5.0, GeneticsEngine.COLOR_YELLOW)
			draw_circle(Vector2(sw.position.x + 16, sw.position.y + 15), 5.0, GeneticsEngine.COLOR_YELLOW)
		else:
			draw_rect(sw, GeneticsEngine.coat_color(coat), true)
		draw_rect(sw, Color(0.2, 0.2, 0.25, 0.6), false, 1.2)

		# Name + Generation
		var title := "%s (%s)" % [str(cdata["name"]), str(cdata["generation"])]
		draw_string(font, Vector2(rect.position.x + 36, rect.position.y + 22), title, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 42, 12, UITheme.TEXT_DARK)
		# Genotyp (nur sichtbare Merkmale, respektiert F?)
		var gtxt := GeneticsEngine.format_creature_genotype(cdata, _visible_traits)
		draw_string(font, Vector2(rect.position.x + 36, rect.position.y + 39), gtxt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 42, 11, UITheme.ACCENT_BLUE)
		# Phänotyp (nur sichtbare Merkmale)
		var pheno: Dictionary = cdata["phenotype"]
		var pp: Array[String] = []
		if _visible_traits.has("coat"):
			pp.append(GeneticsEngine.coat_short_label(coat))
		if _visible_traits.has("ears"):
			pp.append("Spitz" if str(pheno["ears"]) == "pointy" else "Rund")
		if _visible_traits.has("tail"):
			pp.append("Buschig" if str(pheno["tail"]) == "bushy" else "Glatt")
		var ptxt := " · ".join(pp)
		draw_string(font, Vector2(rect.position.x + 8, rect.position.y + 60), ptxt, HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 16, 11, UITheme.TEXT_MUTED)

		_rects.append({"id": cid, "rect": rect})
