class_name PunnettModal
extends Control
## Interaktives Kreuzungsquadrat (Punnett-Quadrat):
## - 4 Felder (monohybrid: Fellfarbe, Ohren oder Schwanz)
## - 16 Felder (dihybrid: 2 Merkmale kombinieren)
## - Rand-Allele der Eltern zuordnen + Felder ausfüllen mit sofortiger Farb-/Mustervorschau
## - Berechnet theoretische Verteilung (Entdecker: Brüche + %; Forscher: % + Verhältnisse).

signal punnett_completed()
signal closed()

var _parent_a: Dictionary = {}
var _parent_b: Dictionary = {}
var _chapter_mode: String = GeneticsEngine.CHAPTER_DOM_REC
var _lang_mode: String = "entdecker"
var _trait_keys: Array = ["coat"]
var _allowed_traits: Array = ["coat", "ears", "tail"]

var _grid_data: Dictionary = {}
var _row_filled: Array[bool] = []
var _col_filled: Array[bool] = []
var _cell_values: Dictionary = {} # "r_c" -> chosen String label
var _cell_buttons: Dictionary = {} # "r_c" -> Button
var _cell_options: Array[String] = []
var _row_buttons: Array[Button] = []
var _col_buttons: Array[Button] = []

var _title_lbl: Label
var _subtitle_lbl: Label
var _mode_bar: HBoxContainer
var _grid_container: GridContainer
var _result_lbl: RichTextLabel
var _feedback_lbl: Label
var _is_mystery_warning: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.08, 0.12, 0.18, 0.56)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(760, 560)
	card.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.BG_CARD, UITheme.ACCENT_BLUE, 16, 2, 18, 16))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	card.add_child(vbox)

	# Kopfzeile
	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	_title_lbl = Label.new()
	_title_lbl.text = "Kreuzungsquadrat (Punnett-Quadrat)"
	_title_lbl.add_theme_font_size_override("font_size", 20)
	_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_title_lbl)

	var close_btn := Button.new()
	close_btn.text = "X Schließen"
	close_btn.custom_minimum_size = Vector2(108, 36)
	close_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	vbox.add_child(_subtitle_lbl)

	_is_mystery_warning = Label.new()
	_is_mystery_warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_is_mystery_warning.add_theme_color_override("font_color", UITheme.ACCENT_ORANGE)
	_is_mystery_warning.visible = false
	vbox.add_child(_is_mystery_warning)

	# Merkmals-Auswahlleiste (4er vs 16er)
	_mode_bar = HBoxContainer.new()
	_mode_bar.add_theme_constant_override("separation", 6)
	vbox.add_child(_mode_bar)

	# Scrollbarer Bereich für 4er / 16er Gitter
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(700, 290)
	vbox.add_child(scroll)

	var g_center := CenterContainer.new()
	g_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(g_center)

	_grid_container = GridContainer.new()
	_grid_container.add_theme_constant_override("h_separation", 6)
	_grid_container.add_theme_constant_override("v_separation", 6)
	g_center.add_child(_grid_container)

	# Feedback + Theoretische Verteilung
	_feedback_lbl = Label.new()
	_feedback_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_feedback_lbl)

	_result_lbl = RichTextLabel.new()
	_result_lbl.fit_content = true
	_result_lbl.bbcode_enabled = true
	_result_lbl.custom_minimum_size = Vector2(0, 44)
	vbox.add_child(_result_lbl)

	# Aktionsleiste unten
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vbox.add_child(foot)

	var fill_headers_btn := Button.new()
	fill_headers_btn.text = "Rand-Allele einsetzen"
	fill_headers_btn.custom_minimum_size = Vector2(165, 40)
	fill_headers_btn.pressed.connect(_auto_fill_headers)
	foot.add_child(fill_headers_btn)

	var check_btn := Button.new()
	check_btn.text = "OK: Lösung prüfen"
	check_btn.custom_minimum_size = Vector2(150, 40)
	UITheme.style_primary_button(check_btn, UITheme.ACCENT_GREEN)
	check_btn.pressed.connect(_check_solution)
	foot.add_child(check_btn)

	var auto_btn := Button.new()
	auto_btn.text = "Hilfe: Ausfüllen"
	auto_btn.custom_minimum_size = Vector2(140, 40)
	auto_btn.pressed.connect(_auto_fill_all)
	foot.add_child(auto_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(spacer)

	var ok_btn := Button.new()
	ok_btn.text = "Zurück zur Zucht"
	ok_btn.custom_minimum_size = Vector2(155, 40)
	UITheme.style_primary_button(ok_btn, UITheme.ACCENT_BLUE)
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
	lang_mode: String,
	focus_traits: Array
) -> void:
	_parent_a = parent_a
	_parent_b = parent_b
	_chapter_mode = chapter_mode
	_lang_mode = lang_mode
	_allowed_traits = focus_traits.duplicate() if focus_traits.size() > 0 else ["coat"]

	# Standardmäßig auf die erlaubten/relevanten Merkmale des Auftrags reduzieren!
	if _allowed_traits.size() >= 2:
		_trait_keys = [str(_allowed_traits[0]), str(_allowed_traits[1])]
	else:
		_trait_keys = [str(_allowed_traits[0])]

	_rebuild_mode_bar()
	_rebuild_grid()
	visible = true


func _rebuild_mode_bar() -> void:
	for ch in _mode_bar.get_children():
		ch.queue_free()

	var all_presets := [
		{"label": "Fellfarbe (4)", "traits": ["coat"]},
		{"label": "Ohren (4)", "traits": ["ears"]},
		{"label": "Schwanz (4)", "traits": ["tail"]},
		{"label": "2 Merkmale: Fell + Ohren (16)", "traits": ["coat", "ears"]},
		{"label": "Fell + Schwanz (16)", "traits": ["coat", "tail"]},
	]
	var presets: Array = []
	for p in all_presets:
		var ok := true
		for tk in p["traits"]:
			if not _allowed_traits.has(tk):
				ok = false
				break
		if ok:
			presets.append(p)
	_mode_bar.visible = (presets.size() > 1)
	for p in presets:
		var btn := Button.new()
		btn.text = str(p["label"])
		btn.custom_minimum_size = Vector2(0, 34)
		var is_cur: bool = (_trait_keys == p["traits"])
		if is_cur:
			UITheme.style_primary_button(btn, UITheme.ACCENT_BLUE)
		var tlist: Array = p["traits"]
		btn.pressed.connect(func() -> void:
			AudioMgr.play_sfx("ui_click")
			_trait_keys = tlist.duplicate()
			_rebuild_mode_bar()
			_rebuild_grid()
		)
		_mode_bar.add_child(btn)


func _rebuild_grid() -> void:
	for ch in _grid_container.get_children():
		ch.queue_free()
	_cell_values.clear()
	_cell_buttons.clear()
	_row_buttons.clear()
	_col_buttons.clear()

	# Prüfen, ob ein Elternteil ein verdecktes Geheimnis-Allel im gewählten Merkmal hat
	var hidden_parent := false
	for tk in _trait_keys:
		if GeneticsEngine.is_trait_hidden(_parent_a, tk) or GeneticsEngine.is_trait_hidden(_parent_b, tk):
			hidden_parent = true
			break

	_is_mystery_warning.visible = hidden_parent
	if hidden_parent:
		_is_mystery_warning.text = "Hinweis: Mindestens ein Elternteil ist ein Geheimnis-Tier (?). Das Quadrat zeigt eine Beispiel-Hypothese (mischerbig), um die Testkreuzung zu planen!"

	# Falls verdeckt, arbeiten wir im Quadrat mit einer sauberen Hypothese ohne das Geheimnis zu verraten
	var eff_a := _parent_a.duplicate(true)
	var eff_b := _parent_b.duplicate(true)
	for tk in _trait_keys:
		if GeneticsEngine.is_trait_hidden(_parent_a, tk):
			eff_a["genotype"][tk] = ["F", "f"] if tk == "coat" else (["O", "o"] if tk == "ears" else ["S", "s"])
		if GeneticsEngine.is_trait_hidden(_parent_b, tk):
			eff_b["genotype"][tk] = ["F", "f"] if tk == "coat" else (["O", "o"] if tk == "ears" else ["S", "s"])

	_grid_data = GeneticsEngine.build_punnett_grid(eff_a, eff_b, _chapter_mode, _trait_keys)
	var ga: Array = _grid_data["gametes_a"]
	var gb: Array = _grid_data["gametes_b"]
	var n_rows := ga.size()
	var n_cols := gb.size()

	_row_filled.resize(n_rows)
	_col_filled.resize(n_cols)
	for i in range(n_rows): _row_filled[i] = false
	for j in range(n_cols): _col_filled[j] = false

	# Alle eindeutigen möglichen Zellen-Kombinationen für schnelles Antippen sammeln
	_cell_options.clear()
	var opt_set: Dictionary = {}
	for r in range(n_rows):
		for c in range(n_cols):
			var lbl: String = str(_grid_data["cells"][r][c]["genotype_label"])
			if not opt_set.has(lbl):
				opt_set[lbl] = true
				_cell_options.append(lbl)
	# Falls nur 1 Option (z. B. FF x ff -> immer Ff), noch 2 sinnvolle Vergleichsoptionen anbieten!
	if _cell_options.size() == 1 and _trait_keys.size() == 1:
		var tk: String = str(_trait_keys[0])
		var extras := [["F", "F"], ["F", "f"], ["f", "f"]] if tk == "coat" else ([["O", "O"], ["O", "o"], ["o", "o"]] if tk == "ears" else [["S", "S"], ["S", "s"], ["s", "s"]])
		for ex in extras:
			var fl := GeneticsEngine.format_pair(tk, ex, _chapter_mode, false)
			if not opt_set.has(fl):
				opt_set[fl] = true
				_cell_options.append(fl)

	var geno_a := GeneticsEngine.format_creature_genotype(_parent_a, _trait_keys)
	var geno_b := GeneticsEngine.format_creature_genotype(_parent_b, _trait_keys)
	if _lang_mode == "entdecker":
		_subtitle_lbl.text = "1. Tippe oben & links auf die ?-Felder, um die Erbanlagen von %s (%s) und %s (%s) einzusetzen. 2. Tippe dann jedes Innenfeld an, bis die Kombi stimmt!" % [
			str(_parent_a["name"]), geno_a, str(_parent_b["name"]), geno_b
		]
	else:
		_subtitle_lbl.text = "Ordne die Keimzellen (Gameten) von %s (%s) und %s (%s) den Randfeldern zu und kombiniere alle Genotypen in den %d Feldern." % [
			str(_parent_a["name"]), geno_a, str(_parent_b["name"]), geno_b, n_rows * n_cols
		]

	_grid_container.columns = n_cols + 1
	var cell_sz := Vector2(124, 62) if n_cols == 2 else Vector2(124, 48)
	var hdr_sz := Vector2(124, 44) if n_cols == 2 else Vector2(124, 38)

	# Ecke oben links
	var corner := PanelContainer.new()
	corner.custom_minimum_size = hdr_sz
	corner.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.BG_PANEL_DARK, UITheme.BORDER_SOFT, 8, 1, 6, 4))
	var clbl := Label.new()
	clbl.text = "E1 \\ E2"
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clbl.add_theme_font_size_override("font_size", 13)
	corner.add_child(clbl)
	_grid_container.add_child(corner)

	# Spaltenköpfe (Elternteil 2)
	for c in range(n_cols):
		var g_txt := GeneticsEngine.format_gamete(gb[c], _trait_keys, _chapter_mode)
		var b := Button.new()
		b.custom_minimum_size = hdr_sz
		b.text = "E2: ?"
		b.add_theme_stylebox_override("normal", UITheme.make_box(Color(1.0, 0.94, 0.85), UITheme.ACCENT_ORANGE, 8, 2, 6, 4))
		var col_idx := c
		b.pressed.connect(func() -> void:
			AudioMgr.play_sfx("select_pop")
			_col_filled[col_idx] = true
			b.text = "E2: " + g_txt
			b.add_theme_stylebox_override("normal", UITheme.make_box(Color(1.0, 0.88, 0.72), UITheme.ACCENT_ORANGE, 8, 2, 6, 4))
		)
		_col_buttons.append(b)
		_grid_container.add_child(b)

	# Zeilen (Elternteil 1 + Nachkommen-Felder)
	for r in range(n_rows):
		var g_txt := GeneticsEngine.format_gamete(ga[r], _trait_keys, _chapter_mode)
		var rb := Button.new()
		rb.custom_minimum_size = Vector2(hdr_sz.x, cell_sz.y)
		rb.text = "E1: ?"
		rb.add_theme_stylebox_override("normal", UITheme.make_box(Color(0.88, 0.94, 1.0), UITheme.ACCENT_BLUE, 8, 2, 6, 4))
		var row_idx := r
		rb.pressed.connect(func() -> void:
			AudioMgr.play_sfx("select_pop")
			_row_filled[row_idx] = true
			rb.text = "E1: " + g_txt
			rb.add_theme_stylebox_override("normal", UITheme.make_box(Color(0.76, 0.88, 1.0), UITheme.ACCENT_BLUE, 8, 2, 6, 4))
		)
		_row_buttons.append(rb)
		_grid_container.add_child(rb)

		for c in range(n_cols):
			var key := "%d_%d" % [r, c]
			var cb := Button.new()
			cb.custom_minimum_size = cell_sz
			cb.text = "Antippen…"
			cb.add_theme_font_size_override("font_size", 13 if n_cols == 2 else 11)
			var rr := r
			var cc := c
			cb.pressed.connect(func() -> void:
				_cycle_cell(rr, cc)
			)
			_cell_buttons[key] = cb
			_grid_container.add_child(cb)

	_feedback_lbl.text = "Tipp: Klicke auf die Randfelder und anschließend auf die Innenfelder."
	_feedback_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_result_lbl.text = ""


func _cycle_cell(r: int, c: int) -> void:
	AudioMgr.play_sfx("ui_click")
	# Wenn Rand noch nicht gesetzt, automatisch freundlich hinweisen oder einsetzen
	if not _row_filled[r]:
		_row_buttons[r].pressed.emit()
	if not _col_filled[c]:
		_col_buttons[c].pressed.emit()

	var key := "%d_%d" % [r, c]
	var cur := str(_cell_values.get(key, ""))
	var idx := _cell_options.find(cur)
	var next_val := _cell_options[(idx + 1) % _cell_options.size()]
	_set_cell_visual(r, c, next_val)


func _set_cell_visual(r: int, c: int, geno_label: String) -> void:
	var key := "%d_%d" % [r, c]
	_cell_values[key] = geno_label
	var btn: Button = _cell_buttons[key]

	# Phänotyp aus dem gewählten String bestimmen für sofortige Farb-/Mustervorschau
	var preview := _preview_from_label(geno_label)
	var bg: Color = preview["bg"]
	var txt_col: Color = preview["text_col"]
	btn.text = "%s\n%s" % [geno_label, str(preview["badge"])]
	btn.add_theme_stylebox_override("normal", UITheme.make_box(bg, bg.darkened(0.28), 8, 2, 4, 3))
	btn.add_theme_stylebox_override("hover", UITheme.make_box(bg.lightened(0.06), UITheme.ACCENT_BLUE, 8, 2, 4, 3))
	btn.add_theme_color_override("font_color", txt_col)
	btn.add_theme_color_override("font_hover_color", txt_col)


func _preview_from_label(geno_label: String) -> Dictionary:
	# Suche zuerst exakte Übereinstimmung im Grid (schnell & exakt)
	var cells: Array = _grid_data["cells"]
	for row in cells:
		for cell in row:
			if str(cell["genotype_label"]) == geno_label:
				return _style_for_pheno(cell["phenotype"])
	# Fallback für Monohybrid-Zusatzoptionen
	var coat := "blue"
	if geno_label.contains("ff") or geno_label.contains("F²F²") or geno_label.contains("FGFG"):
		coat = "yellow"
	elif geno_label.contains("F¹F²"):
		coat = "green"
	elif geno_label.contains("FBFG"):
		coat = "spotted"
	var ears := "round" if geno_label.contains("oo") else "pointy"
	var tail := "smooth" if geno_label.contains("ss") else "bushy"
	return _style_for_pheno({"coat": coat, "ears": ears, "tail": tail})


func _style_for_pheno(pheno: Dictionary) -> Dictionary:
	var badges: Array[String] = []
	var bg := Color(0.92, 0.95, 0.98)
	var text_col := UITheme.TEXT_DARK

	if _trait_keys.has("coat"):
		var ck := str(pheno["coat"])
		badges.append("%s %s" % [GeneticsEngine.coat_symbol(ck), GeneticsEngine.coat_short_label(ck)])
		match ck:
			"blue":
				bg = Color(0.24, 0.56, 0.88, 1.0)
				text_col = Color(1, 1, 1, 1)
			"yellow":
				bg = Color(0.98, 0.84, 0.34, 1.0)
				text_col = UITheme.TEXT_DARK
			"green":
				bg = Color(0.28, 0.72, 0.48, 1.0)
				text_col = Color(1, 1, 1, 1)
			"spotted":
				bg = Color(0.68, 0.78, 0.52, 1.0)
				text_col = UITheme.TEXT_DARK
	if _trait_keys.has("ears"):
		var ek := str(pheno["ears"])
		badges.append("%s %s" % [GeneticsEngine.ears_symbol(ek), "Spitz" if ek == "pointy" else "Rund"])
	if _trait_keys.has("tail"):
		var tk := str(pheno["tail"])
		badges.append("%s %s" % [GeneticsEngine.tail_symbol(tk), "Busch." if tk == "bushy" else "Glatt"])

	return {"bg": bg, "text_col": text_col, "badge": " ".join(badges)}


func _auto_fill_headers() -> void:
	AudioMgr.play_sfx("select_pop")
	for b in _row_buttons:
		b.pressed.emit()
	for b in _col_buttons:
		b.pressed.emit()


func _auto_fill_all() -> void:
	_auto_fill_headers()
	var cells: Array = _grid_data["cells"]
	for r in range(cells.size()):
		for c in range(cells[r].size()):
			_set_cell_visual(r, c, str(cells[r][c]["genotype_label"]))
	_show_distribution_summary()
	_feedback_lbl.text = "Alle Felder ausgefüllt! Schau dir unten die theoretische Verteilung an."
	_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	punnett_completed.emit()


func _check_solution() -> void:
	var cells: Array = _grid_data["cells"]
	var total := 0
	var correct := 0
	var empty := 0

	for r in range(cells.size()):
		for c in range(cells[r].size()):
			total += 1
			var key := "%d_%d" % [r, c]
			var chosen := str(_cell_values.get(key, ""))
			var expected := str(cells[r][c]["genotype_label"])
			var btn: Button = _cell_buttons[key]
			if chosen == "":
				empty += 1
			elif chosen == expected:
				correct += 1
			else:
				btn.add_theme_stylebox_override("normal", UITheme.make_box(Color(1.0, 0.86, 0.86), UITheme.ACCENT_RED, 8, 3, 4, 3))

	if empty > 0:
		AudioMgr.play_sfx("ui_click")
		_feedback_lbl.text = "Es sind noch %d Felder leer – tippe sie an, um eine Kombination zu wählen!" % empty
		_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_ORANGE)
		return

	if correct == total:
		AudioMgr.play_sfx("predict_correct")
		_feedback_lbl.text = "Stark! Alle %d von %d Feldern stimmen perfekt! (+1 Stern-Bonus aktiv)" % [correct, total]
		_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN)
		_show_distribution_summary()
		punnett_completed.emit()
	else:
		AudioMgr.play_sfx("plush_bounce")
		_feedback_lbl.text = "%d von %d Feldern stimmen. Die rot markierten Felder kannst du noch einmal antippen!" % [correct, total]
		_feedback_lbl.add_theme_color_override("font_color", UITheme.ACCENT_RED)


func _show_distribution_summary() -> void:
	var counts: Dictionary = _grid_data["counts"]
	var total: int = int(_grid_data["total"])
	var parts: Array[String] = []
	for k in counts.keys():
		var cnt: int = int(counts[k])
		var pct := int(round(float(cnt) * 100.0 / float(maxi(1, total))))
		var readable := _format_pheno_key(str(k))
		if _lang_mode == "entdecker":
			parts.append("[b]%s[/b]: %d von %d (%d %%)" % [readable, cnt, total, pct])
		else:
			parts.append("[b]%s[/b]: %d/%d (%d %%)" % [readable, cnt, total, pct])
	var prefix := "[b]Theoretische Verteilung:[/b] " if _lang_mode == "forscher" else "[b]Erwartete Verteilung:[/b] "
	_result_lbl.text = prefix + " · ".join(parts)


func _format_pheno_key(pkey: String) -> String:
	var segs := pkey.split("|")
	var out: Array[String] = []
	for i in range(mini(segs.size(), _trait_keys.size())):
		var tk := str(_trait_keys[i])
		var val := str(segs[i])
		if tk == "coat":
			out.append("%s %s" % [GeneticsEngine.coat_symbol(val), GeneticsEngine.coat_short_label(val)])
		elif tk == "ears":
			out.append("%s %s" % [GeneticsEngine.ears_symbol(val), "Spitz" if val == "pointy" else "Rund"])
		elif tk == "tail":
			out.append("%s %s" % [GeneticsEngine.tail_symbol(val), "Buschig" if val == "bushy" else "Glatt"])
	return " + ".join(out)
