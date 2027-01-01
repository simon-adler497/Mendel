class_name PunnettModal
extends Control
## Neugestaltetes interaktives Kreuzungsquadrat (Punnett-Quadrat):
## - Schritt 1: Keimzellen (Gameten) am Rand per Allel-Chips selbst einsetzen (beliebige Reihenfolge!)
## - Schritt 2: Innenfelder gezielt über Allel-Chips kombinieren (kein blindes Durchklicken!)
##   mit leuchtender Eltern-Zeile (E1) und -Spalte (E2)
## - Optional "2x getrennte 4er" neben dem 16er-Quadrat bei 2 Merkmalen
## - Hypothesen-Umschalter (Homozygot vs. Heterozygot) bei Geheimnis-Tieren
## - Live-Zähler ("xN") der tatsächlich gezüchteten Nachkommen direkt in den Feldern!

signal punnett_completed()
signal closed()

var _parent_a: Dictionary = {}
var _parent_b: Dictionary = {}
var _chapter_mode: String = GeneticsEngine.CHAPTER_DOM_REC
var _allowed_traits: Array = ["coat"]
var _view_mode: String = "single" # "single" | "split_2x4" | "dihybrid_16"
var _trait_keys: Array = ["coat"]
var _mystery_assume_het: bool = true
var _offspring_list: Array = []

# Sub-Grids: Array von Dictionaries {trait_keys, grid_data, row_values, col_values, cell_values, row_btns, col_btns, cell_btns}
var _subgrids: Array = []
var _active_slot: Dictionary = {} # {grid_idx, kind ("row"|"col"|"cell"), r, c}
var _is_solved: bool = false

var _title_lbl: Label
var _subtitle_lbl: Label
var _mystery_bar: HBoxContainer
var _btn_hyp_homo: Button
var _btn_hyp_het: Button
var _mode_bar: HBoxContainer
var _grids_hbox: HBoxContainer
var _chip_prompt_lbl: Label
var _chip_bar: HFlowContainer
var _feedback_lbl: Label
var _result_lbl: RichTextLabel


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.12, 0.18, 0.58)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(820, 600)
	card.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.BG_CARD, UITheme.ACCENT_BLUE, 16, 2, 18, 16))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 9)
	card.add_child(vbox)

	# Kopfzeile
	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.text = "Kreuzungsquadrat (Allel-Baukasten)"
	_title_lbl.add_theme_font_size_override("font_size", 19)
	_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "X Schließen"
	close_btn.custom_minimum_size = Vector2(108, 34)
	close_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_lbl.add_theme_font_size_override("font_size", 13)
	_subtitle_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	vbox.add_child(_subtitle_lbl)

	# Hypothesen-Leiste für Geheimnis-Tiere (FF vs Ff)
	_mystery_bar = HBoxContainer.new()
	_mystery_bar.visible = false
	_mystery_bar.add_theme_constant_override("separation", 8)
	vbox.add_child(_mystery_bar)

	var mlbl := Label.new()
	mlbl.text = "Geheimnis-Hypothese testen:"
	mlbl.add_theme_font_size_override("font_size", 12)
	mlbl.add_theme_color_override("font_color", UITheme.ACCENT_ORANGE)
	_mystery_bar.add_child(mlbl)

	_btn_hyp_homo = Button.new()
	_btn_hyp_homo.text = "Annahme 1: Homozygot (FF)"
	_btn_hyp_homo.custom_minimum_size = Vector2(195, 32)
	_btn_hyp_homo.add_theme_font_size_override("font_size", 12)
	_btn_hyp_homo.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_mystery_assume_het = false
		_rebuild_all_grids()
	)
	_mystery_bar.add_child(_btn_hyp_homo)

	_btn_hyp_het = Button.new()
	_btn_hyp_het.text = "Annahme 2: Heterozygot (Ff)"
	_btn_hyp_het.custom_minimum_size = Vector2(195, 32)
	_btn_hyp_het.add_theme_font_size_override("font_size", 12)
	_btn_hyp_het.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_mystery_assume_het = true
		_rebuild_all_grids()
	)
	_mystery_bar.add_child(_btn_hyp_het)

	# Merkmals-Auswahlleiste (4er / 2x4er / 16er)
	_mode_bar = HBoxContainer.new()
	_mode_bar.add_theme_constant_override("separation", 6)
	vbox.add_child(_mode_bar)

	# Scrollbarer Bereich für 1 oder 2 Gitter
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(760, 260)
	vbox.add_child(scroll)

	var g_center := CenterContainer.new()
	g_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(g_center)

	_grids_hbox = HBoxContainer.new()
	_grids_hbox.add_theme_constant_override("separation", 22)
	_grids_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	g_center.add_child(_grids_hbox)

	# Interaktive Allel-Chip-Leiste (Baukasten!)
	var chip_panel := PanelContainer.new()
	chip_panel.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.93, 0.96, 1.0), UITheme.ACCENT_BLUE, 12, 1, 12, 8))
	vbox.add_child(chip_panel)

	var chip_v := VBoxContainer.new()
	chip_v.add_theme_constant_override("separation", 6)
	chip_panel.add_child(chip_v)

	_chip_prompt_lbl = Label.new()
	_chip_prompt_lbl.text = "Wähle ein Feld im Quadrat oder tippe einen Allel-Chip an:"
	_chip_prompt_lbl.add_theme_font_size_override("font_size", 13)
	_chip_prompt_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	chip_v.add_child(_chip_prompt_lbl)

	_chip_bar = HFlowContainer.new()
	_chip_bar.add_theme_constant_override("h_separation", 8)
	_chip_bar.add_theme_constant_override("v_separation", 6)
	chip_v.add_child(_chip_bar)

	# Feedback + Theoretische Verteilung
	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_feedback_lbl)

	_result_lbl = RichTextLabel.new()
	_result_lbl.fit_content = true
	_result_lbl.bbcode_enabled = true
	_result_lbl.custom_minimum_size = Vector2(0, 38)
	vbox.add_child(_result_lbl)

	# Aktionsleiste unten
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vbox.add_child(foot)

	var auto_btn := Button.new()
	auto_btn.text = "Hilfe: Ausfüllen"
	auto_btn.custom_minimum_size = Vector2(140, 38)
	auto_btn.pressed.connect(_auto_fill_all)
	foot.add_child(auto_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)

	var ok_btn := Button.new()
	ok_btn.text = "Zurück zur Zucht"
	ok_btn.custom_minimum_size = Vector2(160, 38)
	UITheme.style_primary_button(ok_btn, UITheme.ACCENT_GREEN)
	ok_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		visible = false
		closed.emit()
	)
	foot.add_child(ok_btn)


func open_for_parents(
	parent_a: Dictionary,
	parent_b: Dictionary,
	chapter_mode: String,
	_lang_mode: String,
	focus_traits: Array,
	offspring_list: Array = []
) -> void:
	_parent_a = parent_a
	_parent_b = parent_b
	_chapter_mode = chapter_mode
	_allowed_traits = focus_traits.duplicate() if focus_traits.size() > 0 else ["coat"]
	_offspring_list = offspring_list.duplicate()

	if _allowed_traits.size() >= 2:
		_view_mode = "split_2x4"
		_trait_keys = [str(_allowed_traits[0]), str(_allowed_traits[1])]
	else:
		_view_mode = "single"
		_trait_keys = [str(_allowed_traits[0])]

	_rebuild_mode_bar()
	_rebuild_all_grids()
	visible = true


func _rebuild_mode_bar() -> void:
	for ch in _mode_bar.get_children():
		ch.queue_free()

	var presets: Array = []
	if _allowed_traits.has("coat"):
		presets.append({"label": "Fellfarbe (4)", "mode": "single", "traits": ["coat"]})
	if _allowed_traits.has("ears"):
		presets.append({"label": "Ohren (4)", "mode": "single", "traits": ["ears"]})
	if _allowed_traits.has("tail"):
		presets.append({"label": "Schwanz (4)", "mode": "single", "traits": ["tail"]})
	if _allowed_traits.has("coat") and _allowed_traits.has("ears"):
		presets.append({"label": "2x getrennte 4er (einfach)", "mode": "split_2x4", "traits": ["coat", "ears"]})
		presets.append({"label": "Fell + Ohren (16)", "mode": "dihybrid_16", "traits": ["coat", "ears"]})
	if _allowed_traits.has("coat") and _allowed_traits.has("tail"):
		presets.append({"label": "Fell + Schwanz (16)", "mode": "dihybrid_16", "traits": ["coat", "tail"]})

	_mode_bar.visible = (presets.size() > 1)
	for p in presets:
		var btn := Button.new()
		btn.text = str(p["label"])
		btn.custom_minimum_size = Vector2(0, 32)
		btn.add_theme_font_size_override("font_size", 12)
		var pmode: String = str(p["mode"])
		var ptrs: Array = p["traits"]
		var is_cur: bool = (_view_mode == pmode and _trait_keys == ptrs)
		if is_cur:
			UITheme.style_primary_button(btn, UITheme.ACCENT_BLUE)
		btn.pressed.connect(func() -> void:
			AudioMgr.play_sfx("ui_click")
			_view_mode = pmode
			_trait_keys = ptrs.duplicate()
			_rebuild_mode_bar()
			_rebuild_all_grids()
		)
		_mode_bar.add_child(btn)


func _has_hidden_in_active_traits() -> bool:
	for tk in _trait_keys:
		if GeneticsEngine.is_trait_hidden(_parent_a, str(tk)) or GeneticsEngine.is_trait_hidden(_parent_b, str(tk)):
			return true
	return false


func _make_effective_parent(parent_data: Dictionary) -> Dictionary:
	var eff := parent_data.duplicate(true)
	for tk in _trait_keys:
		var t: String = str(tk)
		if GeneticsEngine.is_trait_hidden(parent_data, t):
			if _mystery_assume_het:
				eff["genotype"][t] = ["F", "f"] if t == "coat" else (["O", "o"] if t == "ears" else ["S", "s"])
			else:
				eff["genotype"][t] = ["F", "F"] if t == "coat" else (["O", "O"] if t == "ears" else ["S", "S"])
	return eff


func _rebuild_all_grids() -> void:
	for ch in _grids_hbox.get_children():
		ch.queue_free()
	_subgrids.clear()
	_is_solved = false

	var is_mystery := _has_hidden_in_active_traits()
	_mystery_bar.visible = is_mystery
	if is_mystery:
		if _mystery_assume_het:
			UITheme.style_primary_button(_btn_hyp_het, UITheme.ACCENT_ORANGE)
			_btn_hyp_homo.remove_theme_stylebox_override("normal")
			_btn_hyp_homo.remove_theme_color_override("font_color")
		else:
			UITheme.style_primary_button(_btn_hyp_homo, UITheme.ACCENT_ORANGE)
			_btn_hyp_het.remove_theme_stylebox_override("normal")
			_btn_hyp_het.remove_theme_color_override("font_color")

	var eff_a := _make_effective_parent(_parent_a)
	var eff_b := _make_effective_parent(_parent_b)

	var geno_a := GeneticsEngine.format_creature_genotype(_parent_a, _trait_keys)
	var geno_b := GeneticsEngine.format_creature_genotype(_parent_b, _trait_keys)
	_subtitle_lbl.text = "Eltern: E1 %s (%s)  x  E2 %s (%s) — Ziehe die Allel-Chips per Drag & Drop in die Felder (oder tippe sie an)!" % [
		str(_parent_a["name"]), geno_a, str(_parent_b["name"]), geno_b
	]

	var grid_trait_lists: Array = []
	if _view_mode == "split_2x4" and _trait_keys.size() >= 2:
		grid_trait_lists.append([str(_trait_keys[0])])
		grid_trait_lists.append([str(_trait_keys[1])])
	else:
		grid_trait_lists.append(_trait_keys.duplicate())

	for g_idx in range(grid_trait_lists.size()):
		var tlist: Array = grid_trait_lists[g_idx]
		_build_single_subgrid(g_idx, eff_a, eff_b, tlist)

	_feedback_lbl.text = "Tipp: Wähle unten einfach den passenden Allel-Chip für das gold markierte Feld!"
	_feedback_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_result_lbl.text = ""
	_advance_to_next_empty_slot()


func _build_single_subgrid(g_idx: int, eff_a: Dictionary, eff_b: Dictionary, tlist: Array) -> void:
	var gdata := GeneticsEngine.build_punnett_grid(eff_a, eff_b, _chapter_mode, tlist)
	var ga: Array = gdata["gametes_a"]
	var gb: Array = gdata["gametes_b"]
	var n_rows := ga.size()
	var n_cols := gb.size()

	var wrap := VBoxContainer.new()
	wrap.add_theme_constant_override("separation", 5)
	_grids_hbox.add_child(wrap)

	if _view_mode == "split_2x4":
		var tl := Label.new()
		var tname := "Fellfarbe" if str(tlist[0]) == "coat" else ("Ohrenform" if str(tlist[0]) == "ears" else "Schwanzform")
		tl.text = "%s (%s x %s)" % [
			tname,
			GeneticsEngine.format_creature_genotype(_parent_a, tlist),
			GeneticsEngine.format_creature_genotype(_parent_b, tlist),
		]
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.add_theme_font_size_override("font_size", 13)
		tl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
		wrap.add_child(tl)

	var gc := GridContainer.new()
	gc.columns = n_cols + 1
	gc.add_theme_constant_override("h_separation", 5)
	gc.add_theme_constant_override("v_separation", 5)
	wrap.add_child(gc)

	var compact := (n_cols > 2 or _view_mode == "split_2x4")
	var cell_sz := Vector2(106, 54) if compact else Vector2(146, 68)
	var hdr_sz := Vector2(106, 38) if compact else Vector2(146, 44)

	var sg := {
		"grid_idx": g_idx,
		"trait_keys": tlist,
		"grid_data": gdata,
		"row_values": [],
		"col_values": [],
		"cell_values": {},
		"row_btns": [],
		"col_btns": [],
		"cell_btns": {},
		"eff_a": eff_a,
		"eff_b": eff_b,
	}
	for _i in range(n_rows): sg["row_values"].append("")
	for _j in range(n_cols): sg["col_values"].append("")

	# Ecke oben links
	var corner := PanelContainer.new()
	corner.custom_minimum_size = hdr_sz
	corner.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.BG_PANEL_DARK, UITheme.BORDER_SOFT, 8, 1, 4, 4))
	var clbl := Label.new()
	clbl.text = "E1 \\ E2"
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clbl.add_theme_font_size_override("font_size", 12)
	corner.add_child(clbl)
	gc.add_child(corner)

	# Spaltenköpfe (E2) – Drop-Target!
	for c in range(n_cols):
		var b := PunnettDropButton.new()
		b.setup_drop(self, g_idx, "col", -1, c)
		b.custom_minimum_size = hdr_sz
		b.text = "E2: ?"
		b.add_theme_font_size_override("font_size", 12)
		var cc := c
		b.pressed.connect(func() -> void:
			AudioMgr.play_sfx("ui_click")
			_select_slot(g_idx, "col", -1, cc)
		)
		sg["col_btns"].append(b)
		gc.add_child(b)

	# Zeilen (E1 + Innenfelder) – Drop-Targets!
	for r in range(n_rows):
		var rb := PunnettDropButton.new()
		rb.setup_drop(self, g_idx, "row", r, -1)
		rb.custom_minimum_size = Vector2(hdr_sz.x, cell_sz.y)
		rb.text = "E1: ?"
		rb.add_theme_font_size_override("font_size", 12)
		var rr := r
		rb.pressed.connect(func() -> void:
			AudioMgr.play_sfx("ui_click")
			_select_slot(g_idx, "row", rr, -1)
		)
		sg["row_btns"].append(rb)
		gc.add_child(rb)

		for c in range(n_cols):
			var key := "%d_%d" % [r, c]
			var cb := PunnettDropButton.new()
			cb.setup_drop(self, g_idx, "cell", rr, c)
			cb.custom_minimum_size = cell_sz
			cb.text = "?"
			cb.add_theme_font_size_override("font_size", 11 if compact else 13)
			var cc := c
			cb.pressed.connect(func() -> void:
				AudioMgr.play_sfx("ui_click")
				_select_slot(g_idx, "cell", rr, cc)
			)
			sg["cell_btns"][key] = cb
			gc.add_child(cb)

	_subgrids.append(sg)


func _select_slot(g_idx: int, kind: String, r: int, c: int) -> void:
	_active_slot = {"grid_idx": g_idx, "kind": kind, "r": r, "c": c}
	_refresh_grid_visuals()
	_rebuild_chip_bar()


func _advance_to_next_empty_slot() -> void:
	# Zuerst leere Rand-Keimzellen (E1, dann E2), danach leere Innenfelder!
	for g_idx in range(_subgrids.size()):
		var sg: Dictionary = _subgrids[g_idx]
		var rvals: Array = sg["row_values"]
		for r in range(rvals.size()):
			if str(rvals[r]) == "":
				_select_slot(g_idx, "row", r, -1)
				return
		var cvals: Array = sg["col_values"]
		for c in range(cvals.size()):
			if str(cvals[c]) == "":
				_select_slot(g_idx, "col", -1, c)
				return
	for g_idx in range(_subgrids.size()):
		var sg: Dictionary = _subgrids[g_idx]
		var rvals: Array = sg["row_values"]
		var cvals: Array = sg["col_values"]
		var cell_vals: Dictionary = sg["cell_values"]
		for r in range(rvals.size()):
			for c in range(cvals.size()):
				var key := "%d_%d" % [r, c]
				if str(cell_vals.get(key, "")) == "":
					_select_slot(g_idx, "cell", r, c)
					return

	# Alles ausgefüllt!
	_active_slot = {}
	_refresh_grid_visuals()
	_rebuild_chip_bar()
	_on_all_cells_completed()


func _rebuild_chip_bar() -> void:
	for ch in _chip_bar.get_children():
		ch.queue_free()

	if _active_slot.is_empty():
		_chip_prompt_lbl.text = "Kreuzungsquadrat vollständig gelöst! Du kannst jetzt züchten und die Live-Zähler vergleichen."
		return

	var g_idx: int = int(_active_slot["grid_idx"])
	var kind: String = str(_active_slot["kind"])
	var r: int = int(_active_slot["r"])
	var c: int = int(_active_slot["c"])
	var sg: Dictionary = _subgrids[g_idx]
	var tlist: Array = sg["trait_keys"]

	if kind == "row" or kind == "col":
		var who := "E1 (%s)" % str(_parent_a["name"]) if kind == "row" else "E2 (%s)" % str(_parent_b["name"])
		var geno_s := GeneticsEngine.format_creature_genotype(sg["eff_a"] if kind == "row" else sg["eff_b"], tlist)
		_chip_prompt_lbl.text = "Schritt 1 (Keimzelle): Ziehe oder tippe die passende Erbanlage von %s [%s]:" % [who, geno_s]

		var chip_opts := _all_possible_gamete_chips(tlist)
		for chip_txt in chip_opts:
			var b := DraggableAlleleChip.new()
			b.setup_chip("header", chip_txt, UITheme.ACCENT_BLUE if kind == "row" else UITheme.ACCENT_ORANGE)
			b.custom_minimum_size = Vector2(78, 40)
			b.add_theme_font_size_override("font_size", 14)
			UITheme.style_primary_button(b, UITheme.ACCENT_BLUE if kind == "row" else UITheme.ACCENT_ORANGE)
			var chosen: String = chip_txt
			b.pressed.connect(func() -> void: _try_place_header_chip(g_idx, kind, r, c, chosen))
			_chip_bar.add_child(b)
	else:
		var rval := str(sg["row_values"][r])
		var cval := str(sg["col_values"][c])
		if rval == "" or cval == "":
			_chip_prompt_lbl.text = "Setze zuerst die beiden Rand-Keimzellen für diese Zeile (E1) und Spalte (E2) ein!"
			var fix_btn := Button.new()
			fix_btn.text = "Zur fehlenden Keimzelle springen"
			fix_btn.custom_minimum_size = Vector2(230, 38)
			UITheme.style_primary_button(fix_btn, UITheme.ACCENT_BLUE)
			fix_btn.pressed.connect(_advance_to_next_empty_slot)
			_chip_bar.add_child(fix_btn)
			return

		_chip_prompt_lbl.text = "Schritt 2 (Kombinieren): Ziehe oder tippe die passende Kombination für  E1 [%s] + E2 [%s]:" % [rval, cval]
		var combo_opts := _all_possible_cell_chips(sg, tlist)
		for combo_txt in combo_opts:
			var b := DraggableAlleleChip.new()
			b.setup_chip("cell", combo_txt, UITheme.ACCENT_BLUE)
			b.custom_minimum_size = Vector2(90, 40)
			b.add_theme_font_size_override("font_size", 13)
			var chosen: String = combo_txt
			b.pressed.connect(func() -> void: _try_place_cell_chip(g_idx, r, c, chosen))
			_chip_bar.add_child(b)


func _all_possible_gamete_chips(tlist: Array) -> Array[String]:
	var out: Array[String] = []
	if tlist.size() == 1:
		var tk: String = str(tlist[0])
		var raw := ["F", "f"] if tk == "coat" else (["O", "o"] if tk == "ears" else ["S", "s"])
		for a in raw:
			out.append(GeneticsEngine.format_allele(tk, a, _chapter_mode))
	elif tlist.size() == 2:
		var t1: String = str(tlist[0])
		var t2: String = str(tlist[1])
		var r1 := ["F", "f"] if t1 == "coat" else (["O", "o"] if t1 == "ears" else ["S", "s"])
		var r2 := ["F", "f"] if t2 == "coat" else (["O", "o"] if t2 == "ears" else ["S", "s"])
		for a in r1:
			for b in r2:
				out.append(GeneticsEngine.format_gamete([a, b], tlist, _chapter_mode))
	return out


func _all_possible_cell_chips(sg: Dictionary, tlist: Array) -> Array[String]:
	var out: Array[String] = []
	var seen: Dictionary = {}
	if tlist.size() == 1:
		var tk: String = str(tlist[0])
		var pairs := [["F", "F"], ["F", "f"], ["f", "f"]] if tk == "coat" else ([["O", "O"], ["O", "o"], ["o", "o"]] if tk == "ears" else [["S", "S"], ["S", "s"], ["s", "s"]])
		for p in pairs:
			out.append(GeneticsEngine.format_pair(tk, p, _chapter_mode, false))
		return out

	# Bei 2 Merkmalen alle im Gitter vorkommenden Genotypen + 1-2 sinnvolle Alternativen
	var cells: Array = sg["grid_data"]["cells"]
	for row in cells:
		for cell in row:
			var lbl := str(cell["genotype_label"])
			if not seen.has(lbl):
				seen[lbl] = true
				out.append(lbl)
	out.sort()
	return out


func _try_place_header_chip(g_idx: int, kind: String, r: int, c: int, chip_txt: String) -> void:
	var sg: Dictionary = _subgrids[g_idx]
	var tlist: Array = sg["trait_keys"]
	var expected_gametes: Array = sg["grid_data"]["gametes_a"] if kind == "row" else sg["grid_data"]["gametes_b"]
	var cur_vals: Array = sg["row_values"] if kind == "row" else sg["col_values"]
	var slot_idx := r if kind == "row" else c

	# Multi-Set der erwarteten Keimzellen-Strings berechnen (erlaubt freie Reihenfolge, z. B. F dann f ODER f dann F!)
	var needed: Dictionary = {}
	for g in expected_gametes:
		var s := GeneticsEngine.format_gamete(g, tlist, _chapter_mode)
		needed[s] = int(needed.get(s, 0)) + 1

	for i in range(cur_vals.size()):
		if i == slot_idx:
			continue
		var v := str(cur_vals[i])
		if v != "" and needed.has(v):
			needed[v] = int(needed[v]) - 1

	if int(needed.get(chip_txt, 0)) > 0:
		AudioMgr.play_sfx("select_pop")
		cur_vals[slot_idx] = chip_txt
		_feedback_lbl.text = "Super! Keimzelle '%s' eingesetzt." % chip_txt
		_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN)
		_advance_to_next_empty_slot()
	else:
		AudioMgr.play_sfx("plush_bounce")
		_feedback_lbl.text = "Das passt nicht ganz: Prüfe den Genotyp des Elternteils – dieses Allel ist hier nicht (mehr) übrig!"
		_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_RED)


func _compute_expected_combo(tlist: Array, row_gamete_txt: String, col_gamete_txt: String) -> Dictionary:
	# Parst die beiden gewählten Rand-Keimzellen zurück in rohe Allele und bildet kanonisches Paar
	var ga := _parse_gamete_txt(tlist, row_gamete_txt)
	var gb := _parse_gamete_txt(tlist, col_gamete_txt)
	var geno := {
		"coat": _parent_a["genotype"]["coat"].duplicate(),
		"ears": _parent_a["genotype"]["ears"].duplicate(),
		"tail": _parent_a["genotype"]["tail"].duplicate(),
	}
	var parts: Array[String] = []
	for i in range(tlist.size()):
		var tk: String = str(tlist[i])
		var pair := GeneticsEngine.canonical_pair(tk, str(ga[i]), str(gb[i]))
		geno[tk] = pair
		parts.append(GeneticsEngine.format_pair(tk, pair, _chapter_mode, false))
	var pheno := GeneticsEngine.calculate_phenotype(geno, _chapter_mode)
	return {"label": " ".join(parts), "phenotype": pheno, "genotype": geno}


func _parse_gamete_txt(tlist: Array, txt: String) -> Array:
	var res: Array = []
	var rem := txt
	for tk in tlist:
		var t: String = str(tk)
		if t == "coat":
			if rem.begins_with("F¹") or rem.begins_with("FB"):
				res.append("F")
				rem = rem.substr(2)
			elif rem.begins_with("F²") or rem.begins_with("FG"):
				res.append("f")
				rem = rem.substr(2)
			elif rem.begins_with("F"):
				res.append("F")
				rem = rem.substr(1)
			else:
				res.append("f")
				rem = rem.substr(1)
		elif t == "ears":
			res.append("O" if rem.begins_with("O") else "o")
			rem = rem.substr(1)
		else:
			res.append("S" if rem.begins_with("S") else "s")
			rem = rem.substr(1)
	return res


func _try_place_cell_chip(g_idx: int, r: int, c: int, chip_txt: String) -> void:
	var sg: Dictionary = _subgrids[g_idx]
	var tlist: Array = sg["trait_keys"]
	var rval := str(sg["row_values"][r])
	var cval := str(sg["col_values"][c])
	var exp := _compute_expected_combo(tlist, rval, cval)
	if chip_txt == str(exp["label"]):
		AudioMgr.play_sfx("select_pop")
		var key := "%d_%d" % [r, c]
		sg["cell_values"][key] = chip_txt
		_feedback_lbl.text = "Richtig kombiniert: %s + %s = %s!" % [rval, cval, chip_txt]
		_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN)
		_advance_to_next_empty_slot()
	else:
		AudioMgr.play_sfx("plush_bounce")
		_feedback_lbl.text = "Noch nicht ganz: Schau auf die markierte Zeile E1 (%s) und Spalte E2 (%s)!" % [rval, cval]
		_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_RED)


func _refresh_grid_visuals() -> void:
	var act_g := int(_active_slot.get("grid_idx", -1))
	var act_kind := str(_active_slot.get("kind", ""))
	var act_r := int(_active_slot.get("r", -1))
	var act_c := int(_active_slot.get("c", -1))

	for g_idx in range(_subgrids.size()):
		var sg: Dictionary = _subgrids[g_idx]
		var tlist: Array = sg["trait_keys"]
		var rvals: Array = sg["row_values"]
		var cvals: Array = sg["col_values"]
		var rbtns: Array = sg["row_btns"]
		var cbtns: Array = sg["col_btns"]
		var cell_vals: Dictionary = sg["cell_values"]
		var cell_btns: Dictionary = sg["cell_btns"]

		# Live-Zähler pro Genotyp-Label (nur wenn alle Felder gelöst)
		var live_counts := _count_offspring_by_label(tlist)

		for r in range(rbtns.size()):
			var rb: Button = rbtns[r]
			var v := str(rvals[r])
			rb.text = "E1: " + (v if v != "" else "?")
			var is_hl: bool = (g_idx == act_g and ((act_kind == "row" and act_r == r) or (act_kind == "cell" and act_r == r)))
			var bg := Color(1.0, 0.93, 0.65) if is_hl else (Color(0.78, 0.89, 1.0) if v != "" else Color(0.90, 0.95, 1.0))
			var bd := UITheme.ACCENT_GOLD if is_hl else UITheme.ACCENT_BLUE
			rb.add_theme_stylebox_override("normal", UITheme.make_box(bg, bd, 8, 3 if is_hl else 2, 4, 4))

		for c in range(cbtns.size()):
			var cb: Button = cbtns[c]
			var v := str(cvals[c])
			cb.text = "E2: " + (v if v != "" else "?")
			var is_hl: bool = (g_idx == act_g and ((act_kind == "col" and act_c == c) or (act_kind == "cell" and act_c == c)))
			var bg := Color(1.0, 0.93, 0.65) if is_hl else (Color(1.0, 0.88, 0.72) if v != "" else Color(1.0, 0.95, 0.86))
			var bd := UITheme.ACCENT_GOLD if is_hl else UITheme.ACCENT_ORANGE
			cb.add_theme_stylebox_override("normal", UITheme.make_box(bg, bd, 8, 3 if is_hl else 2, 4, 4))

		for r in range(rvals.size()):
			for c in range(cvals.size()):
				var key := "%d_%d" % [r, c]
				var btn: Button = cell_btns[key]
				var val := str(cell_vals.get(key, ""))
				var is_active: bool = (g_idx == act_g and act_kind == "cell" and act_r == r and act_c == c)
				if val == "":
					btn.text = "?"
					var bg := Color(1.0, 0.96, 0.82) if is_active else Color(1, 1, 1)
					var bd := UITheme.ACCENT_GOLD if is_active else UITheme.BORDER_SOFT
					btn.add_theme_stylebox_override("normal", UITheme.make_box(bg, bd, 8, 3 if is_active else 1, 4, 3))
					btn.add_theme_color_override("font_color", UITheme.TEXT_DARK)
				else:
					var combo := _compute_expected_combo(tlist, str(rvals[r]), str(cvals[c]))
					var st := _style_for_pheno(combo["phenotype"], tlist)
					var hit_n: int = int(live_counts.get(val, 0))
					var cnt_tag := (" [x%d]" % hit_n) if (_offspring_list.size() > 0) else ""
					btn.text = "%s%s\n%s" % [val, cnt_tag, str(st["badge"])]
					var bg: Color = st["bg"]
					var bd: Color = UITheme.ACCENT_GOLD if is_active else bg.darkened(0.28)
					btn.add_theme_stylebox_override("normal", UITheme.make_box(bg, bd, 8, 3 if is_active else 2, 4, 3))
					btn.add_theme_color_override("font_color", st["text_col"])
					btn.add_theme_color_override("font_hover_color", st["text_col"])


func _count_offspring_by_label(tlist: Array) -> Dictionary:
	var counts: Dictionary = {}
	for child in _offspring_list:
		var lbl := GeneticsEngine.format_creature_genotype(child, tlist, true)
		counts[lbl] = int(counts.get(lbl, 0)) + 1
	return counts


func _style_for_pheno(pheno: Dictionary, tlist: Array) -> Dictionary:
	var badges: Array[String] = []
	var bg := Color(0.92, 0.95, 0.98)
	var text_col := UITheme.TEXT_DARK

	if tlist.has("coat"):
		var ck := str(pheno["coat"])
		badges.append(GeneticsEngine.coat_short_label(ck))
		match ck:
			"blue":
				bg = Color(0.24, 0.54, 0.86, 1.0)
				text_col = Color(1, 1, 1, 1)
			"yellow":
				bg = Color(0.95, 0.80, 0.28, 1.0)
				text_col = UITheme.TEXT_DARK
			"green":
				bg = Color(0.26, 0.68, 0.46, 1.0)
				text_col = Color(1, 1, 1, 1)
			"spotted":
				bg = Color(0.66, 0.76, 0.50, 1.0)
				text_col = UITheme.TEXT_DARK
	if tlist.has("ears"):
		var ek := str(pheno["ears"])
		badges.append("Spitz" if ek == "pointy" else "Rund")
	if tlist.has("tail"):
		var tk := str(pheno["tail"])
		badges.append("Busch." if tk == "bushy" else "Glatt")

	return {"bg": bg, "text_col": text_col, "badge": " · ".join(badges)}


func _on_all_cells_completed() -> void:
	if not _is_solved:
		_is_solved = true
		AudioMgr.play_sfx("predict_correct")
		punnett_completed.emit()
	_feedback_lbl.text = "Stark gelöst! Alle Felder stimmen – klicke auf 'Zurück zur Zucht' und vergleiche Theorie & Realität!"
	_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN)
	_show_distribution_summary()


func _auto_fill_all() -> void:
	AudioMgr.play_sfx("select_pop")
	for sg in _subgrids:
		var tlist: Array = sg["trait_keys"]
		var ga: Array = sg["grid_data"]["gametes_a"]
		var gb: Array = sg["grid_data"]["gametes_b"]
		for r in range(ga.size()):
			sg["row_values"][r] = GeneticsEngine.format_gamete(ga[r], tlist, _chapter_mode)
		for c in range(gb.size()):
			sg["col_values"][c] = GeneticsEngine.format_gamete(gb[c], tlist, _chapter_mode)
		for r in range(ga.size()):
			for c in range(gb.size()):
				var combo := _compute_expected_combo(tlist, str(sg["row_values"][r]), str(sg["col_values"][c]))
				sg["cell_values"]["%d_%d" % [r, c]] = str(combo["label"])
	_active_slot = {}
	_refresh_grid_visuals()
	_rebuild_chip_bar()
	_on_all_cells_completed()


func _check_solution() -> void:
	# Kompatibilitäts-Helfer (wird auch im Smoke-Test aufgerufen)
	if _is_solved:
		_on_all_cells_completed()


func _show_distribution_summary() -> void:
	var lines: Array[String] = []
	for sg in _subgrids:
		var tlist: Array = sg["trait_keys"]
		var counts: Dictionary = sg["grid_data"]["counts"]
		var total: int = int(sg["grid_data"]["total"])
		var parts: Array[String] = []
		for k in counts.keys():
			var cnt: int = int(counts[k])
			var pct := int(round(float(cnt) * 100.0 / float(maxi(1, total))))
			parts.append("[b]%s[/b]: %d/%d (%d %%)" % [_format_pheno_key(str(k), tlist), cnt, total, pct])
		lines.append("[b]Theoretische Verteilung:[/b] " + " · ".join(parts))
	_result_lbl.text = "\n".join(lines)


func _format_pheno_key(pkey: String, tlist: Array) -> String:
	var segs := pkey.split("|")
	var out: Array[String] = []
	for i in range(mini(segs.size(), tlist.size())):
		var tk := str(tlist[i])
		var val := str(segs[i])
		if tk == "coat":
			out.append(GeneticsEngine.coat_short_label(val))
		elif tk == "ears":
			out.append("Spitz" if val == "pointy" else "Rund")
		elif tk == "tail":
			out.append("Buschig" if val == "bushy" else "Glatt")
	return " + ".join(out)


func handle_drop_on_slot(g_idx: int, kind: String, r: int, c: int, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var d: Dictionary = data
	var chip_kind: String = str(d.get("kind", ""))
	var chip_txt: String = str(d.get("text", ""))
	if kind == "row" or kind == "col":
		if chip_kind == "header":
			_try_place_header_chip(g_idx, kind, r, c, chip_txt)
	elif kind == "cell":
		if chip_kind == "cell":
			var sg: Dictionary = _subgrids[g_idx]
			if str(sg["row_values"][r]) == "" or str(sg["col_values"][c]) == "":
				AudioMgr.play_sfx("ui_click")
				_feedback_lbl.text = "Ziehe zuerst die beiden Rand-Keimzellen für E1 und E2 in diese Zeile/Spalte!"
				_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_ORANGE)
				return
			_try_place_cell_chip(g_idx, r, c, chip_txt)


class DraggableAlleleChip extends Button:
	var chip_kind: String = "cell"
	var chip_text: String = ""
	var chip_color: Color = UITheme.ACCENT_BLUE

	func setup_chip(kind: String, txt: String, col: Color) -> void:
		chip_kind = kind
		chip_text = txt
		chip_color = col
		text = txt

	func _get_drag_data(_at_position: Vector2) -> Variant:
		var prev := PanelContainer.new()
		prev.add_theme_stylebox_override("panel", UITheme.make_box(chip_color, chip_color.darkened(0.25), 10, 2, 14, 8))
		var lbl := Label.new()
		lbl.text = chip_text
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", Color(1, 1, 1, 1))
		prev.add_child(lbl)
		set_drag_preview(prev)
		return {"kind": chip_kind, "text": chip_text}


class PunnettDropButton extends Button:
	var _owner_modal: PunnettModal
	var _g_idx: int = 0
	var _kind: String = "cell"
	var _r: int = -1
	var _c: int = -1

	func setup_drop(modal: PunnettModal, g_idx: int, kind: String, r: int, c: int) -> void:
		_owner_modal = modal
		_g_idx = g_idx
		_kind = kind
		_r = r
		_c = c

	func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
		if not (data is Dictionary):
			return false
		var ck: String = str((data as Dictionary).get("kind", ""))
		if _kind == "row" or _kind == "col":
			return ck == "header"
		return ck == "cell"

	func _drop_data(_at_position: Vector2, data: Variant) -> void:
		if _owner_modal != null:
			_owner_modal.handle_drop_on_slot(_g_idx, _kind, _r, _c, data)
