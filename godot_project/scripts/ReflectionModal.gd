class_name ReflectionModal
extends Control
## Reflexions- & Auswertungskarte:
## - Verdiente Sterne, Vorhersage-Treffer & kompaktes Mini-Diagramm (Erwartung vs. Realität)
## - Zentraler Merksatz des aktiven Kapitels (Entdecker / Forscher)
## - 2 Reflexionsfragen mit Freitextfeldern
## - Button „Als Bild speichern (PNG)“ (Desktop + Web/iPad-Browser-Download).

signal notes_changed(chapter_id: String, notes: Array)
signal closed()

var _card: PanelContainer
var _header_lbl: Label
var _stats_lbl: Label
var _merksatz_lbl: Label
var _mini_graph: GraphRenderer
var _q1_lbl: Label
var _q1_edit: TextEdit
var _q2_lbl: Label
var _q2_edit: TextEdit
var _export_status_lbl: Label
var _chapter_id: String = ""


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

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(740, 560)
	_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.995, 0.992, 0.978, 1.0), UITheme.ACCENT_BLUE, 16, 2, 20, 16))
	center.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_card.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	_header_lbl = Label.new()
	_header_lbl.text = "Auswertung & Reflexion"
	_header_lbl.add_theme_font_size_override("font_size", 20)
	_header_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	_header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(_header_lbl)

	var close_btn := Button.new()
	close_btn.text = "✕ Schließen"
	close_btn.custom_minimum_size = Vector2(110, 36)
	close_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_emit_notes()
		visible = false
		closed.emit()
	)
	hdr.add_child(close_btn)

	# Obere Zeile: Sterne & Treffer links + Mini-Diagramm rechts
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	vbox.add_child(top_row)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 8)
	top_row.add_child(left_col)

	_stats_lbl = Label.new()
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_stats_lbl.add_theme_font_size_override("font_size", 15)
	left_col.add_child(_stats_lbl)

	var merk_box := PanelContainer.new()
	merk_box.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.91, 0.96, 1.0), UITheme.ACCENT_BLUE, 10, 1, 12, 10))
	left_col.add_child(merk_box)

	var mv := VBoxContainer.new()
	merk_box.add_child(mv)
	var mtitle := Label.new()
	mtitle.text = "Merksatz des Kapitels"
	mtitle.add_theme_font_size_override("font_size", 13)
	mtitle.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	mv.add_child(mtitle)

	_merksatz_lbl = Label.new()
	_merksatz_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_merksatz_lbl.add_theme_font_size_override("font_size", 13)
	mv.add_child(_merksatz_lbl)

	_mini_graph = GraphRenderer.new()
	_mini_graph.custom_minimum_size = Vector2(270, 155)
	top_row.add_child(_mini_graph)

	# Reflexionsfragen mit Freitextfeldern
	_q1_lbl = Label.new()
	_q1_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_q1_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_q1_lbl)

	_q1_edit = TextEdit.new()
	_q1_edit.custom_minimum_size = Vector2(0, 66)
	_q1_edit.placeholder_text = "Deine Antwort oder Beobachtung notieren…"
	_q1_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	vbox.add_child(_q1_edit)

	_q2_lbl = Label.new()
	_q2_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_q2_lbl.add_theme_font_size_override("font_size", 14)
	vbox.add_child(_q2_lbl)

	_q2_edit = TextEdit.new()
	_q2_edit.custom_minimum_size = Vector2(0, 66)
	_q2_edit.placeholder_text = "Deine Erklärung oder Begründung notieren…"
	_q2_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	vbox.add_child(_q2_edit)

	# Fußzeile mit PNG-Export
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vbox.add_child(foot)

	_export_status_lbl = Label.new()
	_export_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_export_status_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_export_status_lbl.add_theme_font_size_override("font_size", 12)
	_export_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN)
	foot.add_child(_export_status_lbl)

	var save_btn := Button.new()
	save_btn.text = "📷 Als Bild speichern (PNG)"
	save_btn.custom_minimum_size = Vector2(215, 42)
	UITheme.style_primary_button(save_btn, UITheme.ACCENT_GREEN)
	save_btn.pressed.connect(_on_export_png)
	foot.add_child(save_btn)


func open_reflection(
	campaign: CampaignManager,
	graph_cats: Array,
	graph_n: int,
	has_exp: bool,
	highlight_banner: String = ""
) -> void:
	_chapter_id = campaign.active_chapter_id
	var ch := campaign.get_chapter(_chapter_id)
	var ch_title := campaign.get_text(ch, "title")
	_header_lbl.text = "Auswertung – %s" % ch_title

	var stars_str := "★ %d / %d Sterne gesammelt" % [campaign.get_total_stars(), campaign.get_max_stars()]
	var pred_str := "Vorhersage-Treffer: %d / %d" % [campaign.correct_predictions, campaign.total_predictions]
	if highlight_banner != "":
		_stats_lbl.text = "%s\n%s  ·  %s" % [highlight_banner, stars_str, pred_str]
	else:
		_stats_lbl.text = "%s\n%s" % [stars_str, pred_str]

	_merksatz_lbl.text = campaign.get_text(ch, "merksatz")
	_mini_graph.set_data(graph_cats, graph_n, "Erwartung vs. Realität", has_exp)

	var q_key := "reflection_questions_%s" % campaign.language_mode
	var qs: Array = ch.get(q_key, ch.get("reflection_questions_entdecker", []))
	_q1_lbl.text = "1. " + (str(qs[0]) if qs.size() > 0 else "Was hast du heute beobachtet?")
	_q2_lbl.text = "2. " + (str(qs[1]) if qs.size() > 1 else "Wie lässt sich das Ergebnis erklären?")

	var saved: Array = campaign.reflection_notes.get(_chapter_id, ["", ""])
	_q1_edit.text = str(saved[0]) if saved.size() > 0 else ""
	_q2_edit.text = str(saved[1]) if saved.size() > 1 else ""
	_export_status_lbl.text = ""
	visible = true


func _emit_notes() -> void:
	if _chapter_id != "":
		notes_changed.emit(_chapter_id, [_q1_edit.text, _q2_edit.text])


func _on_export_png() -> void:
	AudioMgr.play_sfx("select_pop")
	_emit_notes()
	_export_status_lbl.text = "Erstelle PNG…"
	await RenderingServer.frame_post_draw
	var fname := "mendels_kreaturen_%s.png" % _chapter_id
	var res := ExportHelper.export_control_as_png(get_viewport(), _card, fname)
	_export_status_lbl.text = str(res.get("message", ""))
	if not bool(res.get("ok", false)):
		_export_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_RED)
	else:
		_export_status_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN)
