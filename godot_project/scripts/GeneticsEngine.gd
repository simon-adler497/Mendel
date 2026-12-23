class_name GeneticsEngine
extends RefCounted
## Wissenschaftlich saubere Mendel-Genetik-Engine für 3 unabhängige diploide Merkmale:
## - Fellfarbe (kapitelabhängig: dominant_recessive, intermediate, codominant)
## - Ohrenform (O = Spitz dominant, o = Rund rezessiv)
## - Schwanzform (S = Buschig dominant, s = Glatt rezessiv)

const CHAPTER_DOM_REC := "dominant_recessive"
const CHAPTER_INTERMEDIATE := "intermediate"
const CHAPTER_CODOMINANT := "codominant"

const COLOR_BLUE := Color(0.176, 0.490, 0.824, 1.0)    # #2D7DD2
const COLOR_YELLOW := Color(0.957, 0.769, 0.188, 1.0)  # #F4C430
const COLOR_GREEN := Color(0.224, 0.663, 0.420, 1.0)   # #39A96B

const CREATURE_NAMES := [
	"Fluffi", "Milo", "Pips", "Kira", "Bobo", "Nala", "Lumi", "Tiko",
	"Momo", "Zuzu", "Piko", "Suri", "Nori", "Keks", "Fips", "Lotti",
	"Wuschel", "Bina", "Tobi", "Jule", "Oskar", "Mina", "Poldi", "Rosi"
]


static func canonical_pair(trait_key: String, a1: String, a2: String) -> Array:
	## Sortiert ein Allelpaar konsistent (dominantes bzw. erstes Allel vorne).
	if trait_key == "coat":
		if a1 == "F" or a2 == "F":
			return ["F", "F"] if (a1 == "F" and a2 == "F") else ["F", "f"]
		return ["f", "f"]
	elif trait_key == "ears":
		if a1 == "O" or a2 == "O":
			return ["O", "O"] if (a1 == "O" and a2 == "O") else ["O", "o"]
		return ["o", "o"]
	elif trait_key == "tail":
		if a1 == "S" or a2 == "S":
			return ["S", "S"] if (a1 == "S" and a2 == "S") else ["S", "s"]
		return ["s", "s"]
	return [a1, a2]


static func make_creature(
	id: int,
	cname: String,
	coat_pair: Array,
	ears_pair: Array,
	tail_pair: Array,
	chapter_mode: String,
	gen_num: int = 0,
	parent_a_id: int = -1,
	parent_b_id: int = -1,
	hidden_traits: Array = [],
	spot_seed: float = -1.0
) -> Dictionary:
	var g_coat := canonical_pair("coat", str(coat_pair[0]), str(coat_pair[1]))
	var g_ears := canonical_pair("ears", str(ears_pair[0]), str(ears_pair[1]))
	var g_tail := canonical_pair("tail", str(tail_pair[0]), str(tail_pair[1]))
	var geno := {"coat": g_coat, "ears": g_ears, "tail": g_tail}
	var pheno := calculate_phenotype(geno, chapter_mode)
	var gen_label := "P" if gen_num <= 0 else "F%d" % gen_num
	var actual_seed := spot_seed if spot_seed >= 0.0 else float((id * 37) % 97) * 0.37 + 0.5
	return {
		"id": id,
		"name": cname if cname != "" else "%s #%d" % [CREATURE_NAMES[id % CREATURE_NAMES.size()], id],
		"generation": gen_label,
		"gen_num": gen_num,
		"parent_a_id": parent_a_id,
		"parent_b_id": parent_b_id,
		"genotype": geno,
		"phenotype": pheno,
		"chapter_mode": chapter_mode,
		"is_genotype_hidden": hidden_traits.size() > 0,
		"hidden_traits": hidden_traits.duplicate(),
		"diagnosed_traits": {},
		"spot_seed": actual_seed,
		"archived": false,
	}


static func calculate_phenotype(genotype: Dictionary, chapter_mode: String) -> Dictionary:
	var c_pair: Array = genotype.get("coat", ["F", "F"])
	var e_pair: Array = genotype.get("ears", ["O", "O"])
	var t_pair: Array = genotype.get("tail", ["S", "S"])

	var has_big_f: bool = (str(c_pair[0]) == "F" or str(c_pair[1]) == "F")
	var has_small_f: bool = (str(c_pair[0]) == "f" or str(c_pair[1]) == "f")

	var coat_pheno := "blue"
	if has_big_f and not has_small_f:
		coat_pheno = "blue"
	elif not has_big_f and has_small_f:
		coat_pheno = "yellow"
	else:
		# Heterozygot (F + f) -> abhängig vom Kapitel-Erbgang!
		match chapter_mode:
			CHAPTER_INTERMEDIATE:
				coat_pheno = "green"
			CHAPTER_CODOMINANT:
				coat_pheno = "spotted"
			_:
				coat_pheno = "blue"

	var ears_pheno: String = "pointy" if (str(e_pair[0]) == "O" or str(e_pair[1]) == "O") else "round"
	var tail_pheno: String = "bushy" if (str(t_pair[0]) == "S" or str(t_pair[1]) == "S") else "smooth"

	return {
		"coat": coat_pheno,
		"ears": ears_pheno,
		"tail": tail_pheno,
	}


static func breed(
	parent_a: Dictionary,
	parent_b: Dictionary,
	chapter_mode: String,
	next_id: int,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var r := rng
	if r == null:
		r = RandomNumberGenerator.new()
		r.randomize()

	var ga: Dictionary = parent_a["genotype"]
	var gb: Dictionary = parent_b["genotype"]

	var child_coat := canonical_pair("coat", str(ga["coat"][r.randi_range(0, 1)]), str(gb["coat"][r.randi_range(0, 1)]))
	var child_ears := canonical_pair("ears", str(ga["ears"][r.randi_range(0, 1)]), str(gb["ears"][r.randi_range(0, 1)]))
	var child_tail := canonical_pair("tail", str(ga["tail"][r.randi_range(0, 1)]), str(gb["tail"][r.randi_range(0, 1)]))

	var next_gen := maxi(int(parent_a.get("gen_num", 0)), int(parent_b.get("gen_num", 0))) + 1
	var cname := "%s #%d" % [CREATURE_NAMES[next_id % CREATURE_NAMES.size()], next_id]
	return make_creature(
		next_id,
		cname,
		child_coat,
		child_ears,
		child_tail,
		chapter_mode,
		next_gen,
		int(parent_a["id"]),
		int(parent_b["id"]),
		[],
		r.randf_range(0.5, 45.0)
	)


static func format_allele(trait_key: String, allele: String, chapter_mode: String) -> String:
	if allele == "?":
		return "?"
	if trait_key == "coat":
		match chapter_mode:
			CHAPTER_INTERMEDIATE:
				return "F¹" if allele == "F" else "F²"
			CHAPTER_CODOMINANT:
				return "Fᴮ" if allele == "F" else "Fᴳ"
			_:
				return allele
	return allele


static func format_pair(trait_key: String, pair: Array, chapter_mode: String, hide_second: bool = false) -> String:
	var a1 := format_allele(trait_key, str(pair[0]), chapter_mode)
	var a2 := "?" if hide_second else format_allele(trait_key, str(pair[1]), chapter_mode)
	return a1 + a2


static func is_trait_hidden(creature: Dictionary, trait_key: String) -> bool:
	if not bool(creature.get("is_genotype_hidden", false)):
		return false
	var hidden: Array = creature.get("hidden_traits", [])
	var diagnosed: Dictionary = creature.get("diagnosed_traits", {})
	return hidden.has(trait_key) and not bool(diagnosed.get(trait_key, false))


static func format_creature_genotype(creature: Dictionary, traits_to_show: Array = ["coat", "ears", "tail"], reveal_all: bool = false) -> String:
	var mode: String = str(creature.get("chapter_mode", CHAPTER_DOM_REC))
	var geno: Dictionary = creature["genotype"]
	var parts: Array[String] = []
	for t in traits_to_show:
		var hide := (not reveal_all) and is_trait_hidden(creature, t)
		parts.append(format_pair(t, geno[t], mode, hide))
	return " ".join(parts)


static func is_homozygous(pair: Array) -> bool:
	return str(pair[0]) == str(pair[1])


static func zygosity_label(pair: Array, lang_mode: String) -> String:
	var homo := is_homozygous(pair)
	if lang_mode == "forscher":
		return "homozygot" if homo else "heterozygot"
	return "reinerbig" if homo else "mischerbig"


static func coat_label(coat_key: String, lang_mode: String = "entdecker") -> String:
	match coat_key:
		"blue":
			return "Blau"
		"yellow":
			return "Gelb"
		"green":
			return "Grün (Mischfarbe)" if lang_mode == "entdecker" else "Grün (intermediär)"
		"spotted":
			return "Blau-Gelb gefleckt" if lang_mode == "entdecker" else "Blau-Gelb gefleckt (kodominant)"
		_:
			return coat_key


static func coat_short_label(coat_key: String) -> String:
	match coat_key:
		"blue": return "Blau"
		"yellow": return "Gelb"
		"green": return "Grün"
		"spotted": return "Gefleckt"
		_: return coat_key


static func coat_symbol(coat_key: String) -> String:
	match coat_key:
		"blue": return "●"
		"yellow": return "★"
		"green": return "◆"
		"spotted": return "◐"
		_: return "●"


static func coat_color(coat_key: String) -> Color:
	match coat_key:
		"blue": return COLOR_BLUE
		"yellow": return COLOR_YELLOW
		"green": return COLOR_GREEN
		"spotted": return Color(0.55, 0.62, 0.45, 1.0)
		_: return COLOR_BLUE


static func ears_label(ears_key: String) -> String:
	return "Spitze Ohren" if ears_key == "pointy" else "Runde Ohren"


static func ears_symbol(ears_key: String) -> String:
	return "▲" if ears_key == "pointy" else "◯"


static func tail_label(tail_key: String) -> String:
	return "Buschiger Schwanz" if tail_key == "bushy" else "Glatter Schwanz"


static func tail_symbol(tail_key: String) -> String:
	return "✿" if tail_key == "bushy" else "—"


static func phenotype_summary(pheno: Dictionary, _lang_mode: String = "entdecker") -> String:
	return "%s %s · %s %s · %s %s" % [
		coat_symbol(pheno["coat"]),
		coat_short_label(pheno["coat"]),
		ears_symbol(pheno["ears"]),
		ears_label(pheno["ears"]),
		tail_symbol(pheno["tail"]),
		tail_label(pheno["tail"]),
	]


static func get_gametes(genotype: Dictionary, trait_keys: Array) -> Array:
	## Erzeugt die 2 (monohybrid) bzw. 4 (dihybrid) Keimzellen-Kombinationen.
	if trait_keys.size() == 1:
		var t: String = trait_keys[0]
		var p: Array = genotype[t]
		return [[str(p[0])], [str(p[1])]]
	elif trait_keys.size() == 2:
		var t1: String = trait_keys[0]
		var t2: String = trait_keys[1]
		var p1: Array = genotype[t1]
		var p2: Array = genotype[t2]
		var res: Array = []
		for a in p1:
			for b in p2:
				res.append([str(a), str(b)])
		return res
	return []


static func format_gamete(gamete: Array, trait_keys: Array, chapter_mode: String) -> String:
	var s := ""
	for i in range(trait_keys.size()):
		s += format_allele(str(trait_keys[i]), str(gamete[i]), chapter_mode)
	return s


static func build_punnett_grid(
	parent_a: Dictionary,
	parent_b: Dictionary,
	chapter_mode: String,
	trait_keys: Array
) -> Dictionary:
	## Erstellt das exakte 2x2- oder 4x4-Kreuzungsquadrat inkl. theoretischer Verteilung.
	var gametes_a := get_gametes(parent_a["genotype"], trait_keys)
	var gametes_b := get_gametes(parent_b["genotype"], trait_keys)
	var cells: Array = []
	var counts: Dictionary = {}
	var total := gametes_a.size() * gametes_b.size()

	for r in range(gametes_a.size()):
		var row: Array = []
		for c in range(gametes_b.size()):
			var cell_geno := {
				"coat": parent_a["genotype"]["coat"].duplicate(),
				"ears": parent_a["genotype"]["ears"].duplicate(),
				"tail": parent_a["genotype"]["tail"].duplicate(),
			}
			var label_parts: Array[String] = []
			for i in range(trait_keys.size()):
				var tk: String = trait_keys[i]
				var pair := canonical_pair(tk, str(gametes_a[r][i]), str(gametes_b[c][i]))
				cell_geno[tk] = pair
				label_parts.append(format_pair(tk, pair, chapter_mode, false))

			var pheno := calculate_phenotype(cell_geno, chapter_mode)
			var key_parts: Array[String] = []
			for tk in trait_keys:
				key_parts.append(str(pheno[tk]))
			var pheno_key := "|".join(key_parts)
			counts[pheno_key] = int(counts.get(pheno_key, 0)) + 1

			row.append({
				"genotype_label": " ".join(label_parts),
				"genotype": cell_geno,
				"phenotype": pheno,
				"pheno_key": pheno_key,
			})
		cells.append(row)

	var distribution: Dictionary = {}
	for k in counts.keys():
		distribution[k] = float(counts[k]) / float(maxi(1, total))

	return {
		"trait_keys": trait_keys.duplicate(),
		"gametes_a": gametes_a,
		"gametes_b": gametes_b,
		"cells": cells,
		"counts": counts,
		"distribution": distribution,
		"total": total,
	}


static func compute_single_trait_distribution(
	parent_a: Dictionary,
	parent_b: Dictionary,
	chapter_mode: String,
	trait_key: String
) -> Dictionary:
	var grid := build_punnett_grid(parent_a, parent_b, chapter_mode, [trait_key])
	return grid["distribution"]


static func compute_target_probability(
	parent_a: Dictionary,
	parent_b: Dictionary,
	chapter_mode: String,
	target_pheno: Dictionary
) -> float:
	## Berechnet die exakte theoretische Wahrscheinlichkeit (0.0..1.0) für eine beliebige
	## Teilmenge von Phänotyp-Merkmalen (1, 2 oder alle 3 Merkmale unabhängig multipliziert).
	var prob := 1.0
	for tk in target_pheno.keys():
		var dist := compute_single_trait_distribution(parent_a, parent_b, chapter_mode, str(tk))
		prob *= float(dist.get(str(target_pheno[tk]), 0.0))
	return prob


static func fraction_text_for_percent(pct: int) -> String:
	match pct:
		0: return "0 von 4"
		25: return "1 von 4"
		50: return "2 von 4"
		75: return "3 von 4"
		100: return "4 von 4"
		_: return "%d %%" % pct


static func has_recessive_skip(creature_id: int, all_creatures: Dictionary, trait_key: String) -> bool:
	## Prüft, ob ein rezessives Merkmal bei `creature_id` auftritt, während beide Eltern
	## das dominante Merkmal zeigten (Generationen-Übersprung!).
	if not all_creatures.has(creature_id):
		return false
	var c: Dictionary = all_creatures[creature_id]
	var pa_id: int = int(c.get("parent_a_id", -1))
	var pb_id: int = int(c.get("parent_b_id", -1))
	if not all_creatures.has(pa_id) or not all_creatures.has(pb_id):
		return false
	var pa: Dictionary = all_creatures[pa_id]
	var pb: Dictionary = all_creatures[pb_id]
	var rec_val := "yellow" if trait_key == "coat" else ("round" if trait_key == "ears" else "smooth")
	var dom_val := "blue" if trait_key == "coat" else ("pointy" if trait_key == "ears" else "bushy")
	if str(c["phenotype"][trait_key]) == rec_val:
		if str(pa["phenotype"][trait_key]) == dom_val and str(pb["phenotype"][trait_key]) == dom_val:
			return true
	return false
