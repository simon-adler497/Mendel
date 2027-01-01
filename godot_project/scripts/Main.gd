extends Node
## Hauptsteuerung für 'Mendels Kreaturen' (Klasse 8-10, Realschule).
## Verbindet 3D-DioramaStage, GeneticsEngine, CampaignManager und alle didaktischen Module.

var campaign: CampaignManager
var stage: DioramaStage

# Aktueller Bestand (Kreaturen der aktiven Aufgabe bzw. des Freien Labors)
var creatures: Array = []
var next_creature_id: int = 1
var selected_creature_id: int = -1
var parent_a_id: int = -1
var parent_b_id: int = -1

var litter_size: int = 1 # 1 | 4 | 20
var stats_trait: String = "coat" # "coat" | "ears" | "tail"
var predicted_pairs: Dictionary = {} # "minId_maxId_trait" -> true (einmal pro Elternpaar fragen)
var pending_prediction_result: Dictionary = {}

# UI-Referenzen
var _ui_root: Control
var _chapter_buttons: Dictionary = {}
var _chapter_lock_icons: Dictionary = {}
var _btn_mode_campaign: Button
var _btn_mode_freelab: Button
var _btn_mute: Button
var _mute_icon: UITheme.VectorIconControl
var _btn_settings: Button
var _stars_hdr_lbl: Label

# Einklappbare Sidebars & Info-Popover
var _left_sidebar_host: Control
var _left_panel: Control
var _left_collapsed: bool = false
var _left_toggle_icon: UITheme.VectorIconControl
var _right_sidebar_host: Control
var _right_panel: Control
var _right_collapsed: bool = false
var _right_toggle_icon: UITheme.VectorIconControl
var _legend_popover: PanelContainer
var _breeding_deck: Control
var _center_3d_space: Control

# Rechte Sidebar Tabs
var _active_right_tab: String = "tier" # "tier" | "stats" | "gehege"
var _right_tab_btns: Dictionary = {}
var _right_tab_views: Dictionary = {}

# Tutorial
var _tutorial_overlay: TutorialOverlay

# Linke Spalte (Auftrag / Freies Labor)
var _order_selector_box: HBoxContainer
var _campaign_card: VBoxContainer
var _freelab_card: VBoxContainer
var _order_title_lbl: Label
var _step1_card: PanelContainer
var _step1_lbl: Label
var _step2_card: PanelContainer
var _step2_lbl: Label
var _order_hint_lbl: Label
var _allele_legend_lbl: Label

# Freies Labor Custom-Starter
var _fl_coat_opt: OptionButton
var _fl_ears_opt: OptionButton
var _fl_tail_opt: OptionButton
var _fl_mystery_chk: CheckBox
var _fl_reset_btn: Button
var _fl_reset_confirm_box: VBoxContainer

# Rechte Spalte (Steckbrief + Diagnose + Live-Statistik + Archiv)
var _profile_title_lbl: Label
var _profile_swatch_host: Control
var _profile_details_lbl: RichTextLabel
var _profile_btn_e1: Button
var _profile_btn_e2: Button
var _profile_btn_pedigree: Button
var _mystery_diag_panel: PanelContainer
var _mystery_diag_box: VBoxContainer
var _graph_renderer: GraphRenderer
var _live_punnett_panel: PanelContainer
var _live_punnett_box: VBoxContainer
var _stats_trait_btns: Dictionary = {}
var _archive_list: VBoxContainer
var _archive_count_lbl: Label

# Zucht-Deck unten
var _slot_a_lbl: Label
var _slot_b_lbl: Label
var _slot_a_swatch: Control
var _slot_b_swatch: Control
var _litter_btns: Dictionary = {}
var _btn_punnett: Button
var _btn_breed: Button
var _breed_lock_icon: UITheme.VectorIconControl
var _pulse_punnett: bool = false
var _pulse_time: float = 0.0

# Toast & Overlays
var _toast_panel: PanelContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _quick20_panel: PanelContainer
var _quick20_title_lbl: Label
var _quick20_chips_box: HBoxContainer
var _quick20_sub_lbl: Label
var _settings_overlay: Control
var _chk_predictions: CheckBox
var _chk_teacher_unlock: CheckBox
var _teacher_pw_box: VBoxContainer
var _teacher_pw_edit: LineEdit
var _teacher_pw_status: Label
var _updating_teacher_chk: bool = false
var _complete_overlay: Control
var _complete_title_lbl: Label
var _complete_stars_lbl: Label
var _complete_body_lbl: Label
var _complete_next_btn: Button

var _punnett_modal: PunnettModal
var _prediction_modal: PredictionModal
var _pedigree_modal: PedigreeModal

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	campaign = CampaignManager.new()
	campaign.load_all()

	stage = DioramaStage.new()
	stage.name = "DioramaStage"
	stage.creature_selected.connect(_on_creature_selected)
	stage.eggs_hatched.connect(_on_eggs_hatched)
	add_child(stage)

	_build_ui()
	_load_active_order("ord_01")
	_refresh_all_ui()
	if OS.get_cmdline_user_args().has("--smoke-test"):
		call_deferred("_run_smoke_test")
	elif not campaign.has_completed_tutorial:
		call_deferred("_start_tutorial_tour")


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_panel:
			_toast_panel.visible = false
	if _pulse_punnett and _btn_punnett != null and not _btn_punnett.disabled:
		_pulse_time += delta * 3.2
		var p := 0.5 + 0.5 * sin(_pulse_time)
		_btn_punnett.modulate = Color(1.0 + p * 0.14, 1.0 + p * 0.14, 1.0 + p * 0.08, 1.0)
	elif _btn_punnett != null:
		_btn_punnett.modulate = Color(1, 1, 1, 1)


# ==============================================================================
# UI-AUFBAU
# ==============================================================================

func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "UILayer"
	add_child(canvas)

	_ui_root = Control.new()
	_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui_root.theme = UITheme.build_theme()
	canvas.add_child(_ui_root)

	var main_vbox := VBoxContainer.new()
	main_vbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_theme_constant_override("separation", 6)
	_ui_root.add_child(main_vbox)

	# 1. KOPFZEILE
	main_vbox.add_child(_build_header_bar())

	# 2. MITTELBEREICH (Links Auftrag | Mitte frei für 3D-Kamera | Rechts Steckbrief & Statistik)
	var mid_hbox := HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_hbox.add_theme_constant_override("separation", 8)
	main_vbox.add_child(mid_hbox)

	var left_pad := MarginContainer.new()
	left_pad.add_theme_constant_override("margin_left", 6)
	left_pad.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	left_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_sidebar_host = HBoxContainer.new()
	(_left_sidebar_host as HBoxContainer).add_theme_constant_override("separation", 3)
	_left_sidebar_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_left_sidebar_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_left_panel = _build_left_panel()
	_left_sidebar_host.add_child(_left_panel)

	var l_tog_wrap := VBoxContainer.new()
	l_tog_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	l_tog_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l_tog := Button.new()
	l_tog.custom_minimum_size = Vector2(26, 56)
	l_tog.tooltip_text = "Aufträge ein-/ausklappen"
	l_tog.add_theme_stylebox_override("normal", UITheme.make_box(Color(0.98, 0.98, 0.97, 0.92), UITheme.BORDER_SOFT, 8, 1, 2, 2))
	_left_toggle_icon = UITheme.make_vector_icon("chevron_left", UITheme.ACCENT_BLUE, Vector2(16, 16))
	_left_toggle_icon.position = Vector2(5, 20)
	l_tog.add_child(_left_toggle_icon)
	l_tog.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_left_collapsed = not _left_collapsed
		_left_panel.visible = not _left_collapsed
		_left_toggle_icon.set_icon("chevron_right" if _left_collapsed else "chevron_left")
	)
	l_tog_wrap.add_child(l_tog)
	_left_sidebar_host.add_child(l_tog_wrap)
	left_pad.add_child(_left_sidebar_host)
	mid_hbox.add_child(left_pad)

	# Transparenter Mittelbereich (leitet Klicks & Drag an 3D-OrbitCamera durch!)
	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_hbox.add_child(center_col)

	# Oben in der Mitte: Kompakter Info-Button "i Merkmale" + aufklappbares Popover
	var leg_top_row := HBoxContainer.new()
	leg_top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	leg_top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_child(leg_top_row)

	var leg_btn := Button.new()
	leg_btn.text = "   Merkmale"
	leg_btn.custom_minimum_size = Vector2(118, 30)
	leg_btn.add_theme_font_size_override("font_size", 12)
	leg_btn.add_theme_stylebox_override("normal", UITheme.make_box(Color(1, 1, 1, 0.90), UITheme.BORDER_SOFT, 14, 1, 10, 4))
	var info_ic := UITheme.make_vector_icon("info", UITheme.ACCENT_BLUE, Vector2(15, 15))
	info_ic.position = Vector2(10, 7)
	leg_btn.add_child(info_ic)
	leg_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_legend_popover.visible = not _legend_popover.visible
	)
	leg_btn.mouse_entered.connect(func() -> void:
		_legend_popover.visible = true
	)
	leg_top_row.add_child(leg_btn)

	_legend_popover = PanelContainer.new()
	_legend_popover.visible = false
	_legend_popover.mouse_filter = Control.MOUSE_FILTER_STOP
	_legend_popover.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.99, 0.99, 0.98, 0.96), UITheme.ACCENT_BLUE, 12, 1, 12, 8))
	_allele_legend_lbl = Label.new()
	_allele_legend_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_allele_legend_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_allele_legend_lbl.add_theme_font_size_override("font_size", 12)
	_allele_legend_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_legend_popover.add_child(_allele_legend_lbl)
	_legend_popover.mouse_exited.connect(func() -> void:
		_legend_popover.visible = false
	)
	center_col.add_child(_legend_popover)

	_center_3d_space = Control.new()
	_center_3d_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_center_3d_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_child(_center_3d_space)

	# Kompaktes Ergebnis-Banner für +20 Statistik-Test (Vorschlag A)
	_quick20_panel = PanelContainer.new()
	_quick20_panel.visible = false
	_quick20_panel.add_theme_stylebox_override("panel", UITheme.make_box(Color(1.0, 1.0, 1.0, 0.97), UITheme.ACCENT_BLUE, 14, 2, 16, 12))
	var q20_v := VBoxContainer.new()
	q20_v.add_theme_constant_override("separation", 8)
	_quick20_panel.add_child(q20_v)

	var q20_hdr := HBoxContainer.new()
	q20_hdr.add_theme_constant_override("separation", 8)
	q20_v.add_child(q20_hdr)
	_quick20_title_lbl = Label.new()
	_quick20_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick20_title_lbl.add_theme_font_size_override("font_size", 14)
	_quick20_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	q20_hdr.add_child(_quick20_title_lbl)

	var q20_close := Button.new()
	q20_close.text = "X"
	q20_close.custom_minimum_size = Vector2(28, 28)
	q20_close.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_quick20_panel.visible = false
	)
	q20_hdr.add_child(q20_close)

	_quick20_chips_box = HBoxContainer.new()
	_quick20_chips_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_quick20_chips_box.add_theme_constant_override("separation", 10)
	q20_v.add_child(_quick20_chips_box)

	var q20_foot := HBoxContainer.new()
	q20_foot.add_theme_constant_override("separation", 10)
	q20_v.add_child(q20_foot)
	_quick20_sub_lbl = Label.new()
	_quick20_sub_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quick20_sub_lbl.add_theme_font_size_override("font_size", 11)
	_quick20_sub_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	q20_foot.add_child(_quick20_sub_lbl)

	var q20_stats_btn := Button.new()
	q20_stats_btn.text = "Statistik öffnen"
	q20_stats_btn.custom_minimum_size = Vector2(118, 30)
	q20_stats_btn.add_theme_font_size_override("font_size", 12)
	UITheme.style_primary_button(q20_stats_btn, UITheme.ACCENT_BLUE)
	q20_stats_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		if _right_collapsed:
			_right_collapsed = false
			_right_panel.visible = true
			_right_toggle_icon.set_icon("chevron_right")
		_switch_right_tab("stats")
		_quick20_panel.visible = false
	)
	q20_foot.add_child(q20_stats_btn)
	center_col.add_child(_quick20_panel)

	# Toast-Feedback direkt über dem Zucht-Deck
	_toast_panel = PanelContainer.new()
	_toast_panel.visible = false
	_toast_panel.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.14, 0.24, 0.34, 0.94), UITheme.ACCENT_GOLD, 12, 2, 14, 8))
	_toast_lbl = Label.new()
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast_lbl.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	_toast_lbl.add_theme_font_size_override("font_size", 13)
	_toast_panel.add_child(_toast_lbl)
	center_col.add_child(_toast_panel)

	var right_pad := MarginContainer.new()
	right_pad.add_theme_constant_override("margin_right", 6)
	right_pad.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	right_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_right_sidebar_host = HBoxContainer.new()
	(_right_sidebar_host as HBoxContainer).add_theme_constant_override("separation", 3)
	_right_sidebar_host.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_right_sidebar_host.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var r_tog_wrap := VBoxContainer.new()
	r_tog_wrap.alignment = BoxContainer.ALIGNMENT_BEGIN
	r_tog_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r_tog := Button.new()
	r_tog.custom_minimum_size = Vector2(26, 56)
	r_tog.tooltip_text = "Seitenleiste ein-/ausklappen"
	r_tog.add_theme_stylebox_override("normal", UITheme.make_box(Color(0.98, 0.98, 0.97, 0.92), UITheme.BORDER_SOFT, 8, 1, 2, 2))
	_right_toggle_icon = UITheme.make_vector_icon("chevron_right", UITheme.ACCENT_BLUE, Vector2(16, 16))
	_right_toggle_icon.position = Vector2(5, 20)
	r_tog.add_child(_right_toggle_icon)
	r_tog.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_right_collapsed = not _right_collapsed
		_right_panel.visible = not _right_collapsed
		_right_toggle_icon.set_icon("chevron_left" if _right_collapsed else "chevron_right")
	)
	r_tog_wrap.add_child(r_tog)
	_right_sidebar_host.add_child(r_tog_wrap)

	_right_panel = _build_right_panel()
	_right_sidebar_host.add_child(_right_panel)
	right_pad.add_child(_right_sidebar_host)
	mid_hbox.add_child(right_pad)

	# 3. ZUCHT-DECK UNTEN
	var bot_pad := MarginContainer.new()
	bot_pad.add_theme_constant_override("margin_left", 8)
	bot_pad.add_theme_constant_override("margin_right", 8)
	bot_pad.add_theme_constant_override("margin_bottom", 8)
	_breeding_deck = _build_breeding_deck()
	bot_pad.add_child(_breeding_deck)
	main_vbox.add_child(bot_pad)

	# 4. MODALS & OVERLAYS
	_punnett_modal = PunnettModal.new()
	_punnett_modal.punnett_completed.connect(_on_punnett_completed)
	_punnett_modal.closed.connect(_sync_camera_block)
	_ui_root.add_child(_punnett_modal)

	_prediction_modal = PredictionModal.new()
	_prediction_modal.prediction_submitted.connect(_on_prediction_submitted)
	_prediction_modal.cancelled.connect(_sync_camera_block)
	_ui_root.add_child(_prediction_modal)

	_pedigree_modal = PedigreeModal.new()
	_pedigree_modal.ancestor_selected.connect(func(cid: int) -> void:
		_sync_camera_block()
		_select_creature_and_ensure_visible(cid)
	)
	_pedigree_modal.closed.connect(_sync_camera_block)
	_ui_root.add_child(_pedigree_modal)

	_build_settings_overlay()
	_build_complete_overlay()

	_tutorial_overlay = TutorialOverlay.new()
	_tutorial_overlay.tutorial_finished.connect(func(_skipped: bool) -> void:
		campaign.has_completed_tutorial = true
		campaign.save_state()
		_sync_camera_block()
	)
	_ui_root.add_child(_tutorial_overlay)


func _build_header_bar() -> Control:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.BG_HEADER, Color(0.10, 0.18, 0.27), 0, 0, 10, 6))

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	bar.add_child(h)

	var logo := Label.new()
	logo.text = "Mendels Kreaturen"
	logo.add_theme_font_size_override("font_size", 17)
	logo.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	h.add_child(logo)

	_stars_hdr_lbl = Label.new()
	_stars_hdr_lbl.text = "Sterne: 0/36"
	_stars_hdr_lbl.add_theme_font_size_override("font_size", 13)
	_stars_hdr_lbl.add_theme_color_override("font_color", Color(1.0, 0.86, 0.34))
	h.add_child(_stars_hdr_lbl)

	var sep1 := VSeparator.new()
	h.add_child(sep1)

	# Kapitel-Auswahl (mit echtem Vektor-Schloss-Icon bei gesperrten Kapiteln!)
	for ch in campaign.chapters:
		var ch_id := str(ch["id"])
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 34)
		b.add_theme_font_size_override("font_size", 12)
		var lock_ic := UITheme.make_vector_icon("lock", Color(0.82, 0.86, 0.90, 0.85), Vector2(14, 14))
		lock_ic.position = Vector2(8, 10)
		lock_ic.visible = false
		b.add_child(lock_ic)
		b.pressed.connect(func() -> void: _on_chapter_clicked(ch_id))
		_chapter_buttons[ch_id] = b
		_chapter_lock_icons[ch_id] = lock_ic
		h.add_child(b)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(spacer)

	# Modus: Aufträge / Freies Labor
	_btn_mode_campaign = Button.new()
	_btn_mode_campaign.text = "Aufträge"
	_btn_mode_campaign.custom_minimum_size = Vector2(78, 34)
	_btn_mode_campaign.add_theme_font_size_override("font_size", 12)
	_btn_mode_campaign.pressed.connect(func() -> void: _set_game_mode("campaign"))
	h.add_child(_btn_mode_campaign)

	_btn_mode_freelab = Button.new()
	_btn_mode_freelab.text = "Freies Labor"
	_btn_mode_freelab.custom_minimum_size = Vector2(92, 34)
	_btn_mode_freelab.add_theme_font_size_override("font_size", 12)
	_btn_mode_freelab.pressed.connect(func() -> void: _set_game_mode("free_lab"))
	h.add_child(_btn_mode_freelab)

	# Kompakter Mute-Icon-Button (1 Klick, kein Emoji-Font nötig!)
	_btn_mute = Button.new()
	_btn_mute.text = ""
	_btn_mute.tooltip_text = "Ton ein-/ausschalten"
	_btn_mute.custom_minimum_size = Vector2(40, 34)
	_mute_icon = UITheme.make_vector_icon("speaker_on", Color(1, 1, 1, 1), Vector2(18, 18))
	_mute_icon.position = Vector2(11, 8)
	_btn_mute.add_child(_mute_icon)
	UITheme.style_header_pill(_btn_mute, false)
	_btn_mute.pressed.connect(func() -> void:
		AudioMgr.toggle_mute()
		campaign.save_state()
		_refresh_header()
	)
	h.add_child(_btn_mute)

	# Kompakter Menü-Icon-Button (Hamburger-Icon)
	_btn_settings = Button.new()
	_btn_settings.text = ""
	_btn_settings.tooltip_text = "Menü & Lehrkraft-Optionen"
	_btn_settings.custom_minimum_size = Vector2(40, 34)
	var menu_ic := UITheme.make_vector_icon("menu", Color(1, 1, 1, 1), Vector2(18, 18))
	menu_ic.position = Vector2(11, 8)
	_btn_settings.add_child(menu_ic)
	UITheme.style_header_pill(_btn_settings, false)
	_btn_settings.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_chk_predictions.button_pressed = campaign.predictions_enabled
		_updating_teacher_chk = true
		_chk_teacher_unlock.button_pressed = campaign.teacher_unlock_all
		_updating_teacher_chk = false
		_teacher_pw_box.visible = false
		_teacher_pw_status.text = ""
		_settings_overlay.visible = true
		_sync_camera_block()
	)
	h.add_child(_btn_settings)

	return bar


func _build_left_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(272, 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var vbox := VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	# KAMPAGNEN-KARTE (radikal entschlackt: nur Nummer-Leiste, knapper Titel, 2 Checklisten-Karten)
	_campaign_card = VBoxContainer.new()
	_campaign_card.add_theme_constant_override("separation", 8)
	vbox.add_child(_campaign_card)

	var ord_hdr := Label.new()
	ord_hdr.text = "Aufträge im Kapitel"
	ord_hdr.add_theme_font_size_override("font_size", 12)
	ord_hdr.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_campaign_card.add_child(ord_hdr)

	_order_selector_box = HBoxContainer.new()
	_order_selector_box.add_theme_constant_override("separation", 4)
	_campaign_card.add_child(_order_selector_box)

	_order_title_lbl = Label.new()
	_order_title_lbl.add_theme_font_size_override("font_size", 15)
	_order_title_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_order_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_campaign_card.add_child(_order_title_lbl)

	# Checklisten-Karte 1: Kreuzungsquadrat
	_step1_card = PanelContainer.new()
	_step1_lbl = Label.new()
	_step1_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step1_lbl.add_theme_font_size_override("font_size", 13)
	_step1_card.add_child(_step1_lbl)
	_campaign_card.add_child(_step1_card)

	# Checklisten-Karte 2: Zuchtziel / Nachweis
	_step2_card = PanelContainer.new()
	_step2_lbl = Label.new()
	_step2_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_step2_lbl.add_theme_font_size_override("font_size", 13)
	_step2_card.add_child(_step2_lbl)
	_campaign_card.add_child(_step2_card)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	_campaign_card.add_child(btn_row)

	var hint_btn := Button.new()
	hint_btn.text = "Tipp"
	hint_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_btn.custom_minimum_size = Vector2(0, 34)
	hint_btn.pressed.connect(_on_show_hint)
	btn_row.add_child(hint_btn)

	var restart_btn := Button.new()
	restart_btn.text = "Neu"
	restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_btn.custom_minimum_size = Vector2(0, 34)
	restart_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_load_active_order(campaign.active_order_id)
		_refresh_all_ui()
		_show_toast("Auftrag frisch gestartet!")
	)
	btn_row.add_child(restart_btn)

	_order_hint_lbl = Label.new()
	_order_hint_lbl.visible = false
	_order_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_order_hint_lbl.add_theme_font_size_override("font_size", 12)
	_order_hint_lbl.add_theme_color_override("font_color", UITheme.ACCENT_ORANGE)
	_campaign_card.add_child(_order_hint_lbl)

	# FREIES LABOR KARTE
	_freelab_card = VBoxContainer.new()
	_freelab_card.visible = false
	_freelab_card.add_theme_constant_override("separation", 8)
	vbox.add_child(_freelab_card)

	var fl_title := Label.new()
	fl_title.text = "Freies Zucht-Labor"
	fl_title.add_theme_font_size_override("font_size", 16)
	fl_title.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	_freelab_card.add_child(fl_title)

	var fl_desc := Label.new()
	fl_desc.text = "Züchte frei im gewählten Kapitel, vergleiche mit +20 Schnellzucht oder erstelle eigene Starttiere!"
	fl_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fl_desc.add_theme_font_size_override("font_size", 12)
	fl_desc.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_freelab_card.add_child(fl_desc)

	var fl_box := PanelContainer.new()
	fl_box.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.95, 0.97, 0.99), UITheme.BORDER_SOFT, 10, 1, 10, 8))
	_freelab_card.add_child(fl_box)

	var flv := VBoxContainer.new()
	flv.add_theme_constant_override("separation", 6)
	fl_box.add_child(flv)

	var fl_sub := Label.new()
	fl_sub.text = "Eigenes Starttier hinzufügen:"
	fl_sub.add_theme_font_size_override("font_size", 13)
	flv.add_child(fl_sub)

	_fl_coat_opt = OptionButton.new()
	_fl_coat_opt.add_item("Fell: Reinerbig Blau (FF)", 0)
	_fl_coat_opt.add_item("Fell: Mischerbig Blau (Ff)", 1)
	_fl_coat_opt.add_item("Fell: Reinerbig Gelb (ff)", 2)
	flv.add_child(_fl_coat_opt)

	_fl_ears_opt = OptionButton.new()
	_fl_ears_opt.add_item("Ohren: Spitz reinerbig (OO)", 0)
	_fl_ears_opt.add_item("Ohren: Spitz mischerbig (Oo)", 1)
	_fl_ears_opt.add_item("Ohren: Rund (oo)", 2)
	flv.add_child(_fl_ears_opt)

	_fl_tail_opt = OptionButton.new()
	_fl_tail_opt.add_item("Schwanz: Buschig reinerbig (SS)", 0)
	_fl_tail_opt.add_item("Schwanz: Buschig mischerbig (Ss)", 1)
	_fl_tail_opt.add_item("Schwanz: Glatt (ss)", 2)
	flv.add_child(_fl_tail_opt)

	_fl_mystery_chk = CheckBox.new()
	_fl_mystery_chk.text = "Als Geheimnis-Tier (?) verstecken"
	_fl_mystery_chk.tooltip_text = "Versteckt den Genotyp des Tieres – ideal für Test- und Rückkreuzungen."
	_fl_mystery_chk.add_theme_font_size_override("font_size", 12)
	flv.add_child(_fl_mystery_chk)

	var fl_add_btn := Button.new()
	fl_add_btn.text = "+ Starttier ins Gehege setzen"
	fl_add_btn.custom_minimum_size = Vector2(0, 38)
	UITheme.style_primary_button(fl_add_btn, UITheme.ACCENT_BLUE)
	fl_add_btn.pressed.connect(_on_freelab_add_custom)
	flv.add_child(fl_add_btn)

	# Deutlicher Abstand + feine Trennlinie vor dem dezenten Reset-Button
	var fl_reset_wrap := VBoxContainer.new()
	fl_reset_wrap.add_theme_constant_override("separation", 6)
	var fl_reset_spacer := Control.new()
	fl_reset_spacer.custom_minimum_size = Vector2(0, 8)
	fl_reset_wrap.add_child(fl_reset_spacer)
	var fl_sep := HSeparator.new()
	fl_sep.modulate = Color(1, 1, 1, 0.55)
	fl_reset_wrap.add_child(fl_sep)

	_fl_reset_btn = Button.new()
	_fl_reset_btn.text = "Labor-Gehege zurücksetzen"
	_fl_reset_btn.custom_minimum_size = Vector2(0, 30)
	_fl_reset_btn.add_theme_font_size_override("font_size", 12)
	_fl_reset_btn.add_theme_stylebox_override("normal", UITheme.make_box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 8, 0, 8, 4))
	_fl_reset_btn.add_theme_stylebox_override("hover", UITheme.make_box(Color(0.86, 0.28, 0.26, 0.09), Color(0.86, 0.28, 0.26, 0.25), 8, 1, 8, 4))
	_fl_reset_btn.add_theme_stylebox_override("pressed", UITheme.make_box(Color(0.86, 0.28, 0.26, 0.16), Color(0.86, 0.28, 0.26, 0.35), 8, 1, 8, 4))
	_fl_reset_btn.add_theme_color_override("font_color", Color(0.62, 0.34, 0.34, 0.92))
	_fl_reset_btn.add_theme_color_override("font_hover_color", UITheme.ACCENT_RED)
	_fl_reset_btn.add_theme_color_override("font_pressed_color", UITheme.ACCENT_RED)
	_fl_reset_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_fl_reset_btn.visible = false
		_fl_reset_confirm_box.visible = true
	)
	fl_reset_wrap.add_child(_fl_reset_btn)

	_fl_reset_confirm_box = VBoxContainer.new()
	_fl_reset_confirm_box.visible = false
	_fl_reset_confirm_box.add_theme_constant_override("separation", 5)
	var fl_conf_lbl := Label.new()
	fl_conf_lbl.text = "Labor-Gehege wirklich zurücksetzen?"
	fl_conf_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fl_conf_lbl.add_theme_font_size_override("font_size", 11)
	fl_conf_lbl.add_theme_color_override("font_color", UITheme.ACCENT_RED)
	_fl_reset_confirm_box.add_child(fl_conf_lbl)

	var fl_conf_row := HBoxContainer.new()
	fl_conf_row.add_theme_constant_override("separation", 6)
	var fl_conf_yes := Button.new()
	fl_conf_yes.text = "Ja, leeren"
	fl_conf_yes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl_conf_yes.custom_minimum_size = Vector2(0, 30)
	fl_conf_yes.add_theme_font_size_override("font_size", 11)
	UITheme.style_primary_button(fl_conf_yes, UITheme.ACCENT_RED)
	fl_conf_yes.pressed.connect(_on_freelab_reset)
	fl_conf_row.add_child(fl_conf_yes)

	var fl_conf_no := Button.new()
	fl_conf_no.text = "Abbrechen"
	fl_conf_no.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fl_conf_no.custom_minimum_size = Vector2(0, 30)
	fl_conf_no.add_theme_font_size_override("font_size", 11)
	fl_conf_no.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_fl_reset_confirm_box.visible = false
		_fl_reset_btn.visible = true
	)
	fl_conf_row.add_child(fl_conf_no)
	_fl_reset_confirm_box.add_child(fl_conf_row)
	fl_reset_wrap.add_child(_fl_reset_confirm_box)
	_freelab_card.add_child(fl_reset_wrap)

	return panel


func _build_right_panel() -> Control:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(284, 0)
	panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 8)
	panel.add_child(root_v)

	# 3-Tab-Leiste: Tier | Statistik | Gehege (N)
	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 4)
	root_v.add_child(tab_bar)

	for entry in [["tier", "Tier"], ["stats", "Statistik"], ["gehege", "Gehege (0)"]]:
		var tkey := str(entry[0])
		var tb := Button.new()
		tb.text = str(entry[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 34)
		tb.add_theme_font_size_override("font_size", 12)
		tb.pressed.connect(func() -> void:
			AudioMgr.play_sfx("ui_click")
			_switch_right_tab(tkey)
		)
		_right_tab_btns[tkey] = tb
		tab_bar.add_child(tb)

	# Kompakter Container (height: auto – scrollt nur in der Gehege-Liste bei vielen Tieren!)
	var views_stack := VBoxContainer.new()
	views_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_v.add_child(views_stack)

	# --- TAB 1: TIER (Steckbrief & Diagnose) ---
	var tier_v := VBoxContainer.new()
	tier_v.add_theme_constant_override("separation", 8)
	views_stack.add_child(tier_v)
	_right_tab_views["tier"] = tier_v

	var phdr := HBoxContainer.new()
	phdr.add_theme_constant_override("separation", 8)
	tier_v.add_child(phdr)

	_profile_swatch_host = Control.new()
	_profile_swatch_host.custom_minimum_size = Vector2(22, 22)
	phdr.add_child(_profile_swatch_host)

	_profile_title_lbl = Label.new()
	_profile_title_lbl.text = "Steckbrief (Tier antippen)"
	_profile_title_lbl.add_theme_font_size_override("font_size", 15)
	_profile_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	_profile_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phdr.add_child(_profile_title_lbl)

	_profile_details_lbl = RichTextLabel.new()
	_profile_details_lbl.bbcode_enabled = true
	_profile_details_lbl.fit_content = true
	_profile_details_lbl.add_theme_font_size_override("normal_font_size", 13)
	_profile_details_lbl.text = "Klicke auf ein Plüsch-Monster auf der Wiese, um seine Merkmale & Erbanlagen zu sehen."
	tier_v.add_child(_profile_details_lbl)

	var pbtns := HBoxContainer.new()
	pbtns.add_theme_constant_override("separation", 6)
	tier_v.add_child(pbtns)

	_profile_btn_e1 = Button.new()
	_profile_btn_e1.text = "Als E1"
	_profile_btn_e1.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_btn_e1.custom_minimum_size = Vector2(0, 36)
	_profile_btn_e1.pressed.connect(func() -> void: _assign_selected_as_parent(1))
	pbtns.add_child(_profile_btn_e1)

	_profile_btn_e2 = Button.new()
	_profile_btn_e2.text = "Als E2"
	_profile_btn_e2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_btn_e2.custom_minimum_size = Vector2(0, 36)
	_profile_btn_e2.pressed.connect(func() -> void: _assign_selected_as_parent(2))
	pbtns.add_child(_profile_btn_e2)

	_profile_btn_pedigree = Button.new()
	_profile_btn_pedigree.text = "Stammbaum"
	_profile_btn_pedigree.custom_minimum_size = Vector2(0, 36)
	_profile_btn_pedigree.pressed.connect(_open_pedigree_for_selected)
	tier_v.add_child(_profile_btn_pedigree)

	_mystery_diag_panel = PanelContainer.new()
	_mystery_diag_panel.visible = false
	_mystery_diag_panel.add_theme_stylebox_override("panel", UITheme.make_box(Color(1.0, 0.96, 0.84), UITheme.ACCENT_GOLD, 10, 2, 10, 8))
	_mystery_diag_box = VBoxContainer.new()
	_mystery_diag_box.add_theme_constant_override("separation", 6)
	_mystery_diag_panel.add_child(_mystery_diag_box)
	tier_v.add_child(_mystery_diag_panel)

	# --- TAB 2: STATISTIK ---
	var stats_v := VBoxContainer.new()
	stats_v.visible = false
	stats_v.add_theme_constant_override("separation", 8)
	views_stack.add_child(stats_v)
	_right_tab_views["stats"] = stats_v

	var shdr := HBoxContainer.new()
	shdr.add_theme_constant_override("separation", 4)
	stats_v.add_child(shdr)
	var slbl := Label.new()
	slbl.text = "Merkmal:"
	slbl.add_theme_font_size_override("font_size", 13)
	slbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	shdr.add_child(slbl)

	for pair in [["coat", "Fell"], ["ears", "Ohren"], ["tail", "Schwanz"]]:
		var tk := str(pair[0])
		var sb := Button.new()
		sb.text = str(pair[1])
		sb.custom_minimum_size = Vector2(48, 30)
		sb.add_theme_font_size_override("font_size", 11)
		sb.pressed.connect(func() -> void:
			AudioMgr.play_sfx("ui_click")
			stats_trait = tk
			_refresh_graph()
		)
		_stats_trait_btns[tk] = sb
		shdr.add_child(sb)

	_graph_renderer = GraphRenderer.new()
	_graph_renderer.custom_minimum_size = Vector2(248, 198)
	stats_v.add_child(_graph_renderer)

	# Live-Zähler-Übersicht (Theorie vs. tatsächlich gezüchtet pro Phänotyp)
	_live_punnett_panel = PanelContainer.new()
	_live_punnett_panel.visible = false
	_live_punnett_panel.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.95, 0.98, 0.95), UITheme.ACCENT_GREEN, 10, 1, 10, 8))
	_live_punnett_box = VBoxContainer.new()
	_live_punnett_box.add_theme_constant_override("separation", 4)
	_live_punnett_panel.add_child(_live_punnett_box)
	stats_v.add_child(_live_punnett_panel)

	# --- TAB 3: GEHEGE (Liste & Archiv) ---
	var gehege_v := VBoxContainer.new()
	gehege_v.visible = false
	gehege_v.add_theme_constant_override("separation", 6)
	views_stack.add_child(gehege_v)
	_right_tab_views["gehege"] = gehege_v

	_archive_count_lbl = Label.new()
	_archive_count_lbl.text = "Gehege & Archiv (0)"
	_archive_count_lbl.add_theme_font_size_override("font_size", 13)
	_archive_count_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	gehege_v.add_child(_archive_count_lbl)

	var arch_scroll := ScrollContainer.new()
	arch_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	arch_scroll.custom_minimum_size = Vector2(0, 220)
	gehege_v.add_child(arch_scroll)

	_archive_list = VBoxContainer.new()
	_archive_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_archive_list.add_theme_constant_override("separation", 4)
	arch_scroll.add_child(_archive_list)

	_switch_right_tab("tier")
	return panel


func _build_breeding_deck() -> Control:
	var deck := PanelContainer.new()
	deck.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.BG_CARD, UITheme.BORDER_SOFT, 14, 1, 14, 10))

	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	deck.add_child(h)

	# Elternteil 1 Slot
	var s1 := _make_parent_slot_ui(1)
	h.add_child(s1)

	var x_lbl := Label.new()
	x_lbl.text = "×"
	x_lbl.add_theme_font_size_override("font_size", 24)
	x_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	h.add_child(x_lbl)

	# Elternteil 2 Slot
	var s2 := _make_parent_slot_ui(2)
	h.add_child(s2)

	h.add_child(VSeparator.new())

	# Wurfgröße: 1 Ei / 4er / +20 Statistik
	var lbox := HBoxContainer.new()
	lbox.add_theme_constant_override("separation", 4)
	h.add_child(lbox)
	for entry in [[1, "1 Ei"], [4, "4er-Wurf"], [20, "+20 Statistik"]]:
		var sz_val: int = int(entry[0])
		var lb := Button.new()
		lb.text = str(entry[1])
		lb.custom_minimum_size = Vector2(96 if sz_val == 20 else 78, 44)
		lb.add_theme_font_size_override("font_size", 12)
		if sz_val == 20:
			lb.tooltip_text = "Simuliert 20 Nachkommen sofort für Statistik & Archiv (ohne das 3D-Gehege zu überfüllen)."
		lb.pressed.connect(func() -> void:
			AudioMgr.play_sfx("ui_click")
			litter_size = sz_val
			_refresh_breeding_deck()
		)
		_litter_btns[sz_val] = lb
		lbox.add_child(lb)

	h.add_child(VSeparator.new())

	# Kreuzungsquadrat-Button
	_btn_punnett = Button.new()
	_btn_punnett.text = "Kreuzungsquadrat"
	_btn_punnett.custom_minimum_size = Vector2(165, 44)
	UITheme.style_primary_button(_btn_punnett, UITheme.ACCENT_BLUE)
	_btn_punnett.pressed.connect(_on_open_punnett)
	h.add_child(_btn_punnett)

	# Züchten!-Button (inkl. Vektor-Schloss-Icon wenn Pflicht-Quadrat noch offen)
	_btn_breed = Button.new()
	_btn_breed.text = "Züchten!"
	_btn_breed.custom_minimum_size = Vector2(142, 44)
	_breed_lock_icon = UITheme.make_vector_icon("lock", Color(0.48, 0.54, 0.60, 0.90), Vector2(15, 15))
	_breed_lock_icon.position = Vector2(14, 14)
	_breed_lock_icon.visible = false
	_btn_breed.add_child(_breed_lock_icon)
	UITheme.style_primary_button(_btn_breed, UITheme.ACCENT_GREEN)
	_btn_breed.pressed.connect(_on_breed_pressed)
	h.add_child(_btn_breed)

	return deck


func _make_parent_slot_ui(slot_num: int) -> PanelContainer:
	var border := UITheme.ACCENT_BLUE if slot_num == 1 else UITheme.ACCENT_ORANGE
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(198, 50)
	box.add_theme_stylebox_override("panel", UITheme.make_box(Color(1, 1, 1), border, 10, 2, 8, 5))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)

	var sw := Control.new()
	sw.custom_minimum_size = Vector2(20, 20)
	row.add_child(sw)

	var lbl := Label.new()
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.text = "Elternteil %d\n(wählen)" % slot_num
	row.add_child(lbl)

	var clr := Button.new()
	clr.text = "X"
	clr.custom_minimum_size = Vector2(28, 28)
	clr.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		if slot_num == 1: parent_a_id = -1
		else: parent_b_id = -1
		_sync_stage()
		_refresh_breeding_deck()
		_refresh_graph()
	)
	row.add_child(clr)

	if slot_num == 1:
		_slot_a_swatch = sw
		_slot_a_lbl = lbl
	else:
		_slot_b_swatch = sw
		_slot_b_lbl = lbl
	return box


func _build_settings_overlay() -> void:
	_settings_overlay = Control.new()
	_settings_overlay.visible = false
	_ui_root.add_child(_settings_overlay)
	_settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	_settings_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_settings_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(440, 310)
	card.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.BG_CARD, UITheme.ACCENT_BLUE, 16, 2, 20, 18))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	var ttl := Label.new()
	ttl.text = "Einstellungen"
	ttl.add_theme_font_size_override("font_size", 19)
	ttl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	v.add_child(ttl)

	_chk_predictions = CheckBox.new()
	_chk_predictions.text = "Vorhersage-Frage vor neuen Paarungen anzeigen"
	_chk_predictions.button_pressed = campaign.predictions_enabled
	_chk_predictions.toggled.connect(func(on: bool) -> void:
		campaign.predictions_enabled = on
		campaign.save_state()
	)
	v.add_child(_chk_predictions)

	var sep := HSeparator.new()
	v.add_child(sep)

	var l_lbl := Label.new()
	l_lbl.text = "Unterrichts-Komfort"
	l_lbl.add_theme_font_size_override("font_size", 12)
	l_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	v.add_child(l_lbl)

	_chk_teacher_unlock = CheckBox.new()
	_chk_teacher_unlock.text = "Alle Kapitel freischalten (Lehrkraft)"
	_chk_teacher_unlock.button_pressed = campaign.teacher_unlock_all
	_chk_teacher_unlock.toggled.connect(func(on: bool) -> void:
		if _updating_teacher_chk:
			return
		if on:
			if campaign.teacher_unlock_all:
				return
			# Checkbox zunächst zurückstellen, bis das Passwort "EAGLE" eingegeben wurde
			_updating_teacher_chk = true
			_chk_teacher_unlock.button_pressed = false
			_updating_teacher_chk = false
			_teacher_pw_box.visible = true
			_teacher_pw_edit.text = ""
			_teacher_pw_status.text = ""
			_teacher_pw_edit.grab_focus()
		else:
			campaign.teacher_unlock_all = false
			_teacher_pw_box.visible = false
			_teacher_pw_status.text = ""
			campaign.save_state()
			_refresh_header()
			_refresh_left_panel()
			_refresh_breeding_deck()
	)
	v.add_child(_chk_teacher_unlock)

	_teacher_pw_box = VBoxContainer.new()
	_teacher_pw_box.visible = false
	_teacher_pw_box.add_theme_constant_override("separation", 6)
	v.add_child(_teacher_pw_box)

	var pw_row := HBoxContainer.new()
	pw_row.add_theme_constant_override("separation", 6)
	_teacher_pw_box.add_child(pw_row)

	_teacher_pw_edit = LineEdit.new()
	_teacher_pw_edit.placeholder_text = "Lehrkraft-Passwort..."
	_teacher_pw_edit.secret = true
	_teacher_pw_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teacher_pw_edit.custom_minimum_size = Vector2(0, 34)
	_teacher_pw_edit.text_submitted.connect(func(_t: String) -> void: _submit_teacher_password())
	pw_row.add_child(_teacher_pw_edit)

	var pw_ok_btn := Button.new()
	pw_ok_btn.text = "Freischalten"
	pw_ok_btn.custom_minimum_size = Vector2(110, 34)
	UITheme.style_primary_button(pw_ok_btn, UITheme.ACCENT_GREEN)
	pw_ok_btn.pressed.connect(_submit_teacher_password)
	pw_row.add_child(pw_ok_btn)

	_teacher_pw_status = Label.new()
	_teacher_pw_status.add_theme_font_size_override("font_size", 12)
	_teacher_pw_box.add_child(_teacher_pw_status)

	var tut_btn := Button.new()
	tut_btn.text = "Tutorial erneut starten"
	tut_btn.custom_minimum_size = Vector2(0, 38)
	tut_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("select_pop")
		_settings_overlay.visible = false
		_start_tutorial_tour()
	)
	v.add_child(tut_btn)

	var cam_btn := Button.new()
	cam_btn.text = "Kamera-Ansicht zurücksetzen"
	cam_btn.custom_minimum_size = Vector2(0, 38)
	cam_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		stage.camera.reset_view()
	)
	v.add_child(cam_btn)

	var rst_btn := Button.new()
	rst_btn.text = "Fortschritt zurücksetzen (z. B. Schul-iPad)"
	rst_btn.custom_minimum_size = Vector2(0, 38)
	rst_btn.add_theme_color_override("font_color", UITheme.ACCENT_RED)
	rst_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		campaign.reset_all_progress()
		_settings_overlay.visible = false
		_sync_camera_block()
		_load_active_order("ord_01")
		_refresh_all_ui()
		_show_toast("Fortschritt wurde komplett zurückgesetzt.")
		call_deferred("_start_tutorial_tour")
	)
	v.add_child(rst_btn)

	var close_btn := Button.new()
	close_btn.text = "Schließen"
	close_btn.custom_minimum_size = Vector2(0, 40)
	UITheme.style_primary_button(close_btn, UITheme.ACCENT_BLUE)
	close_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_settings_overlay.visible = false
		_sync_camera_block()
	)
	v.add_child(close_btn)


func _build_complete_overlay() -> void:
	_complete_overlay = Control.new()
	_complete_overlay.visible = false
	_ui_root.add_child(_complete_overlay)
	_complete_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	_complete_overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_complete_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(490, 290)
	card.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.BG_CARD, UITheme.ACCENT_GOLD, 18, 3, 22, 18))
	center.add_child(card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	card.add_child(v)

	_complete_title_lbl = Label.new()
	_complete_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_complete_title_lbl.add_theme_font_size_override("font_size", 22)
	_complete_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN)
	v.add_child(_complete_title_lbl)

	_complete_stars_lbl = Label.new()
	_complete_stars_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_complete_stars_lbl.add_theme_font_size_override("font_size", 34)
	_complete_stars_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GOLD)
	v.add_child(_complete_stars_lbl)

	_complete_body_lbl = Label.new()
	_complete_body_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_complete_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_complete_body_lbl.add_theme_font_size_override("font_size", 14)
	v.add_child(_complete_body_lbl)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	v.add_child(row)

	_complete_next_btn = Button.new()
	_complete_next_btn.text = "Nächster Auftrag ->"
	_complete_next_btn.custom_minimum_size = Vector2(180, 42)
	UITheme.style_primary_button(_complete_next_btn, UITheme.ACCENT_GREEN)
	_complete_next_btn.pressed.connect(_on_next_order_clicked)
	row.add_child(_complete_next_btn)

	var stay_btn := Button.new()
	stay_btn.text = "Weiter züchten"
	stay_btn.custom_minimum_size = Vector2(120, 42)
	stay_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		_complete_overlay.visible = false
		_sync_camera_block()
	)
	row.add_child(stay_btn)


# ==============================================================================
# SPIELLOGIK & ZUSTANDSWECHSEL
# ==============================================================================

func _load_active_order(order_id: String) -> void:
	var order_item := campaign.get_order(order_id)
	campaign.active_order_id = str(order_item["id"])
	campaign.active_chapter_id = str(order_item["chapter"])
	campaign.game_mode = "campaign"
	campaign.reset_order_tracking()

	predicted_pairs.clear()
	pending_prediction_result.clear()
	creatures = campaign.create_starter_creatures_for_order(campaign.active_order_id, 1)
	next_creature_id = creatures.size() + 1

	# Fokus-Merkmal für Statistik setzen
	var ftraits: Array = order_item.get("focus_traits", ["coat"])
	stats_trait = str(ftraits[0]) if ftraits.size() > 0 else "coat"

	# Bei 2 Starttieren direkt bequem als E1/E2 vorsetzen; bei Geheimnis-Aufträgen (>=3 Tiere) bewusst wählen lassen!
	if creatures.size() == 2:
		parent_a_id = int(creatures[0]["id"])
		parent_b_id = int(creatures[1]["id"])
	else:
		parent_a_id = int(creatures[0]["id"]) if creatures.size() > 0 else -1
		parent_b_id = -1

	selected_creature_id = int(creatures[0]["id"]) if creatures.size() > 0 else -1
	if _order_hint_lbl:
		_order_hint_lbl.visible = false
	if _quick20_panel:
		_quick20_panel.visible = false
	stage.clear_all_rigs()
	_sync_stage()


func _load_free_lab(chapter_id: String) -> void:
	campaign.active_chapter_id = chapter_id
	campaign.game_mode = "free_lab"
	predicted_pairs.clear()
	pending_prediction_result.clear()

	if campaign.free_lab_rosters.has(chapter_id) and (campaign.free_lab_rosters[chapter_id] is Array) and (campaign.free_lab_rosters[chapter_id] as Array).size() > 0:
		creatures = (campaign.free_lab_rosters[chapter_id] as Array).duplicate(true)
	else:
		creatures = campaign.create_default_free_lab_creatures(chapter_id, 1)
		_save_free_lab_roster()

	var max_id := 0
	for c in creatures:
		max_id = maxi(max_id, int(c["id"]))
	next_creature_id = max_id + 1
	parent_a_id = int(creatures[0]["id"]) if creatures.size() > 0 else -1
	parent_b_id = int(creatures[1]["id"]) if creatures.size() > 1 else -1
	selected_creature_id = parent_a_id
	if _quick20_panel:
		_quick20_panel.visible = false
	_enforce_stage_limit()
	stage.clear_all_rigs()
	_sync_stage()


func _save_free_lab_roster() -> void:
	if campaign.game_mode == "free_lab":
		campaign.free_lab_rosters[campaign.active_chapter_id] = creatures.duplicate(true)
		campaign.save_state()


func _on_chapter_clicked(chapter_id: String) -> void:
	AudioMgr.play_sfx("ui_click")
	if campaign.game_mode != "free_lab" and not campaign.is_chapter_unlocked(chapter_id):
		_show_toast("[Zu] " + campaign.chapter_unlock_hint(chapter_id), 4.5)
		return
	if campaign.game_mode == "free_lab":
		_load_free_lab(chapter_id)
	else:
		var ch_orders := campaign.get_orders_for_chapter(chapter_id)
		if ch_orders.size() > 0:
			_load_active_order(str(ch_orders[0]["id"]))
	_refresh_all_ui()


func _set_game_mode(mode: String) -> void:
	AudioMgr.play_sfx("ui_click")
	if mode == campaign.game_mode:
		return
	if mode == "free_lab":
		_load_free_lab(campaign.active_chapter_id)
	else:
		# Falls im Freien Labor ein noch gesperrtes Kapitel gewählt war, zurück in ein freigeschaltetes Kapitel wechseln
		var target_ch := campaign.active_chapter_id
		if not campaign.is_chapter_unlocked(target_ch):
			var prev_ord := campaign.get_order(campaign.active_order_id)
			var prev_ch := str(prev_ord.get("chapter", GeneticsEngine.CHAPTER_DOM_REC))
			target_ch = prev_ch if campaign.is_chapter_unlocked(prev_ch) else GeneticsEngine.CHAPTER_DOM_REC
		var ch_orders := campaign.get_orders_for_chapter(target_ch)
		var target_id := campaign.active_order_id
		var ok := false
		for o in ch_orders:
			if str(o["id"]) == target_id and campaign.is_order_unlocked(target_id):
				ok = true
				break
		if not ok and ch_orders.size() > 0:
			target_id = str(ch_orders[0]["id"])
		_load_active_order(target_id)
	_refresh_all_ui()


func _set_language_mode(lmode: String) -> void:
	AudioMgr.play_sfx("ui_click")
	campaign.language_mode = lmode
	campaign.save_state()
	_refresh_all_ui()


func _get_creature_by_id(cid: int) -> Dictionary:
	for c in creatures:
		if int(c["id"]) == cid:
			return c
	return {}


func _all_creatures_dict() -> Dictionary:
	var d: Dictionary = {}
	for c in creatures:
		d[int(c["id"])] = c
	return d


func _on_creature_selected(cid: int) -> void:
	AudioMgr.play_sfx("select_pop")
	selected_creature_id = cid
	stage.trigger_creature_hop(cid)
	_sync_stage()
	_refresh_profile()
	_refresh_archive_list()


func _select_creature_and_ensure_visible(cid: int) -> void:
	var c := _get_creature_by_id(cid)
	if c.is_empty():
		return
	if bool(c.get("archived", false)):
		c["archived"] = false
		_enforce_stage_limit(cid)
	selected_creature_id = cid
	_sync_stage()
	stage.trigger_creature_hop(cid)
	_refresh_profile()
	_refresh_archive_list()


func _assign_selected_as_parent(slot_num: int) -> void:
	if selected_creature_id < 0:
		return
	var c := _get_creature_by_id(selected_creature_id)
	if c.is_empty():
		return
	AudioMgr.play_sfx("plush_bounce")
	c["archived"] = false
	if slot_num == 1:
		if parent_b_id == selected_creature_id:
			parent_b_id = -1
		parent_a_id = selected_creature_id
	else:
		if parent_a_id == selected_creature_id:
			parent_a_id = -1
		parent_b_id = selected_creature_id
	_enforce_stage_limit(selected_creature_id)
	_sync_stage()
	stage.trigger_creature_hop(selected_creature_id)
	_refresh_breeding_deck()
	_refresh_graph()
	_refresh_archive_list()


func _enforce_stage_limit(protected_id: int = -1) -> void:
	## Performance-Schutz: Maximal 15 aktive 3D-Modelle gleichzeitig auf dem Gehege;
	## ältere Nicht-Eltern rutschen sauber ins Archiv.
	var active: Array = []
	for c in creatures:
		if not bool(c.get("archived", false)):
			active.append(c)

	while active.size() > DioramaStage.MAX_VISIBLE_CREATURES:
		var archived_one := false
		for c in active:
			var cid := int(c["id"])
			var is_protected := (
				cid == parent_a_id
				or cid == parent_b_id
				or cid == protected_id
				or cid == selected_creature_id
				or bool(c.get("is_genotype_hidden", false))
			)
			if not is_protected:
				c["archived"] = true
				active.erase(c)
				archived_one = true
				break
		if not archived_one:
			# Notfall: ältestes nicht-Elterntier archivieren
			for c in active:
				var cid := int(c["id"])
				if cid != parent_a_id and cid != parent_b_id:
					c["archived"] = true
					active.erase(c)
					archived_one = true
					break
			if not archived_one:
				break


func _sync_stage() -> void:
	stage.sync_creatures(creatures, parent_a_id, parent_b_id, selected_creature_id)


func _sync_camera_block() -> void:
	var any_modal := (
		(_punnett_modal != null and _punnett_modal.visible)
		or (_prediction_modal != null and _prediction_modal.visible)
		or (_pedigree_modal != null and _pedigree_modal.visible)
		or (_settings_overlay != null and _settings_overlay.visible)
		or (_complete_overlay != null and _complete_overlay.visible)
		or (_tutorial_overlay != null and _tutorial_overlay.visible)
	)
	if stage and stage.camera:
		stage.camera.input_blocked = any_modal


func _get_active_traits() -> Array:
	## Didaktische Reduktion: Nur die für den aktuellen Auftrag relevanten Merkmale anzeigen!
	## Erst im Freien Labor oder bei di-/trihybriden Aufträgen erscheinen mehrere Merkmale.
	if campaign.game_mode == "free_lab":
		return ["coat", "ears", "tail"]
	var order_item := campaign.get_order(campaign.active_order_id)
	var ftraits: Array = order_item.get("focus_traits", ["coat"])
	return ftraits if ftraits.size() > 0 else ["coat"]


func _switch_right_tab(tab_key: String) -> void:
	_active_right_tab = tab_key
	for k in _right_tab_views.keys():
		(_right_tab_views[k] as Control).visible = (str(k) == tab_key)
	for k in _right_tab_btns.keys():
		var b: Button = _right_tab_btns[k]
		if str(k) == tab_key:
			UITheme.style_primary_button(b, UITheme.ACCENT_BLUE)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")
			b.remove_theme_color_override("font_color")
			b.remove_theme_color_override("font_hover_color")


func _start_tutorial_tour() -> void:
	if _tutorial_overlay == null:
		return
	# Beide Sidebars sicher aufklappen, damit alle Spotlight-Ziele sichtbar sind
	if _left_collapsed:
		_left_collapsed = false
		_left_panel.visible = true
		_left_toggle_icon.set_icon("chevron_left")
	if _right_collapsed:
		_right_collapsed = false
		_right_panel.visible = true
		_right_toggle_icon.set_icon("chevron_right")

	var steps := [
		{
			"title": "Willkommen bei Mendels Kreaturen!",
			"body": "Hier entdeckst du die Mendelschen Regeln als Züchterin oder Züchter. Erfülle die Bestellaufträge, schalte neue Kapitel frei und erforsche Vererbung in 3D!",
			"target": null,
			"placement": "center",
		},
		{
			"title": "Aufträge (linke Leiste)",
			"body": "Hier stehen der aktuelle Kundenwunsch, das Zuchtziel und dein Fortschritt. Schließe alle Aufträge eines Kapitels ab, um das nächste Kapitel freizuschalten.",
			"target": _left_panel,
			"placement": "right",
		},
		{
			"title": "3D-Gehege (Mitte)",
			"body": "Ziehe mit der Maus oder dem Finger, um die Kamera zu drehen, und zoome mit dem Mausrad oder zwei Fingern. Tippe eine Kreatur an, um sie auszuwählen!",
			"target": _center_3d_space,
			"placement": "center",
		},
		{
			"title": "Zucht-Leiste (unten)",
			"body": "Wähle hier zwei Elterntiere (E1 x E2), öffne das interaktive Kreuzungsquadrat und züchte neue Nachkommen (1 Ei, 4er-Wurf oder +20 Schnellzucht).",
			"target": _breeding_deck,
			"placement": "top",
		},
		{
			"title": "Tier-Infos, Statistik & Gehege",
			"body": "In der rechten Seitenleiste wechselst du per Tab zwischen dem Steckbrief (Phänotyp/Genotyp), der Live-Statistik und der Liste aller Tiere im Gehege.",
			"target": _right_panel,
			"placement": "left",
		},
	]
	_tutorial_overlay.start_tour(steps)
	_sync_camera_block()


# ==============================================================================
# ZÜCHTEN, VORHERSAGE & SCHLÜPFEN
# ==============================================================================

func _on_open_punnett() -> void:
	var pa := _get_creature_by_id(parent_a_id)
	var pb := _get_creature_by_id(parent_b_id)
	if pa.is_empty() or pb.is_empty():
		AudioMgr.play_sfx("ui_click")
		_show_toast("Wähle zuerst Elternteil 1 und Elternteil 2 aus!")
		return
	AudioMgr.play_sfx("select_pop")
	var ftraits := _get_active_traits()
	var matching_kids := _get_offspring_for_parents(parent_a_id, parent_b_id)
	_punnett_modal.open_for_parents(pa, pb, campaign.active_chapter_id, campaign.language_mode, ftraits, matching_kids)
	_sync_camera_block()


func _get_offspring_for_parents(pa_id: int, pb_id: int) -> Array:
	var list: Array = []
	for c in creatures:
		if int(c.get("gen_num", 0)) < 1:
			continue
		var cpa := int(c.get("parent_a_id", -1))
		var cpb := int(c.get("parent_b_id", -1))
		if (cpa == pa_id and cpb == pb_id) or (cpa == pb_id and cpb == pa_id):
			list.append(c)
	return list


func _on_punnett_completed() -> void:
	var was_locked := campaign.is_punnett_required_for_active_order() and not campaign.current_order_used_punnett
	campaign.current_order_used_punnett = true
	_refresh_left_panel()
	_refresh_breeding_deck()
	_refresh_graph()
	if was_locked:
		_show_toast("Schritt 1 erledigt! Züchten ist jetzt freigeschaltet – teste dein Quadrat live!", 4.8)


func _on_breed_pressed() -> void:
	if stage.is_hatching():
		return
	var pa := _get_creature_by_id(parent_a_id)
	var pb := _get_creature_by_id(parent_b_id)
	if pa.is_empty() or pb.is_empty():
		AudioMgr.play_sfx("ui_click")
		_show_toast("Setze zuerst zwei verschiedene Elterntiere in E1 und E2!")
		return
	if int(pa["id"]) == int(pb["id"]):
		_show_toast("Bitte wähle zwei verschiedene Tiere als Eltern aus!")
		return

	# Pflicht-Schritt 1 bei Schlüsselaufträgen (1, 2, 7, 8, 10, 11): Erst Kreuzungsquadrat lösen!
	if campaign.is_punnett_required_for_active_order() and not campaign.current_order_used_punnett:
		AudioMgr.play_sfx("select_pop")
		_show_toast("Schritt 1: Löse zuerst das Kreuzungsquadrat für E1 x E2!", 4.2)
		_on_open_punnett()
		return

	# Vorhersage-Frage (einmal pro neuer Eltern-Kombination, sofern aktiviert)
	var target_info := _pick_prediction_target(pa, pb)
	var pair_key := "%d_%d_%s" % [mini(parent_a_id, parent_b_id), maxi(parent_a_id, parent_b_id), str(target_info["trait"])]
	if campaign.predictions_enabled and not predicted_pairs.has(pair_key):
		predicted_pairs[pair_key] = true
		_prediction_modal.open_prediction(
			pa, pb, campaign.active_chapter_id, campaign.language_mode,
			str(target_info["trait"]), str(target_info["value"]), str(target_info["label"])
		)
		_sync_camera_block()
		return

	pending_prediction_result.clear()
	_execute_breeding(pa, pb)


func _pick_prediction_target(_pa: Dictionary, _pb: Dictionary) -> Dictionary:
	# Passend zum aktiven Auftrag bzw. aktiven Statistik-Merkmal eine spannende Vorhersage wählen
	if campaign.game_mode == "campaign":
		var order_item := campaign.get_order(campaign.active_order_id)
		var goal: Dictionary = order_item.get("goal", {})
		var req_p: Dictionary = goal.get("required_phenotype", {})
		if req_p.has("coat"):
			var c := str(req_p["coat"])
			return {"trait": "coat", "value": c, "label": GeneticsEngine.coat_label(c, campaign.language_mode)}
		if req_p.has("ears"):
			var e := str(req_p["ears"])
			return {"trait": "ears", "value": e, "label": GeneticsEngine.ears_label(e)}
		if str(goal.get("type", "")) == "all_coat_phenotypes":
			var mid := "green" if campaign.active_chapter_id == GeneticsEngine.CHAPTER_INTERMEDIATE else "spotted"
			return {"trait": "coat", "value": mid, "label": GeneticsEngine.coat_label(mid, campaign.language_mode)}

	# Fallback je nach Kapitel
	if campaign.active_chapter_id == GeneticsEngine.CHAPTER_INTERMEDIATE:
		return {"trait": "coat", "value": "green", "label": GeneticsEngine.coat_label("green", campaign.language_mode)}
	if campaign.active_chapter_id == GeneticsEngine.CHAPTER_CODOMINANT:
		return {"trait": "coat", "value": "spotted", "label": GeneticsEngine.coat_label("spotted", campaign.language_mode)}
	return {"trait": "coat", "value": "yellow", "label": "Gelbes Fell"}


func _on_prediction_submitted(result: Dictionary) -> void:
	_sync_camera_block()
	pending_prediction_result = result
	campaign.total_predictions += 1
	if bool(result.get("correct", false)):
		campaign.correct_predictions += 1
		campaign.current_order_prediction_hit = true
	campaign.save_state()

	var pa := _get_creature_by_id(parent_a_id)
	var pb := _get_creature_by_id(parent_b_id)
	if not pa.is_empty() and not pb.is_empty():
		_execute_breeding(pa, pb)


func _execute_breeding(pa: Dictionary, pb: Dictionary) -> void:
	campaign.current_order_breedings += 1
	var batch: Array = []
	for i in range(litter_size):
		var child := GeneticsEngine.breed(pa, pb, campaign.active_chapter_id, next_creature_id, _rng)
		next_creature_id += 1
		batch.append(child)

	if litter_size >= 20:
		# +20 Statistik-Test (Vorschlag A): Alle 20 Nachkommen direkt in Statistik & Archiv,
		# kein Überfüllen der 3D-Wiese + transparentes Ergebnis-Banner mit Farb-Badges!
		AudioMgr.play_sfx("egg_hatch")
		for idx in range(batch.size()):
			batch[idx]["archived"] = true
			creatures.append(batch[idx])
		_show_quick20_banner(pa, pb, batch)
		_finalize_hatch(batch, true)
	else:
		# 1 Ei oder 4er-Wurf mit 3D-Ei-Animation im Nest!
		if _quick20_panel:
			_quick20_panel.visible = false
		_btn_breed.disabled = true
		stage.start_egg_hatch(batch)


func _show_quick20_banner(pa: Dictionary, pb: Dictionary, batch: Array) -> void:
	if _quick20_panel == null or _quick20_chips_box == null:
		return
	for ch in _quick20_chips_box.get_children():
		ch.queue_free()

	_quick20_title_lbl.text = "+%d Statistik-Test: %s × %s" % [batch.size(), str(pa["name"]), str(pb["name"])]

	var counts: Dictionary = {}
	for b in batch:
		var ck := str(b["phenotype"]["coat"])
		counts[ck] = int(counts.get(ck, 0)) + 1

	var order := ["blue", "green", "spotted", "yellow"]
	for ck in order:
		if not counts.has(ck):
			continue
		var cnt := int(counts[ck])
		var pct := int(round(float(cnt) * 100.0 / float(maxi(1, batch.size()))))
		var chip := PanelContainer.new()
		chip.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.96, 0.98, 1.0), UITheme.BORDER_SOFT, 10, 1, 10, 6))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.add_child(UITheme.make_coat_swatch(ck, Vector2(16, 16)))
		var lbl := Label.new()
		lbl.text = "%s: %d× (%d %%)" % [GeneticsEngine.coat_short_label(ck), cnt, pct]
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		row.add_child(lbl)
		chip.add_child(row)
		_quick20_chips_box.add_child(chip)

	_quick20_sub_lbl.text = "Alle %d Nachkommen wurden direkt in Statistik & Gehege-Archiv erfasst (3D-Gehege bleibt übersichtlich)." % batch.size()
	_quick20_panel.visible = true


func _on_eggs_hatched(offspring_list: Array) -> void:
	_btn_breed.disabled = false
	for child in offspring_list:
		creatures.append(child)
	_enforce_stage_limit(int(offspring_list[-1]["id"]) if offspring_list.size() > 0 else -1)
	_finalize_hatch(offspring_list, false)


func _finalize_hatch(batch: Array, is_quick20: bool = false) -> void:
	if not is_quick20 and batch.size() > 0:
		selected_creature_id = int(batch[0]["id"])
	_sync_stage()
	_save_free_lab_roster()
	_show_post_hatch_feedback(batch)
	_refresh_all_ui()
	_check_campaign_completion()


func _show_post_hatch_feedback(batch: Array) -> void:
	if batch.is_empty():
		return
	if not pending_prediction_result.is_empty():
		var pr := pending_prediction_result
		pending_prediction_result.clear()
		if bool(pr.get("is_mystery", false)):
			var ok_txt := "Starke Hypothese!" if bool(pr["correct"]) else "Guter Versuch – merke dir: Ein rezessives Junges beweist Mischerbigkeit!"
			_show_toast("%s Prüfe nun die %d Nachkommen und stelle im Steckbrief deine Diagnose." % [ok_txt, batch.size()], 5.5)
		else:
			var tk := str(pr["target_trait"])
			var tv := str(pr["target_value"])
			var hits := 0
			for b in batch:
				if str(b["phenotype"][tk]) == tv:
					hits += 1
			var actual_pct := int(round(float(hits) * 100.0 / float(batch.size())))
			var exp_pct := int(pr["expected_pct"])
			var ch_pct := int(pr["chosen_pct"])
			var verdict := "Volltreffer bei deiner Vermutung!" if bool(pr["correct"]) else "Spannender Vergleich!"
			var rnd_note := ""
			if absi(actual_pct - exp_pct) >= 15 and batch.size() <= 4:
				rnd_note = " (Kleine Stichprobe – Zufall schwankt! Teste gern +20!)"
			_show_toast("%s Vermutung: %d %% · Theorie: %d %% · Ergebnis: %d von %d (%d %%)%s" % [
				verdict, ch_pct, exp_pct, hits, batch.size(), actual_pct, rnd_note
			], 6.2)
		return

	if batch.size() == 1:
		var c: Dictionary = batch[0]
		_show_toast("%s ist geschlüpft! (%s)" % [str(c["name"]), GeneticsEngine.phenotype_summary(c["phenotype"], campaign.language_mode)], 3.8)
	else:
		var counts: Dictionary = {}
		for b in batch:
			var ck := GeneticsEngine.coat_short_label(str(b["phenotype"]["coat"]))
			counts[ck] = int(counts.get(ck, 0)) + 1
		var parts: Array[String] = []
		for k in counts.keys():
			parts.append("%d× %s" % [int(counts[k]), str(k)])
		_show_toast("%d Nachkommen geschlüpft: %s" % [batch.size(), ", ".join(parts)], 4.5)


func _show_toast(msg: String, duration: float = 3.5) -> void:
	if _toast_lbl == null or _toast_panel == null:
		return
	_toast_lbl.text = msg
	_toast_panel.visible = true
	_toast_timer = duration


# ==============================================================================
# GEHEIMNIS-TIER DIAGNOSE & KAMPAGNEN-ABSCHLUSS
# ==============================================================================

func _has_tested_mystery_with_recessive(mystery_creature: Dictionary, trait_key: String) -> Dictionary:
	var mid := int(mystery_creature["id"])
	var total_children := 0
	var rec_children := 0
	var tested_with_rec_partner := false
	var rec_allele := "f" if trait_key == "coat" else ("o" if trait_key == "ears" else "s")
	var rec_pheno := "yellow" if trait_key == "coat" else ("round" if trait_key == "ears" else "smooth")
	var all_d := _all_creatures_dict()

	for c in creatures:
		var pa := int(c.get("parent_a_id", -1))
		var pb := int(c.get("parent_b_id", -1))
		if pa != mid and pb != mid:
			continue
		var other_id := pb if pa == mid else pa
		if all_d.has(other_id):
			var other: Dictionary = all_d[other_id]
			var opair: Array = other["genotype"][trait_key]
			if str(opair[0]) == rec_allele and str(opair[1]) == rec_allele:
				tested_with_rec_partner = true
				total_children += 1
				if str(c["phenotype"][trait_key]) == rec_pheno:
					rec_children += 1
	return {
		"tested_valid": tested_with_rec_partner,
		"total": total_children,
		"rec_count": rec_children,
	}


func _on_diagnose_trait(creature_id: int, trait_key: String, guess_homozygous: bool) -> void:
	var c := _get_creature_by_id(creature_id)
	if c.is_empty():
		return
	var test_info := _has_tested_mystery_with_recessive(c, trait_key)
	if not bool(test_info["tested_valid"]) or int(test_info["total"]) < 1:
		AudioMgr.play_sfx("ui_click")
		var rec_desc := "gelben Tier (ff)" if trait_key == "coat" else "rundohrigen Tier (oo)"
		_show_toast("Führe zuerst eine Testkreuzung mit dem %s durch, damit du echte Beweise hast!" % rec_desc, 4.8)
		return

	var actually_homo := GeneticsEngine.is_homozygous(c["genotype"][trait_key])
	if guess_homozygous == actually_homo:
		AudioMgr.play_sfx("predict_correct")
		c["diagnosed_traits"][trait_key] = true
		var pair_str := GeneticsEngine.format_pair(trait_key, c["genotype"][trait_key], campaign.active_chapter_id, false)
		var evidence := ""
		if actually_homo:
			evidence = "Alle %d Testkreuzungs-Nachkommen zeigten das starke/dominante Merkmal!" % int(test_info["total"])
		else:
			evidence = "%d von %d Nachkommen zeigten das schwache/rezessive Merkmal!" % [int(test_info["rec_count"]), int(test_info["total"])]
		_show_toast("OK: Richtig entlarvt: %s (%s)" % [pair_str, evidence], 5.2)
		_sync_stage()
		_refresh_all_ui()
		_check_campaign_completion()
	else:
		AudioMgr.play_sfx("plush_bounce")
		if int(test_info["rec_count"]) > 0:
			_show_toast("Schau genau hin: Es sind bereits %d rezessive/schwache Junge geschlüpft – also MUSS das Tier mischerbig sein!" % int(test_info["rec_count"]), 5.2)
		else:
			_show_toast("Noch kein Beweis dafür! Züchte bei Bedarf noch einen 4er-Wurf mit dem rezessiven Testpartner und prüfe genau.", 4.8)


func _check_campaign_completion() -> void:
	if campaign.game_mode != "campaign":
		return
	var res := campaign.evaluate_order_goal(campaign.active_order_id, creatures)
	if bool(res["completed"]) and not campaign.current_order_completed_popup_shown:
		campaign.current_order_completed_popup_shown = true
		var stars := campaign.compute_stars_for_current_order()
		var newly_unlocked := campaign.record_order_completion(campaign.active_order_id, stars)
		AudioMgr.play_sfx("star_jingle", -2.5, 0.0)
		_show_completion_popup(stars, newly_unlocked)
		_refresh_header()
		_refresh_left_panel()


func _show_completion_popup(stars: int, newly_unlocked: bool) -> void:
	var order_item := campaign.get_order(campaign.active_order_id)
	_complete_title_lbl.text = "Auftrag erfüllt!"
	_complete_stars_lbl.text = "%d / 3 Sterne" % stars

	var reasons: Array[String] = ["OK: Auftragsziel erreicht (+1 Stern)"]
	if campaign.current_order_used_punnett or campaign.current_order_prediction_hit:
		reasons.append("OK: Kreuzungsquadrat genutzt / Vorhersage getroffen (+1 Stern)")
	else:
		reasons.append("- Tipp für +1 *: Kreuzungsquadrat oder Vorhersage nutzen")
	if stars == 3:
		reasons.append("OK: Effizient & ohne Voll-Tipp gelöst (+1 Stern)")
	if newly_unlocked:
		reasons.append("\nNeues Kapitel freigeschaltet! Schau oben in die Kapitelleiste!")
		_show_toast("Neues Kapitel freigeschaltet!", 5.0)

	_complete_body_lbl.text = "%s\n\n%s" % [campaign.get_text(order_item, "title"), "\n".join(reasons)]

	# Gibt es einen nächsten Auftrag?
	var next_ord := _find_next_order_id(campaign.active_order_id)
	_complete_next_btn.visible = (next_ord != "")
	_complete_overlay.visible = true
	_sync_camera_block()


func _find_next_order_id(cur_id: String) -> String:
	for i in range(campaign.orders.size() - 1):
		if str(campaign.orders[i]["id"]) == cur_id:
			var nxt: Dictionary = campaign.orders[i + 1]
			if campaign.is_chapter_unlocked(str(nxt["chapter"])):
				return str(nxt["id"])
	return ""


func _on_next_order_clicked() -> void:
	AudioMgr.play_sfx("select_pop")
	_complete_overlay.visible = false
	_sync_camera_block()
	var nxt := _find_next_order_id(campaign.active_order_id)
	if nxt != "":
		_load_active_order(nxt)
		_refresh_all_ui()


func _on_show_hint() -> void:
	AudioMgr.play_sfx("ui_click")
	campaign.current_order_used_hint = true
	var order_item := campaign.get_order(campaign.active_order_id)
	_order_hint_lbl.text = "Tipp: " + campaign.get_text(order_item, "hint")
	_order_hint_lbl.visible = true


func _on_freelab_add_custom() -> void:
	AudioMgr.play_sfx("select_pop")
	var coat_map := [["F", "F"], ["F", "f"], ["f", "f"]]
	var ears_map := [["O", "O"], ["O", "o"], ["o", "o"]]
	var tail_map := [["S", "S"], ["S", "s"], ["s", "s"]]
	var c_pair: Array = coat_map[_fl_coat_opt.selected]
	var e_pair: Array = ears_map[_fl_ears_opt.selected]
	var t_pair: Array = tail_map[_fl_tail_opt.selected]

	var hidden: Array = []
	if _fl_mystery_chk.button_pressed and campaign.active_chapter_id == GeneticsEngine.CHAPTER_DOM_REC:
		if str(c_pair[0]) == "F":
			hidden.append("coat")
		if str(e_pair[0]) == "O":
			hidden.append("ears")

	var nc := GeneticsEngine.make_creature(
		next_creature_id,
		"Labor-%d" % next_creature_id,
		c_pair,
		e_pair,
		t_pair,
		campaign.active_chapter_id,
		0,
		-1,
		-1,
		hidden,
		_rng.randf_range(0.5, 45.0)
	)
	next_creature_id += 1
	creatures.append(nc)
	_enforce_stage_limit(int(nc["id"]))
	selected_creature_id = int(nc["id"])
	_sync_stage()
	_save_free_lab_roster()
	_refresh_all_ui()
	_show_toast("Neues Starttier %s ins Gehege gesetzt!" % str(nc["name"]))


func _on_freelab_reset() -> void:
	AudioMgr.play_sfx("ui_click")
	if _fl_reset_confirm_box != null:
		_fl_reset_confirm_box.visible = false
	if _fl_reset_btn != null:
		_fl_reset_btn.visible = true
	campaign.free_lab_rosters.erase(campaign.active_chapter_id)
	_load_free_lab(campaign.active_chapter_id)
	_refresh_all_ui()
	_show_toast("Freies Labor zurückgesetzt.")


func _open_pedigree_for_selected() -> void:
	if selected_creature_id < 0:
		return
	AudioMgr.play_sfx("select_pop")
	_pedigree_modal.open_for_creature(selected_creature_id, _all_creatures_dict(), campaign.language_mode, _get_active_traits())
	_sync_camera_block()


func _submit_teacher_password() -> void:
	if _teacher_pw_edit.text.strip_edges() == "EAGLE":
		AudioMgr.play_sfx("predict_correct")
		campaign.teacher_unlock_all = true
		campaign.save_state()
		_updating_teacher_chk = true
		_chk_teacher_unlock.button_pressed = true
		_updating_teacher_chk = false
		_teacher_pw_box.visible = false
		_teacher_pw_status.text = ""
		_refresh_header()
		_refresh_left_panel()
		_refresh_breeding_deck()
		_show_toast("Alle Kapitel & Züchten wurden freigeschaltet!")
	else:
		AudioMgr.play_sfx("ui_click")
		_teacher_pw_status.text = "Falsches Passwort!"
		_teacher_pw_status.add_theme_color_override("font_color", UITheme.ACCENT_RED)
		_teacher_pw_edit.text = ""
		_teacher_pw_edit.grab_focus()


# ==============================================================================
# UI-AKTUALISIERUNG
# ==============================================================================

func _refresh_all_ui() -> void:
	_refresh_header()
	_refresh_left_panel()
	_refresh_profile()
	_refresh_breeding_deck()
	_refresh_graph()
	_refresh_archive_list()


func _refresh_header() -> void:
	_stars_hdr_lbl.text = "Sterne: %d/%d" % [campaign.get_total_stars(), campaign.get_max_stars()]
	for ch in campaign.chapters:
		var ch_id := str(ch["id"])
		var b: Button = _chapter_buttons[ch_id]
		var lock_ic: UITheme.VectorIconControl = _chapter_lock_icons[ch_id]
		var is_freelab := (campaign.game_mode == "free_lab")
		var unlocked := is_freelab or campaign.is_chapter_unlocked(ch_id)
		var done_n := campaign.get_completed_count_in_chapter(ch_id)
		var total_n := campaign.get_orders_for_chapter(ch_id).size()
		lock_ic.visible = not unlocked
		b.disabled = not unlocked
		var pad := "     " if not unlocked else ""
		if is_freelab:
			b.text = str(ch["short_title"])
		else:
			b.text = "%s%s (%d/%d)" % [pad, str(ch["short_title"]), done_n, total_n]
		if unlocked:
			UITheme.style_header_pill(b, ch_id == campaign.active_chapter_id, UITheme.ACCENT_BLUE)
			b.tooltip_text = campaign.get_text(ch, "title")
		else:
			b.add_theme_stylebox_override("disabled", UITheme.make_box(Color(1, 1, 1, 0.08), Color(1, 1, 1, 0.18), 9, 1, 10, 5))
			b.add_theme_color_override("font_disabled_color", Color(0.75, 0.80, 0.86, 0.72))
			b.tooltip_text = campaign.chapter_unlock_hint(ch_id)

	UITheme.style_header_pill(_btn_mode_campaign, campaign.game_mode == "campaign", UITheme.ACCENT_GREEN)
	UITheme.style_header_pill(_btn_mode_freelab, campaign.game_mode == "free_lab", UITheme.ACCENT_GREEN)
	if _mute_icon != null:
		_mute_icon.set_icon("speaker_off" if AudioMgr.muted else "speaker_on", Color(1, 1, 1, 1))

	# Didaktische Reduktion in der Merkmals-Legende (nur aktive Merkmale!)
	var active_traits := _get_active_traits()
	var leg_parts: Array[String] = []
	if active_traits.has("coat"):
		match campaign.active_chapter_id:
			GeneticsEngine.CHAPTER_INTERMEDIATE:
				leg_parts.append("Fell: F¹ = Blau · F² = Gelb · F¹F² = Grün (intermediär)")
			GeneticsEngine.CHAPTER_CODOMINANT:
				leg_parts.append("Fell: FB = Blau · FG = Gelb · FBFG = Gefleckt (kodominant)")
			_:
				leg_parts.append("Fell: F = Blau (dominant) · f = Gelb (rezessiv)")
	if active_traits.has("ears"):
		leg_parts.append("Ohren: O = Spitz (dom.) · o = Rund (rez.)")
	if active_traits.has("tail"):
		leg_parts.append("Schwanz: S = Buschig (dom.) · s = Glatt (rez.)")
	_allele_legend_lbl.text = "  |  ".join(leg_parts)


func _refresh_freelab_controls() -> void:
	if _fl_coat_opt == null:
		return
	match campaign.active_chapter_id:
		GeneticsEngine.CHAPTER_INTERMEDIATE:
			_fl_coat_opt.set_item_text(0, "Fell: Reinerbig Blau (F¹F¹)")
			_fl_coat_opt.set_item_text(1, "Fell: Mischerbig Grün (F¹F²)")
			_fl_coat_opt.set_item_text(2, "Fell: Reinerbig Gelb (F²F²)")
		GeneticsEngine.CHAPTER_CODOMINANT:
			_fl_coat_opt.set_item_text(0, "Fell: Reinerbig Blau (FBFB)")
			_fl_coat_opt.set_item_text(1, "Fell: Mischerbig Gefleckt (FBFG)")
			_fl_coat_opt.set_item_text(2, "Fell: Reinerbig Gelb (FGFG)")
		_:
			_fl_coat_opt.set_item_text(0, "Fell: Reinerbig Blau (FF)")
			_fl_coat_opt.set_item_text(1, "Fell: Mischerbig Blau (Ff)")
			_fl_coat_opt.set_item_text(2, "Fell: Reinerbig Gelb (ff)")
	if _fl_reset_confirm_box != null and _fl_reset_btn != null:
		_fl_reset_confirm_box.visible = false
		_fl_reset_btn.visible = true


func _refresh_left_panel() -> void:
	_campaign_card.visible = (campaign.game_mode == "campaign")
	_freelab_card.visible = (campaign.game_mode == "free_lab")
	if campaign.game_mode != "campaign":
		_refresh_freelab_controls()
		return

	# Auftrags-Auswahlleiste (nur 1. Auftrag im Kapitel offen, weitere erst nach Abschluss des vorherigen!)
	for ch in _order_selector_box.get_children():
		ch.queue_free()
	for o in campaign.get_orders_for_chapter(campaign.active_chapter_id):
		var oid := str(o["id"])
		var stars := int(campaign.order_stars.get(oid, 0))
		var unlocked := campaign.is_order_unlocked(oid)
		var b := Button.new()
		b.custom_minimum_size = Vector2(36, 36)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not unlocked
		b.text = ("%d%s" % [int(o["number"]), ("*" if stars > 0 else "")]) if unlocked else ""
		b.add_theme_font_size_override("font_size", 12)
		if not unlocked:
			b.add_theme_stylebox_override("disabled", UITheme.make_box(Color(0.90, 0.92, 0.94, 0.85), Color(0.76, 0.80, 0.84, 1.0), 8, 1, 2, 2))
			var lock_ic := UITheme.make_vector_icon("lock", Color(0.50, 0.56, 0.62, 0.90), Vector2(14, 14))
			lock_ic.set_anchors_preset(Control.PRESET_CENTER)
			lock_ic.position = Vector2(-7, -7)
			b.add_child(lock_ic)
			b.tooltip_text = campaign.order_unlock_hint(oid)
		elif oid == campaign.active_order_id:
			UITheme.style_primary_button(b, UITheme.ACCENT_BLUE)
		elif stars > 0:
			b.add_theme_stylebox_override("normal", UITheme.make_box(Color(0.92, 0.98, 0.92), UITheme.ACCENT_GREEN, 8, 1, 4, 4))
		b.pressed.connect(func() -> void:
			if not campaign.is_order_unlocked(oid):
				return
			AudioMgr.play_sfx("ui_click")
			_load_active_order(oid)
			_refresh_all_ui()
		)
		_order_selector_box.add_child(b)

	var order_item := campaign.get_order(campaign.active_order_id)
	_order_title_lbl.text = campaign.get_text(order_item, "title")

	var eval := campaign.evaluate_order_goal(campaign.active_order_id, creatures)
	var req_p := campaign.is_punnett_required_for_active_order()
	var s1_done := campaign.current_order_used_punnett
	var s2_done := bool(eval["completed"])

	# Karte 1: Kreuzungsquadrat (aktiv hervorgehoben bis erledigt, dann grün abgehakt)
	if s1_done:
		_step1_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.90, 0.98, 0.92), UITheme.ACCENT_GREEN, 10, 2, 10, 8))
		_step1_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN.darkened(0.20))
		_step1_lbl.text = "[OK] 1. Kreuzungsquadrat gelöst"
	elif req_p:
		_step1_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.90, 0.95, 1.0), UITheme.ACCENT_BLUE, 10, 2, 10, 8))
		_step1_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		_step1_lbl.text = "1. Kreuzungsquadrat ausfüllen"
	else:
		_step1_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.96, 0.97, 0.98), UITheme.BORDER_SOFT, 10, 1, 10, 8))
		_step1_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
		_step1_lbl.text = "1. Kreuzungsquadrat (Bonus +1 Stern)"

	# Karte 2: Zuchtziel (ausgegraut solange Pflicht-Schritt 1 offen; danach aktiv hervorgehoben; grün wenn erledigt)
	var short_step2 := _build_short_step2_text(order_item, eval)
	if s2_done:
		_step2_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.90, 0.98, 0.92), UITheme.ACCENT_GREEN, 10, 2, 10, 8))
		_step2_lbl.add_theme_color_override("font_color", UITheme.ACCENT_GREEN.darkened(0.20))
		_step2_lbl.text = "[OK] 2. " + short_step2
	elif req_p and not s1_done:
		_step2_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.94, 0.95, 0.96, 0.75), Color(0.82, 0.85, 0.88), 10, 1, 10, 8))
		_step2_lbl.add_theme_color_override("font_color", Color(0.54, 0.59, 0.65, 1.0))
		_step2_lbl.text = "2. " + short_step2
	else:
		_step2_card.add_theme_stylebox_override("panel", UITheme.make_box(Color(0.90, 0.95, 1.0), UITheme.ACCENT_BLUE, 10, 2, 10, 8))
		_step2_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
		_step2_lbl.text = "2. " + short_step2


func _build_short_step2_text(order_item: Dictionary, eval: Dictionary) -> String:
	var prog := str(eval.get("progress_text", "")).replace("Fortschritt: ", "")
	var goal: Dictionary = order_item.get("goal", {})
	var gtype := str(goal.get("type", ""))
	if gtype == "count_generation_match":
		var mc := int(goal.get("min_count", 4))
		return "Mind. %d Nachkommen züchten (%s)" % [mc, prog.replace(" passende Nachkommen", "")]
	elif gtype == "breed_phenotype":
		var req_p: Dictionary = goal.get("required_phenotype", {})
		var parts: Array[String] = []
		if req_p.has("coat"): parts.append(GeneticsEngine.coat_short_label(str(req_p["coat"])))
		if req_p.has("ears"): parts.append("spitzohrig" if str(req_p["ears"]) == "pointy" else "rundohrig")
		if req_p.has("tail"): parts.append("buschig" if str(req_p["tail"]) == "bushy" else "glatter Schwanz")
		return "Züchte: %s (%s)" % [" + ".join(parts), prog.replace(" Wunsch-Plüschi gezüchtet", "")]
	elif gtype == "all_coat_phenotypes":
		return "Alle 3 Farben nachweisen\n" + prog.replace("Nachgewiesen: ", "")
	elif gtype == "diagnose_mystery":
		return "Testkreuzung & Diagnose im Steckbrief\n" + prog.replace(" (Steckbrief öffnen)", "")
	return prog


func _refresh_profile() -> void:
	for ch in _profile_swatch_host.get_children():
		ch.queue_free()

	var c := _get_creature_by_id(selected_creature_id)
	if c.is_empty():
		_profile_title_lbl.text = "Steckbrief (Tier wählen)"
		_profile_details_lbl.text = "Tippe auf ein Plüsch-Monster im Gehege."
		_profile_btn_e1.disabled = true
		_profile_btn_e2.disabled = true
		_profile_btn_pedigree.disabled = true
		_mystery_diag_panel.visible = false
		return

	_profile_btn_e1.disabled = false
	_profile_btn_e2.disabled = false
	_profile_btn_pedigree.disabled = false

	var pheno: Dictionary = c["phenotype"]
	_profile_swatch_host.add_child(UITheme.make_coat_swatch(str(pheno["coat"]), Vector2(22, 22)))
	_profile_title_lbl.text = "%s (%s)" % [str(c["name"]), str(c["generation"])]

	var all_d := _all_creatures_dict()
	var pa_name := str(all_d[int(c["parent_a_id"])]["name"]) if all_d.has(int(c["parent_a_id"])) else "—"
	var pb_name := str(all_d[int(c["parent_b_id"])]["name"]) if all_d.has(int(c["parent_b_id"])) else "—"
	var parent_line := "Starttier (P)" if int(c["parent_a_id"]) < 0 else ("%s × %s" % [pa_name, pb_name])

	var active_traits := _get_active_traits()
	var geno_txt := GeneticsEngine.format_creature_genotype(c, active_traits)
	var pheno_lines: Array[String] = []
	if active_traits.has("coat"):
		pheno_lines.append(GeneticsEngine.coat_label(str(pheno["coat"]), campaign.language_mode))
	if active_traits.has("ears"):
		pheno_lines.append(GeneticsEngine.ears_label(str(pheno["ears"])))
	if active_traits.has("tail"):
		pheno_lines.append(GeneticsEngine.tail_label(str(pheno["tail"])))

	var coat_zyg := ""
	if active_traits.has("coat") and not GeneticsEngine.is_trait_hidden(c, "coat"):
		coat_zyg = " (%s)" % GeneticsEngine.zygosity_label(c["genotype"]["coat"], "forscher")

	_profile_details_lbl.text = "[b]Phänotyp:[/b]\n%s\n[b]Genotyp:[/b] [color=#2D7DD2]%s[/color]%s\n[b]Eltern:[/b] %s" % [
		"\n".join(pheno_lines),
		geno_txt,
		coat_zyg,
		parent_line,
	]

	# Geheimnis-Diagnose-Box aufbauen, falls noch versteckte Merkmale vorliegen
	for ch in _mystery_diag_box.get_children():
		ch.queue_free()
	var unresolved: Array[String] = []
	for tk in c.get("hidden_traits", []):
		if GeneticsEngine.is_trait_hidden(c, str(tk)):
			unresolved.append(str(tk))

	_mystery_diag_panel.visible = not unresolved.is_empty()
	if not unresolved.is_empty():
		var mh := Label.new()
		mh.text = "Geheimnis-Diagnose (%s)" % str(c["name"])
		mh.add_theme_font_size_override("font_size", 13)
		mh.add_theme_color_override("font_color", UITheme.ACCENT_ORANGE)
		_mystery_diag_box.add_child(mh)

		for tk in unresolved:
			var tinfo := _has_tested_mystery_with_recessive(c, tk)
			var tname := "Fellfarbe (F?)" if tk == "coat" else "Ohrenform (O?)"
			var status := ""
			if bool(tinfo["tested_valid"]):
				status = "Testkreuzung: n=%d (%d rezessiv/schwach)" % [int(tinfo["total"]), int(tinfo["rec_count"])]
			else:
				status = "Noch nicht mit rezessivem Partner (%s) gekreuzt!" % ("ff" if tk == "coat" else "oo")
			var ml := Label.new()
			ml.text = "%s\n%s" % [tname, status]
			ml.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			ml.add_theme_font_size_override("font_size", 11)
			_mystery_diag_box.add_child(ml)

			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			_mystery_diag_box.add_child(row)

			var homo_txt := ("Reinerbig (%s)" if campaign.language_mode == "entdecker" else "Homozygot (%s)") % ("FF" if tk == "coat" else "OO")
			var het_txt := ("Mischerbig (%s)" if campaign.language_mode == "entdecker" else "Heterozygot (%s)") % ("Ff" if tk == "coat" else "Oo")

			var b_homo := Button.new()
			b_homo.text = homo_txt
			b_homo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_homo.add_theme_font_size_override("font_size", 11)
			var tkey := tk
			var cid := int(c["id"])
			b_homo.pressed.connect(func() -> void: _on_diagnose_trait(cid, tkey, true))
			row.add_child(b_homo)

			var b_het := Button.new()
			b_het.text = het_txt
			b_het.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b_het.add_theme_font_size_override("font_size", 11)
			b_het.pressed.connect(func() -> void: _on_diagnose_trait(cid, tkey, false))
			row.add_child(b_het)


func _refresh_breeding_deck() -> void:
	_update_slot_ui(1, _get_creature_by_id(parent_a_id), _slot_a_swatch, _slot_a_lbl)
	_update_slot_ui(2, _get_creature_by_id(parent_b_id), _slot_b_swatch, _slot_b_lbl)

	# +20 Schnell in den ersten Aufträgen (1-3) ausblenden; ab Auftrag 4+ & im Freien Labor zeigen!
	var allow_20 := true
	if campaign.game_mode == "campaign":
		var cur_ord := campaign.get_order(campaign.active_order_id)
		allow_20 = int(cur_ord.get("number", 1)) >= 4
	if _litter_btns.has(20):
		(_litter_btns[20] as Button).visible = allow_20
	if not allow_20 and litter_size == 20:
		litter_size = 4

	for sz in _litter_btns.keys():
		var b: Button = _litter_btns[sz]
		if int(sz) == litter_size:
			UITheme.style_primary_button(b, UITheme.ACCENT_BLUE)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")
			b.remove_theme_color_override("font_color")
			b.remove_theme_color_override("font_hover_color")

	var is_breed_ready := (not _get_creature_by_id(parent_a_id).is_empty()) and (not _get_creature_by_id(parent_b_id).is_empty()) and (parent_a_id != parent_b_id)
	var needs_punnett := is_breed_ready and campaign.is_punnett_required_for_active_order() and not campaign.current_order_used_punnett
	_btn_punnett.disabled = not is_breed_ready
	_pulse_punnett = needs_punnett
	if needs_punnett:
		# Züchten deutlich deaktiviert & ausgegraut mit Schloss-Icon; Kreuzungsquadrat als einziger farbiger Haupt-Button!
		_btn_breed.disabled = true
		_btn_breed.text = "   Züchten"
		_breed_lock_icon.visible = true
		_btn_breed.add_theme_stylebox_override("disabled", UITheme.make_box(Color(0.86, 0.88, 0.90, 0.9), Color(0.74, 0.78, 0.82), 11, 1, 14, 8))
		_btn_breed.add_theme_color_override("font_disabled_color", Color(0.48, 0.54, 0.60, 1.0))
		UITheme.style_primary_button(_btn_punnett, UITheme.ACCENT_BLUE)
	else:
		_btn_breed.disabled = (not is_breed_ready) or stage.is_hatching()
		_btn_breed.text = "Züchten!"
		_breed_lock_icon.visible = false
		UITheme.style_primary_button(_btn_breed, UITheme.ACCENT_GREEN)
		# Kreuzungsquadrat wird ruhiger Sekundär-Button, sobald Schritt 1 erledigt ist
		_btn_punnett.remove_theme_stylebox_override("normal")
		_btn_punnett.remove_theme_stylebox_override("hover")
		_btn_punnett.remove_theme_stylebox_override("pressed")
		_btn_punnett.remove_theme_color_override("font_color")
		_btn_punnett.remove_theme_color_override("font_hover_color")


func _update_slot_ui(slot_num: int, c: Dictionary, sw_host: Control, lbl: Label) -> void:
	for ch in sw_host.get_children():
		ch.queue_free()
	if c.is_empty():
		lbl.text = "Elternteil %d\n(Tier auswählen)" % slot_num
		return
	sw_host.add_child(UITheme.make_coat_swatch(str(c["phenotype"]["coat"]), Vector2(20, 20)))
	lbl.text = "E%d: %s\n%s" % [slot_num, str(c["name"]), GeneticsEngine.format_creature_genotype(c, _get_active_traits())]


func _build_graph_data() -> Dictionary:
	var pa := _get_creature_by_id(parent_a_id)
	var pb := _get_creature_by_id(parent_b_id)
	var has_parents := (not pa.is_empty()) and (not pb.is_empty())
	var hide_exp := false
	if has_parents:
		hide_exp = GeneticsEngine.is_trait_hidden(pa, stats_trait) or GeneticsEngine.is_trait_hidden(pb, stats_trait)

	var exp_dist: Dictionary = {}
	if has_parents and not hide_exp:
		exp_dist = GeneticsEngine.compute_single_trait_distribution(pa, pb, campaign.active_chapter_id, stats_trait)

	# Zähle Nachkommen (Generation >= 1) — bevorzugt des aktuellen Elternpaares, sonst alle Nachkommen der Aufgabe
	var matching_offspring: Array = []
	for c in creatures:
		if int(c.get("gen_num", 0)) < 1:
			continue
		if has_parents:
			var cpa := int(c.get("parent_a_id", -1))
			var cpb := int(c.get("parent_b_id", -1))
			if (cpa == parent_a_id and cpb == parent_b_id) or (cpa == parent_b_id and cpb == parent_a_id):
				matching_offspring.append(c)
	if matching_offspring.is_empty():
		for c in creatures:
			if int(c.get("gen_num", 0)) >= 1:
				matching_offspring.append(c)

	var n := matching_offspring.size()
	var counts: Dictionary = {}
	for c in matching_offspring:
		var v := str(c["phenotype"][stats_trait])
		counts[v] = int(counts.get(v, 0)) + 1

	var cats: Array = []
	if stats_trait == "coat":
		var order := ["blue", "yellow"]
		if campaign.active_chapter_id == GeneticsEngine.CHAPTER_INTERMEDIATE:
			order = ["blue", "green", "yellow"]
		elif campaign.active_chapter_id == GeneticsEngine.CHAPTER_CODOMINANT:
			order = ["blue", "spotted", "yellow"]
		for ck in order:
			var cnt := int(counts.get(ck, 0))
			cats.append({
				"key": ck,
				"label": GeneticsEngine.coat_short_label(ck),
				"symbol": GeneticsEngine.coat_symbol(ck),
				"color": GeneticsEngine.coat_color(ck),
				"is_spotted": ck == "spotted",
				"expected": float(exp_dist.get(ck, 0.0)),
				"actual": float(cnt) / float(maxi(1, n)) if n > 0 else 0.0,
				"count": cnt,
			})
	elif stats_trait == "ears":
		for ek in ["pointy", "round"]:
			var cnt := int(counts.get(ek, 0))
			cats.append({
				"key": ek,
				"label": "Spitz" if ek == "pointy" else "Rund",
				"symbol": GeneticsEngine.ears_symbol(ek),
				"color": UITheme.ACCENT_BLUE if ek == "pointy" else UITheme.ACCENT_ORANGE,
				"is_spotted": false,
				"expected": float(exp_dist.get(ek, 0.0)),
				"actual": float(cnt) / float(maxi(1, n)) if n > 0 else 0.0,
				"count": cnt,
			})
	else:
		for tk in ["bushy", "smooth"]:
			var cnt := int(counts.get(tk, 0))
			cats.append({
				"key": tk,
				"label": "Buschig" if tk == "bushy" else "Glatt",
				"symbol": GeneticsEngine.tail_symbol(tk),
				"color": UITheme.ACCENT_GREEN if tk == "bushy" else UITheme.ACCENT_GOLD,
				"is_spotted": false,
				"expected": float(exp_dist.get(tk, 0.0)),
				"actual": float(cnt) / float(maxi(1, n)) if n > 0 else 0.0,
				"count": cnt,
			})

	return {"cats": cats, "n": n, "has_exp": has_parents and not hide_exp}


func _refresh_graph() -> void:
	var active_traits := _get_active_traits()
	if not active_traits.has(stats_trait):
		stats_trait = str(active_traits[0])

	for tk in _stats_trait_btns.keys():
		var b: Button = _stats_trait_btns[tk]
		b.visible = active_traits.has(str(tk))
		if str(tk) == stats_trait:
			UITheme.style_primary_button(b, UITheme.ACCENT_BLUE)
		else:
			b.remove_theme_stylebox_override("normal")
			b.remove_theme_stylebox_override("hover")
			b.remove_theme_color_override("font_color")
			b.remove_theme_color_override("font_hover_color")

	var gdata := _build_graph_data()
	var t_title := "Fellfarbe: Theorie vs. Realität" if stats_trait == "coat" else ("Ohren: Theorie vs. Realität" if stats_trait == "ears" else "Schwanz: Theorie vs. Realität")
	_graph_renderer.set_data(gdata["cats"], int(gdata["n"]), t_title, bool(gdata["has_exp"]))

	# Live-Zähler-Karte (Theorie vs. gezüchtete Nachkommen) im Statistik-Tab aktualisieren
	if _live_punnett_panel != null and _live_punnett_box != null:
		for ch in _live_punnett_box.get_children():
			ch.queue_free()
		var show_live: bool = bool(gdata["has_exp"]) and (campaign.current_order_used_punnett or campaign.game_mode == "free_lab")
		_live_punnett_panel.visible = show_live
		if show_live:
			var lh := Label.new()
			lh.text = "Live-Quadrat-Zähler (n = %d)" % int(gdata["n"])
			lh.add_theme_font_size_override("font_size", 12)
			lh.add_theme_color_override("font_color", UITheme.ACCENT_GREEN)
			_live_punnett_box.add_child(lh)
			for cat in gdata["cats"]:
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 6)
				if stats_trait == "coat":
					row.add_child(UITheme.make_coat_swatch(str(cat["key"]), Vector2(14, 14)))
				var rl := Label.new()
				var exp_pct := int(round(float(cat["expected"]) * 100.0))
				var cnt_n := int(cat["count"])
				rl.text = "%s: Theorie %d%%  |  Gezüchtet: x%d" % [str(cat["label"]), exp_pct, cnt_n]
				rl.add_theme_font_size_override("font_size", 11)
				row.add_child(rl)
				_live_punnett_box.add_child(row)


func _refresh_archive_list() -> void:
	for ch in _archive_list.get_children():
		ch.queue_free()

	var active_cnt := 0
	var arch_cnt := 0
	for c in creatures:
		if bool(c.get("archived", false)): arch_cnt += 1
		else: active_cnt += 1
	_archive_count_lbl.text = "Gehege (%d/%d) & Archiv (%d)" % [active_cnt, DioramaStage.MAX_VISIBLE_CREATURES, arch_cnt]
	if _right_tab_btns.has("gehege"):
		(_right_tab_btns["gehege"] as Button).text = "Gehege (%d)" % creatures.size()

	# Neueste zuerst anzeigen (auf max. 28 Einträge begrenzen für flüssiges UI bei vielen +20-Zuchten)
	var shown := 0
	for idx in range(creatures.size() - 1, -1, -1):
		if shown >= 28:
			var more := Label.new()
			more.text = "… + %d weitere im Archiv" % (creatures.size() - shown)
			more.add_theme_font_size_override("font_size", 11)
			more.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
			_archive_list.add_child(more)
			break
		shown += 1
		var c: Dictionary = creatures[idx]
		var cid := int(c["id"])
		var is_arch := bool(c.get("archived", false))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 5)

		row.add_child(UITheme.make_coat_swatch(str(c["phenotype"]["coat"]), Vector2(16, 16)))

		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 30)
		btn.add_theme_font_size_override("font_size", 11)
		var tag := " [Archiv]" if is_arch else (" [E1]" if cid == parent_a_id else (" [E2]" if cid == parent_b_id else ""))
		btn.text = "%s (%s) · %s%s" % [str(c["name"]), str(c["generation"]), GeneticsEngine.format_creature_genotype(c, _get_active_traits()), tag]
		if cid == selected_creature_id:
			UITheme.style_primary_button(btn, UITheme.ACCENT_BLUE)
		btn.pressed.connect(func() -> void:
			AudioMgr.play_sfx("select_pop")
			_select_creature_and_ensure_visible(cid)
		)
		row.add_child(btn)
		_archive_list.add_child(row)


func _run_smoke_test() -> void:
	await get_tree().process_frame
	# 1. Startzustand + Blinzel-/Winke-Nodes prüfen
	assert(creatures.size() == 2, "Auftrag 1 braucht 2 Starttiere")
	var sample_rig: CreatureRig = stage._rigs[int(creatures[0]["id"])]
	assert(sample_rig.left_eye != null and sample_rig.right_eye != null, "LeftEye & RightEye müssen existieren")
	assert(sample_rig.left_arm != null and sample_rig.right_arm != null, "LeftArm & RightArm müssen existieren")
	sample_rig._on_blink_timeout()
	var min_eye_y := 1.0
	var t_start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_start < 180:
		await get_tree().process_frame
		min_eye_y = minf(min_eye_y, sample_rig.left_eye.scale.y)
	print("BLINK_MIN_SCALE_Y=%.3f (left=%s, right=%s)" % [min_eye_y, str(sample_rig.left_eye.name), str(sample_rig.right_eye.name)])
	assert(min_eye_y < 0.60, "Augen müssen beim Blinzeln sichtbar schließen (min=%.2f)" % min_eye_y)
	await get_tree().create_timer(0.30).timeout
	assert(sample_rig.left_eye.scale.y > 0.90, "Augen müssen sich nach dem Blinzeln wieder öffnen (ist %.2f)" % sample_rig.left_eye.scale.y)
	sample_rig._on_wave_timeout()
	# 2. Null-Eltern-Edge-Case
	parent_a_id = -1
	parent_b_id = -1
	_refresh_all_ui()
	_on_breed_pressed()
	assert(creatures.size() == 2, "Ohne Eltern darf nichts schlüpfen")
	# 3. Alle 12 Aufträge, 3 Kapitel (Forscher-Modus)
	assert(campaign.language_mode == "forscher", "Nur Forscher-Modus darf aktiv sein")
	campaign.teacher_unlock_all = true
	for order_item in campaign.orders:
		_load_active_order(str(order_item["id"]))
		assert(creatures.size() >= 2, "Jeder Auftrag braucht mind. 2 Starttiere")
	# Passwort-Schutz für Lehrkraft-Freischaltung prüfen
	campaign.teacher_unlock_all = false
	_teacher_pw_edit.text = "FALSCH"
	_submit_teacher_password()
	assert(not campaign.teacher_unlock_all, "Falsches Passwort darf nicht freischalten")
	_teacher_pw_edit.text = "EAGLE"
	_submit_teacher_password()
	assert(campaign.teacher_unlock_all, "Passwort EAGLE muss alle Kapitel freischalten")
	_load_active_order("ord_02")
	_refresh_all_ui()
	assert(not _btn_breed.disabled, "Mit Lehrkraft-Freischaltung muss Züchten überall sofort aktiv sein")
	# 4. Pflicht-Quadrat, Button-Hierarchie & +20-Regel prüfen (Schülermodus)
	campaign.teacher_unlock_all = false
	_load_active_order("ord_02")
	_refresh_all_ui()
	assert(not (_litter_btns[20] as Button).visible, "+20 Schnell muss in Auftrag 2 ausgeblendet sein")
	assert(_btn_breed.disabled, "Züchten muss vor gelöstem Pflicht-Quadrat deaktiviert sein")
	# Statistik-Tab darf bei Klick auf Kreatur nicht auf Tier zurückspringen
	_switch_right_tab("stats")
	_on_creature_selected(parent_b_id)
	assert(_active_right_tab == "stats", "Klick auf Kreatur darf aktiven Statistik-Tab nicht verlassen")
	_switch_right_tab("tier")
	_on_open_punnett()
	_punnett_modal._auto_fill_all()
	_punnett_modal.visible = false
	assert(not _btn_breed.disabled, "Nach gelöstem Quadrat muss Züchten aktiv sein")
	# Performance-Schutz bei +20 Schnellzucht in Auftrag 4 (ab Auftrag 4 sichtbar!)
	_load_active_order("ord_04")
	_refresh_all_ui()
	assert((_litter_btns[20] as Button).visible, "+20 Schnell muss ab Auftrag 4 sichtbar sein")
	campaign.predictions_enabled = false
	parent_a_id = int(creatures[0]["id"])
	parent_b_id = int(creatures[1]["id"])
	litter_size = 20
	_on_breed_pressed()
	_on_breed_pressed()
	assert(creatures.size() == 43, "Nach 2x +20 bei 3 Starttieren müssen 43 Tiere existieren")
	assert(_quick20_panel.visible, "+20 Statistik-Ergebnisbanner muss sichtbar sein")
	var vis_cnt := 0
	for c in creatures:
		if not bool(c.get("archived", false)):
			vis_cnt += 1
	assert(vis_cnt == 3, "+20 Statistik darf keine zusätzlichen 3D-Modelle auf die Wiese stellen (ist %d)" % vis_cnt)
	# 5. Alle Modals & Freies Labor prüfen
	_on_open_punnett()
	_punnett_modal._auto_fill_all()
	_punnett_modal._check_solution()
	_punnett_modal.visible = false
	selected_creature_id = int(creatures[-1]["id"])
	_open_pedigree_for_selected()
	_pedigree_modal.visible = false
	_set_game_mode("free_lab")
	var before_fl := creatures.size()
	_on_freelab_add_custom()
	assert(creatures.size() == before_fl + 1, "Freies Labor muss eigenes Starttier anlegen")
	# 6. Geheimnis-Diagnose Edge-Case (Auftrag 5: ohne Testkreuzung abgelehnt, mit Testkreuzung lösbar)
	_load_active_order("ord_05")
	_on_diagnose_trait(int(creatures[0]["id"]), "coat", false)
	assert(GeneticsEngine.is_trait_hidden(creatures[0], "coat"), "Diagnose ohne Testkreuzung darf nicht enthüllen")
	parent_a_id = int(creatures[0]["id"])
	parent_b_id = int(creatures[1]["id"])
	litter_size = 20
	_on_breed_pressed()
	_on_diagnose_trait(int(creatures[0]["id"]), "coat", false)
	assert(not GeneticsEngine.is_trait_hidden(creatures[0], "coat"), "Korrekte Diagnose nach Testkreuzung muss enthüllen")
	# 7. Rig-Signatur-Check über Aufträge 1 -> 2 -> 3 -> 4 (keine alten Farben/Ohren!)
	_load_active_order("ord_01")
	assert(_get_active_traits() == ["coat"], "Auftrag 1 darf nur Fellfarbe anzeigen")
	_load_active_order("ord_02")
	var sig2_e2: String = stage._rigs[parent_b_id].visual_signature
	assert(sig2_e2.begins_with("blue|"), "Auftrag 2 E2 muss blau sein (ist %s)" % sig2_e2)
	_load_active_order("ord_03")
	assert(_get_active_traits() == ["coat", "ears"], "Auftrag 3 muss Fell + Ohren anzeigen")
	var sig3_e2: String = stage._rigs[parent_b_id].visual_signature
	assert(sig3_e2.begins_with("yellow|round|"), "Auftrag 3 E2 muss gelb + runde Ohren sein (ist %s)" % sig3_e2)
	_load_active_order("ord_04")
	assert(_get_active_traits() == ["coat", "ears", "tail"], "Auftrag 4 muss alle 3 Merkmale anzeigen")
	var sig4_c1: String = stage._rigs[int(creatures[0]["id"])].visual_signature
	assert(sig4_c1.begins_with("yellow|round|"), "Auftrag 4 Honig muss gelb + runde Ohren sein (ist %s)" % sig4_c1)
	# 8. Kapitel- & Auftrags-Freischaltung: nur 1. Auftrag offen, dann schrittweise!
	campaign.reset_all_progress()
	assert(campaign.is_order_unlocked("ord_01"), "Auftrag 1 muss offen sein")
	assert(not campaign.is_order_unlocked("ord_02"), "Auftrag 2 muss anfangs gesperrt sein")
	assert(not campaign.is_order_unlocked("ord_06"), "Auftrag 6 muss anfangs gesperrt sein")
	assert(not campaign.is_chapter_unlocked(GeneticsEngine.CHAPTER_INTERMEDIATE), "Kapitel 2 muss anfangs gesperrt sein")
	# 9. Freies Labor: alle 3 Kapitel wählbar, dynamisches Fell-Dropdown & sicherer Rückwechsel in Aufträge
	_set_game_mode("free_lab")
	assert(not (_chapter_buttons[GeneticsEngine.CHAPTER_CODOMINANT] as Button).disabled, "Im Freien Labor müssen alle 3 Kapitel frei wählbar sein")
	assert(_fl_mystery_chk.tooltip_text.contains("Test- und Rückkreuzungen"), "Tooltip für Geheimnis-Tier muss gesetzt sein")
	_on_chapter_clicked(GeneticsEngine.CHAPTER_INTERMEDIATE)
	assert(_fl_coat_opt.get_item_text(0).contains("F¹F¹") and not _fl_coat_opt.get_item_text(0).contains("FBFB"), "Dropdown muss im Intermediär-Kapitel nur F¹F¹ zeigen")
	_on_chapter_clicked(GeneticsEngine.CHAPTER_CODOMINANT)
	assert(_fl_coat_opt.get_item_text(0).contains("FBFB") and not _fl_coat_opt.get_item_text(0).contains("F¹F¹"), "Dropdown muss im Kodominant-Kapitel nur FBFB zeigen")
	_set_game_mode("campaign")
	assert(campaign.active_chapter_id == GeneticsEngine.CHAPTER_DOM_REC, "Rückwechsel in Aufträge muss auf freigeschaltetes Kapitel zurückfallen")
	campaign.record_order_completion("ord_01", 2)
	assert(campaign.is_order_unlocked("ord_02"), "Nach Auftrag 1 muss Auftrag 2 frei sein")
	assert(not campaign.is_order_unlocked("ord_03"), "Auftrag 3 muss noch gesperrt sein")
	for k in range(2, 6):
		campaign.record_order_completion("ord_0%d" % k, 1)
	assert(not campaign.is_chapter_unlocked(GeneticsEngine.CHAPTER_INTERMEDIATE), "Nach 5/6 Aufträgen muss Kapitel 2 noch gesperrt sein")
	var unlocked_now := campaign.record_order_completion("ord_06", 2)
	assert(unlocked_now and campaign.is_chapter_unlocked(GeneticsEngine.CHAPTER_INTERMEDIATE), "Nach 6/6 Aufträgen muss Kapitel 2 freigeschaltet werden")
	assert(campaign.is_order_unlocked("ord_07"), "Erster Auftrag in Kapitel 2 muss frei sein")
	assert(not campaign.is_order_unlocked("ord_08"), "Zweiter Auftrag in Kapitel 2 muss noch gesperrt sein")
	# Save sauber zurücksetzen
	campaign.reset_all_progress()
	print("SMOKE_TEST_OK: 12 Aufträge, 3 Kapitel, Archiv-Limit (%d/15), Punnett, Stammbaum, Reflexion, Freies Labor & Testkreuzung bestanden!" % vis_cnt)
	get_tree().quit(0)
