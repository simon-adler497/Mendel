class_name PunnettModal
extends Control
## Zentriertes, aufgeräumtes Kreuzungsquadrat (Punnett-Quadrat):
## - Dunkler Hintergrund (rgba(0,0,0,0.55)) + kompakte zentrierte weiße Karte mit Schatten
## - Eltern-Anzeige mit echten Farbpunkten, farblich kodierte Drag-&-Drop-Allel-Chips
## - Jedes gelöste Feld zeigt Genotyp + gezeichneten Farbpunkt + Phänotyp (+ Live-Zähler)
## - "Fertig & Züchten!" erst grün & aktiv, wenn alle Felder korrekt gelöst sind.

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

var _subgrids: Array = []
var _active_slot: Dictionary = {}
var _is_solved: bool = false

var _parents_row: HBoxContainer
var _mystery_bar: HBoxContainer
var _btn_hyp_homo: Button
var _btn_hyp_het: Button
var _mode_bar: HBoxContainer
var _grids_hbox: HBoxContainer
var _chip_prompt_lbl: Label
var _chip_bar: HFlowContainer
var _status_lbl: Label
var _btn_done: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _make_card_style() -> StyleBoxFlat:
	var sb := UITheme.make_box(Color(1.0, 1.0, 1.0, 1.0), Color(0.84, 0.88, 0.92, 1.0), 18, 1, 22, 18)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 20
	sb.shadow_offset = Vector2(0, 8)
	return sb


func _build_ui() -> void:
	# Abgedunkelter Vollbild-Hintergrund (rgba(0,0,0,0.55))
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Sauber zentrierter Container (erst add_child, DANN Preset -> garantiert exakt mittig!)
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(680, 0)
	card.add_theme_stylebox_override("panel", _make_card_style())
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	card.add_child(vbox)

	# Kopfzeile: Titel links, schlichtes X rechts
	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "Kreuzungsquadrat"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.tooltip_text = "Abbrechen"
	close_btn.custom_minimum_size = Vector2(36, 36)
	close_btn.add_theme_font_size_override("font_size", 15)
	close_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	# Kompakte Eltern-Anzeige mit echten Farbpunkten (E1 x E2)
	_parents_row = HBoxContainer.new()
	_parents_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_parents_row.add_theme_constant_override("separation", 8)
	vbox.add_child(_parents_row)

	# Hypothesen-Leiste (nur bei Geheimnis-Tieren sichtbar)
	_mystery_bar = HBoxContainer.new()
	_mystery_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_mystery_bar.visible = false
	_mystery_bar.add_theme_constant_override("separation", 8)
	vbox.add_child(_mystery_bar)

	var mlbl := Label.new()
	mlbl.text = "Hypothese:"
	mlbl.add_theme_font_size_override("font_size", 12)
	mlbl.add_theme_color_override("font_color", UITheme.ACCENT_ORANGE)
	_mystery_bar.add_child(mlbl)

	_btn_hyp_homo = Button.new()
	_btn_hyp_homo.text = "Homozygot (FF)"
	_btn_hyp_homo.custom_minimum_size = Vector2(148, 30)
	_btn_hyp_homo.add_theme_font_size_override("font_size", 12)
	_btn_hyp_homo.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_mystery_assume_het = false
		_rebuild_all_grids()
	)
	_mystery_bar.add_child(_btn_hyp_homo)

	_btn_hyp_het = Button.new()
	_btn_hyp_het.text = "Heterozygot (Ff)"
	_btn_hyp_het.custom_minimum_size = Vector2(148, 30)
	_btn_hyp_het.add_theme_font_size_override("font_size", 12)
	_btn_hyp_het.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_mystery_assume_het = true
		_rebuild_all_grids()
	)
	_mystery_bar.add_child(_btn_hyp_het)

	# Modus-Leiste (nur sichtbar bei >= 2 Merkmalen)
	_mode_bar = HBoxContainer.new()
	_mode_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	_mode_bar.add_theme_constant_override("separation", 6)
	vbox.add_child(_mode_bar)

	# Kompaktes Quadrat (kein leerer Riesen-Leerraum darunter!)
	var g_center := CenterContainer.new()
	vbox.add_child(g_center)

	_grids_hbox = HBoxContainer.new()
	_grids_hbox.add_theme_constant_override("separation", 18)
	_grids_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	g_center.add_child(_grids_hbox)

	# Eine einzige klare Anweisungszeile + farbige Allel-Chips direkt darunter
	var chip_panel := PanelContainer.new()
	chip_panel.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.96, 0.975, 0.995), Color(0.82, 0.88, 0.94), 12, 1, 14, 10))
	vbox.add_child(chip_panel)

	var chip_v := VBoxContainer.new()
	chip_v.add_theme_constant_override("separation", 8)
	chip_panel.add_child(chip_v)

	_chip_prompt_lbl = Label.new()
	_chip_prompt_lbl.text = ""
	_chip_prompt_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chip_prompt_lbl.add_theme_font_size_override("font_size", 13)
	_chip_prompt_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	chip_v.add_child(_chip_prompt_lbl)

	_chip_bar = HFlowContainer.new()
	_chip_bar.add_theme_constant_override("h_separation", 8)
	_chip_bar.add_theme_constant_override("v_separation", 6)
	chip_v.add_child(_chip_bar)

	# Fußzeile: Hilfe links | kurzes Erfolgs-Feedback Mitte | "Fertig & Züchten!" rechts
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vbox.add_child(foot)

	var auto_btn := Button.new()
	auto_btn.text = "Hilfe"
	auto_btn.custom_minimum_size = Vector2(78, 40)
	auto_btn.pressed.connect(_auto_fill_all)
	foot.add_child(auto_btn)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_lbl.add_theme_font_size_override("font_size", 13)
	foot.add_child(_status_lbl)

	_btn_done = Button.new()
	_btn_done.text = "Fertig & Züchten!"
	_btn_done.custom_minimum_size = Vector2(168, 40)
	_btn_done.disabled = true
	_btn_done.pressed.connect(func() -> void:
		AudioMgr.play_sfx("select_pop")
		visible = false
		closed.emit()
	)
	foot.add_child(_btn_done)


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

	_rebuild_parents_row()
	_rebuild_mode_bar()
	_rebuild_all_grids()
	visible = true


func _rebuild_parents_row() -> void:
	for ch in _parents_row.get_children():
		ch.queue_free()

	_add_parent_pill(_parents_row, "E1", _parent_a)
	var xl := Label.new()
	xl.text = "x"
	xl.add_theme_font_size_override("font_size", 16)
	xl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_parents_row.add_child(xl)
	_add_parent_pill(_parents_row, "E2", _parent_b)


func _add_parent_pill(host: HBoxContainer, tag: String, c: Dictionary) -> void:
	var pill := PanelContainer.new()
	var bd := UITheme.ACCENT_BLUE if tag == "E1" else UITheme.ACCENT_ORANGE
	pill.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.98, 0.985, 0.995), bd, 10, 1, 10, 5))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	pill.add_child(row)

	var dot := CoatDotControl.new()
	dot.coat_key = str(c["phenotype"]["coat"])
	dot.custom_minimum_size = Vector2(14, 14)
	row.add_child(dot)

	var lbl := Label.new()
	lbl.text = "%s %s (%s)" % [tag, str(c["name"]), GeneticsEngine.format_creature_genotype(c, _trait_keys)]
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	row.add_child(lbl)
	host.add_child(pill)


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
		presets.append({"label": "2x getrennte 4er", "mode": "split_2x4", "traits": ["coat", "ears"]})
		presets.append({"label": "Fell + Ohren (16)", "mode": "dihybrid_16", "traits": ["coat", "ears"]})
	if _allowed_traits.has("coat") and _allowed_traits.has("tail"):
		presets.append({"label": "Fell + Schwanz (16)", "mode": "dihybrid_16", "traits": ["coat", "tail"]})

	_mode_bar.visible = (presets.size() > 1)
	for p in presets:
		var btn := Button.new()
		btn.text = str(p["label"])
		btn.custom_minimum_size = Vector2(0, 30)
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
			_rebuild_parents_row()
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
	_update_done_button(false)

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

	var grid_trait_lists: Array = []
	if _view_mode == "split_2x4" and _trait_keys.size() >= 2:
		grid_trait_lists.append([str(_trait_keys[0])])
		grid_trait_lists.append([str(_trait_keys[1])])
	else:
		grid_trait_lists.append(_trait_keys.duplicate())

	for g_idx in range(grid_trait_lists.size()):
		var tlist: Array = grid_trait_lists[g_idx]
		_build_single_subgrid(g_idx, eff_a, eff_b, tlist)

	_status_lbl.text = ""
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
		tl.text = tname
		tl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tl.add_theme_font_size_override("font_size", 13)
		tl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
		wrap.add_child(tl)

	var gc := GridContainer.new()
	gc.columns = n_cols + 1
	gc.add_theme_constant_override("h_separation", 6)
	gc.add_theme_constant_override("v_separation", 6)
	wrap.add_child(gc)

	var compact := (n_cols > 2 or _view_mode == "split_2x4")
	var cell_sz := Vector2(98, 52) if compact else Vector2(142, 66)
	var hdr_sz := Vector2(98, 36) if compact else Vector2(142, 42)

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

	var corner := PanelContainer.new()
	corner.custom_minimum_size = hdr_sz
	corner.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.95, 0.96, 0.98), UITheme.BORDER_SOFT, 8, 1, 4, 4))
	var clbl := Label.new()
	clbl.text = "E1 \\ E2"
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clbl.add_theme_font_size_override("font_size", 12)
	corner.add_child(clbl)
	gc.add_child(corner)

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

	_active_slot = {}
	_refresh_grid_visuals()
	_rebuild_chip_bar()
	_on_all_cells_completed()


func _chip_style_for_allele(txt: String, tlist: Array) -> Dictionary:
	## Färbt Allel-Chips passend zum Merkmal (F blau, f gelb/gold, Grün/Gefleckt entsprechend!)
	if tlist.has("coat"):
		if txt == "F" or txt == "F¹" or txt == "FB" or txt.begins_with("FF") or txt.begins_with("F¹F¹") or txt.begins_with("FBFB"):
			return {"bg": GeneticsEngine.COLOR_BLUE, "fg": Color(1, 1, 1, 1)}
		elif txt == "f" or txt == "F²" or txt == "FG" or txt.begins_with("ff") or txt.begins_with("F²F²") or txt.begins_with("FGFG"):
			return {"bg": GeneticsEngine.COLOR_YELLOW, "fg": UITheme.TEXT_DARK}
		elif txt.begins_with("F¹F²"):
			return {"bg": GeneticsEngine.COLOR_GREEN, "fg": Color(1, 1, 1, 1)}
		elif txt.begins_with("FBFG"):
			return {"bg": Color(0.58, 0.72, 0.44, 1.0), "fg": UITheme.TEXT_DARK}
		elif txt.begins_with("Ff"):
			return {"bg": GeneticsEngine.COLOR_BLUE.lightened(0.08), "fg": Color(1, 1, 1, 1)}
	return {"bg": UITheme.ACCENT_BLUE, "fg": Color(1, 1, 1, 1)}


func _rebuild_chip_bar() -> void:
	for ch in _chip_bar.get_children():
		ch.queue_free()

	if _active_slot.is_empty():
		_chip_prompt_lbl.text = "Alle Felder ausgefüllt! Klicke unten rechts auf „Fertig & Züchten!“."
		return

	var g_idx: int = int(_active_slot["grid_idx"])
	var kind: String = str(_active_slot["kind"])
	var r: int = int(_active_slot["r"])
	var c: int = int(_active_slot["c"])
	var sg: Dictionary = _subgrids[g_idx]
	var tlist: Array = sg["trait_keys"]

	if kind == "row" or kind == "col":
		var who := "E1 %s" % str(_parent_a["name"]) if kind == "row" else "E2 %s" % str(_parent_b["name"])
		var geno_s := GeneticsEngine.format_creature_genotype(sg["eff_a"] if kind == "row" else sg["eff_b"], tlist)
		_chip_prompt_lbl.text = "Schritt 1: Ziehe oder tippe die Keimzelle für %s (%s)" % [who, geno_s]

		for chip_txt in _all_possible_gamete_chips(tlist):
			var st := _chip_style_for_allele(chip_txt, tlist)
			var b := DraggableAlleleChip.new()
			b.setup_chip("header", chip_txt, st["bg"], st["fg"])
			b.custom_minimum_size = Vector2(78, 40)
			b.add_theme_font_size_override("font_size", 14)
			var chosen: String = chip_txt
			b.pressed.connect(func() -> void: _try_place_header_chip(g_idx, kind, r, c, chosen))
			_chip_bar.add_child(b)
	else:
		var rval := str(sg["row_values"][r])
		var cval := str(sg["col_values"][c])
		if rval == "" or cval == "":
			_chip_prompt_lbl.text = "Schritt 1: Setze zuerst die beiden Rand-Keimzellen ein."
			return

		_chip_prompt_lbl.text = "Schritt 2: Ziehe oder tippe die Kombination für E1 [%s] + E2 [%s]" % [rval, cval]
		for combo_txt in _all_possible_cell_chips(sg, tlist):
			var st := _chip_style_for_allele(combo_txt, tlist)
			var b := DraggableAlleleChip.new()
			b.setup_chip("cell", combo_txt, st["bg"], st["fg"])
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
		_status_lbl.text = ""
		_advance_to_next_empty_slot()
	else:
		AudioMgr.play_sfx("plush_bounce")
		_status_lbl.text = "Passt nicht zum Genotyp dieses Elternteils – versuch den anderen Chip!"
		_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_RED)


func _compute_expected_combo(tlist: Array, row_gamete_txt: String, col_gamete_txt: String) -> Dictionary:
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
		sg["cell_values"]["%d_%d" % [r, c]] = chip_txt
		_status_lbl.text = ""
		_advance_to_next_empty_slot()
	else:
		AudioMgr.play_sfx("plush_bounce")
		_status_lbl.text = "Schau auf Zeile E1 (%s) und Spalte E2 (%s)!" % [rval, cval]
		_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_RED)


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
		var live_counts := _count_offspring_by_label(tlist)

		for r in range(rbtns.size()):
			var rb: PunnettDropButton = rbtns[r]
			var v := str(rvals[r])
			rb.set_dot("", false)
			rb.text = "E1: " + (v if v != "" else "?")
			var is_hl: bool = (g_idx == act_g and ((act_kind == "row" and act_r == r) or (act_kind == "cell" and act_r == r)))
			var bg := Color(1.0, 0.94, 0.70) if is_hl else (Color(0.84, 0.92, 1.0) if v != "" else Color(0.94, 0.97, 1.0))
			var bd := UITheme.ACCENT_GOLD if is_hl else UITheme.ACCENT_BLUE
			rb.add_theme_stylebox_override("normal", UITheme.make_box(bg, bd, 8, 3 if is_hl else 2, 4, 4))

		for c in range(cbtns.size()):
			var cb: PunnettDropButton = cbtns[c]
			var v := str(cvals[c])
			cb.set_dot("", false)
			cb.text = "E2: " + (v if v != "" else "?")
			var is_hl: bool = (g_idx == act_g and ((act_kind == "col" and act_c == c) or (act_kind == "cell" and act_c == c)))
			var bg := Color(1.0, 0.94, 0.70) if is_hl else (Color(1.0, 0.90, 0.76) if v != "" else Color(1.0, 0.96, 0.90))
			var bd := UITheme.ACCENT_GOLD if is_hl else UITheme.ACCENT_ORANGE
			cb.add_theme_stylebox_override("normal", UITheme.make_box(bg, bd, 8, 3 if is_hl else 2, 4, 4))

		for r in range(rvals.size()):
			for c in range(cvals.size()):
				var key := "%d_%d" % [r, c]
				var btn: PunnettDropButton = cell_btns[key]
				var val := str(cell_vals.get(key, ""))
				var is_active: bool = (g_idx == act_g and act_kind == "cell" and act_r == r and act_c == c)
				if val == "":
					btn.set_dot("", false)
					btn.text = "?"
					var bg := Color(1.0, 0.97, 0.85) if is_active else Color(0.985, 0.99, 0.995)
					var bd := UITheme.ACCENT_GOLD if is_active else UITheme.BORDER_SOFT
					btn.add_theme_stylebox_override("normal", UITheme.make_box(bg, bd, 8, 3 if is_active else 1, 4, 3))
					btn.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
				else:
					var combo := _compute_expected_combo(tlist, str(rvals[r]), str(cvals[c]))
					var pheno: Dictionary = combo["phenotype"]
					var st := _style_for_pheno(pheno, tlist)
					var hit_n: int = int(live_counts.get(val, 0))
					var cnt_tag := (" [x%d]" % hit_n) if (_offspring_list.size() > 0) else ""
					btn.text = "%s%s\n   %s" % [val, cnt_tag, str(st["badge"])]
					btn.set_dot(str(pheno["coat"]), tlist.has("coat"))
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
	var bg := Color(0.93, 0.96, 0.99)
	var text_col := UITheme.TEXT_DARK
	if tlist.has("coat"):
		var ck := str(pheno["coat"])
		badges.append(GeneticsEngine.coat_short_label(ck))
		match ck:
			"blue":
				bg = Color(0.86, 0.93, 1.0, 1.0)
			"yellow":
				bg = Color(1.0, 0.96, 0.80, 1.0)
			"green":
				bg = Color(0.86, 0.96, 0.90, 1.0)
			"spotted":
				bg = Color(0.92, 0.95, 0.86, 1.0)
	if tlist.has("ears"):
		badges.append("Spitz" if str(pheno["ears"]) == "pointy" else "Rund")
	if tlist.has("tail"):
		badges.append("Busch." if str(pheno["tail"]) == "bushy" else "Glatt")
	return {"bg": bg, "text_col": text_col, "badge": " · ".join(badges)}


func _update_done_button(solved: bool) -> void:
	if _btn_done == null:
		return
	_btn_done.disabled = not solved
	if solved:
		UITheme.style_primary_button(_btn_done, UITheme.ACCENT_GREEN)
	else:
		_btn_done.add_theme_stylebox_override("disabled", UITheme.make_box(Color(0.88, 0.90, 0.92), Color(0.78, 0.82, 0.86), 10, 1, 12, 8))
		_btn_done.add_theme_color_override("font_disabled_color", Color(0.54, 0.59, 0.65, 1.0))


func _on_all_cells_completed() -> void:
	if not _is_solved:
		_is_solved = true
		AudioMgr.play_sfx("predict_correct")
		punnett_completed.emit()
	_update_done_button(true)
	_status_lbl.text = "Super! " + _short_distribution_text()
	_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN)


func _short_distribution_text() -> String:
	var parts: Array[String] = []
	if _subgrids.size() > 0:
		var sg: Dictionary = _subgrids[0]
		var tlist: Array = sg["trait_keys"]
		var counts: Dictionary = sg["grid_data"]["counts"]
		var total: int = int(sg["grid_data"]["total"])
		for k in counts.keys():
			var pct := int(round(float(counts[k]) * 100.0 / float(maxi(1, total))))
			parts.append("%d %% %s" % [pct, _format_pheno_key(str(k), tlist)])
	return " · ".join(parts)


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
	if _is_solved:
		_on_all_cells_completed()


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
				_status_lbl.text = "Setze zuerst die beiden Rand-Keimzellen ein!"
				_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_ORANGE)
				return
			_try_place_cell_chip(g_idx, r, c, chip_txt)


class CoatDotControl extends Control:
	var coat_key: String = "blue"

	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.44
		var c := size * 0.5
		if coat_key == "spotted":
			draw_circle(c, r, GeneticsEngine.COLOR_BLUE)
			draw_circle(c + Vector2(r * 0.28, r * 0.20), r * 0.45, GeneticsEngine.COLOR_YELLOW)
		else:
			draw_circle(c, r, GeneticsEngine.coat_color(coat_key))
		draw_arc(c, r, 0.0, TAU, 16, Color(0.16, 0.20, 0.26, 0.55), 1.2, true)


class DraggableAlleleChip extends Button:
	var chip_kind: String = "cell"
	var chip_text: String = ""
	var chip_bg: Color = UITheme.ACCENT_BLUE
	var chip_fg: Color = Color(1, 1, 1, 1)

	func setup_chip(kind: String, txt: String, bg: Color, fg: Color) -> void:
		chip_kind = kind
		chip_text = txt
		chip_bg = bg
		chip_fg = fg
		text = txt
		add_theme_stylebox_override("normal", UITheme.make_box(bg, bg.darkened(0.22), 10, 2, 12, 6))
		add_theme_stylebox_override("hover", UITheme.make_box(bg.lightened(0.08), bg.darkened(0.12), 10, 2, 12, 6))
		add_theme_stylebox_override("pressed", UITheme.make_box(bg.darkened(0.08), bg.darkened(0.25), 10, 2, 12, 6))
		add_theme_color_override("font_color", fg)
		add_theme_color_override("font_hover_color", fg)
		add_theme_color_override("font_pressed_color", fg)

	func _get_drag_data(_at_position: Vector2) -> Variant:
		var prev := PanelContainer.new()
		prev.add_theme_stylebox_override("panel", UITheme.make_box(chip_bg, chip_bg.darkened(0.25), 10, 2, 14, 8))
		var lbl := Label.new()
		lbl.text = chip_text
		lbl.add_theme_font_size_override("font_size", 15)
		lbl.add_theme_color_override("font_color", chip_fg)
		prev.add_child(lbl)
		set_drag_preview(prev)
		return {"kind": chip_kind, "text": chip_text}


class PunnettDropButton extends Button:
	var _owner_modal: PunnettModal
	var _g_idx: int = 0
	var _kind: String = "cell"
	var _r: int = -1
	var _c: int = -1
	var _dot_coat: String = ""
	var _show_dot: bool = false

	func setup_drop(modal: PunnettModal, g_idx: int, kind: String, r: int, c: int) -> void:
		_owner_modal = modal
		_g_idx = g_idx
		_kind = kind
		_r = r
		_c = c

	func set_dot(coat_key: String, show: bool) -> void:
		_dot_coat = coat_key
		_show_dot = show
		queue_redraw()

	func _draw() -> void:
		if _show_dot:
			var c := Vector2(22.0, size.y * 0.67)
			var r := 6.0
			if _dot_coat == "spotted":
				draw_circle(c, r, GeneticsEngine.COLOR_BLUE)
				draw_circle(c + Vector2(2.0, 1.5), 3.0, GeneticsEngine.COLOR_YELLOW)
			else:
				draw_circle(c, r, GeneticsEngine.coat_color(_dot_coat))
			draw_arc(c, r, 0.0, TAU, 16, Color(0.16, 0.20, 0.26, 0.55), 1.1, true)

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
