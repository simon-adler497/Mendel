class_name TutorialOverlay
extends Control
## Geführte 5-Schritte-Spotlight-Tour beim ersten Start & nach Reset:
## - Dunkelt alles außer dem hervorgehobenen Bereich ab (rgba(0, 0, 0, 0.65))
## - Zeigt Schrittanzeige ("Schritt X von 5"), Zurück, Überspringen & Weiter / Los geht's!

signal tutorial_finished(skipped: bool)

var _steps: Array = []
var _current_idx: int = 0

var _backdrop: SpotlightBackdrop
var _card: PanelContainer
var _step_badge: Label
var _title_lbl: Label
var _body_lbl: Label
var _btn_back: Button
var _btn_skip: Button
var _btn_next: Button


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func _build_ui() -> void:
	_backdrop = SpotlightBackdrop.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(390, 210)
	_card.add_theme_stylebox_override("panel", UITheme.make_box(UITheme.BG_CARD, UITheme.ACCENT_GOLD, 16, 3, 18, 16))
	add_child(_card)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	_card.add_child(v)

	var top_row := HBoxContainer.new()
	v.add_child(top_row)

	_step_badge = Label.new()
	_step_badge.text = "Schritt 1 von 5"
	_step_badge.add_theme_font_size_override("font_size", 12)
	_step_badge.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	_step_badge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(_step_badge)

	_btn_skip = Button.new()
	_btn_skip.text = "Überspringen"
	_btn_skip.custom_minimum_size = Vector2(105, 30)
	_btn_skip.add_theme_font_size_override("font_size", 12)
	_btn_skip.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		visible = false
		tutorial_finished.emit(true)
	)
	top_row.add_child(_btn_skip)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 18)
	_title_lbl.add_theme_color_override("font_color", UITheme.TEXT_DARK)
	_title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.add_theme_font_size_override("font_size", 14)
	_body_lbl.add_theme_color_override("font_color", UITheme.TEXT_MUTED)
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_body_lbl)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 8)
	v.add_child(foot)

	_btn_back = Button.new()
	_btn_back.text = "Zurück"
	_btn_back.custom_minimum_size = Vector2(92, 36)
	_btn_back.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		if _current_idx > 0:
			_current_idx -= 1
			_show_current_step()
	)
	foot.add_child(_btn_back)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(sp)

	_btn_next = Button.new()
	_btn_next.text = "Weiter"
	_btn_next.custom_minimum_size = Vector2(124, 36)
	UITheme.style_primary_button(_btn_next, UITheme.ACCENT_GREEN)
	_btn_next.pressed.connect(func() -> void:
		AudioMgr.play_sfx("select_pop")
		if _current_idx < _steps.size() - 1:
			_current_idx += 1
			_show_current_step()
		else:
			visible = false
			tutorial_finished.emit(false)
	)
	foot.add_child(_btn_next)


func start_tour(steps: Array) -> void:
	## steps: Array von {title, body, target: Control (oder null), placement: "center"|"right"|"left"|"top"|"bottom"}
	_steps = steps
	if _steps.is_empty():
		return
	_current_idx = 0
	visible = true
	await get_tree().process_frame
	_show_current_step()


func _show_current_step() -> void:
	if _current_idx < 0 or _current_idx >= _steps.size():
		return
	var s: Dictionary = _steps[_current_idx]
	_step_badge.text = "Schritt %d von %d" % [_current_idx + 1, _steps.size()]
	_title_lbl.text = str(s.get("title", ""))
	_body_lbl.text = str(s.get("body", ""))
	_btn_back.visible = (_current_idx > 0)
	_btn_next.text = "Los geht's!" if _current_idx == _steps.size() - 1 else "Weiter"

	var target: Control = s.get("target", null)
	var cutout := Rect2()
	var has_cutout := false
	if target != null and target.is_visible_in_tree():
		cutout = target.get_global_rect().grow(6.0)
		has_cutout = cutout.size.x > 12.0 and cutout.size.y > 12.0

	_backdrop.set_cutout(cutout, has_cutout)

	# Karte klug neben dem Highlight positionieren (ohne aus dem Bildschirm zu ragen)
	var vp_sz := get_viewport_rect().size
	var cw := _card.custom_minimum_size.x
	var ch := maxf(215.0, _card.size.y)
	var placement := str(s.get("placement", "center"))
	var pos := Vector2((vp_sz.x - cw) * 0.5, (vp_sz.y - ch) * 0.5)

	if has_cutout:
		match placement:
			"right":
				pos = Vector2(cutout.end.x + 18.0, clampf(cutout.position.y + 40.0, 64.0, vp_sz.y - ch - 20.0))
			"left":
				pos = Vector2(cutout.position.x - cw - 18.0, clampf(cutout.position.y + 40.0, 64.0, vp_sz.y - ch - 20.0))
			"top":
				pos = Vector2(clampf(cutout.position.x + (cutout.size.x - cw) * 0.5, 18.0, vp_sz.x - cw - 18.0), cutout.position.y - ch - 18.0)
			"bottom":
				pos = Vector2(clampf(cutout.position.x + (cutout.size.x - cw) * 0.5, 18.0, vp_sz.x - cw - 18.0), cutout.end.y + 18.0)
			_:
				pos = Vector2((vp_sz.x - cw) * 0.5, maxf(70.0, vp_sz.y - ch - 108.0))

	pos.x = clampf(pos.x, 16.0, maxf(16.0, vp_sz.x - cw - 16.0))
	pos.y = clampf(pos.y, 16.0, maxf(16.0, vp_sz.y - ch - 16.0))
	_card.position = pos


class SpotlightBackdrop extends Control:
	var _cutout: Rect2 = Rect2()
	var _has_cutout: bool = false
	const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.65)

	func set_cutout(r: Rect2, active: bool) -> void:
		_cutout = r
		_has_cutout = active
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		if not _has_cutout:
			draw_rect(Rect2(0, 0, w, h), DIM_COLOR, true)
			return

		var cx1 := clampf(_cutout.position.x, 0.0, w)
		var cy1 := clampf(_cutout.position.y, 0.0, h)
		var cx2 := clampf(_cutout.end.x, 0.0, w)
		var cy2 := clampf(_cutout.end.y, 0.0, h)

		# 4 abgedunkelte Außenrechtecke um das helle Spotlight-Fenster
		if cy1 > 0.0:
			draw_rect(Rect2(0.0, 0.0, w, cy1), DIM_COLOR, true)
		if cy2 < h:
			draw_rect(Rect2(0.0, cy2, w, h - cy2), DIM_COLOR, true)
		if cx1 > 0.0:
			draw_rect(Rect2(0.0, cy1, cx1, cy2 - cy1), DIM_COLOR, true)
		if cx2 < w:
			draw_rect(Rect2(cx2, cy1, w - cx2, cy2 - cy1), DIM_COLOR, true)

		# Klarer goldener Fokus-Rahmen um das hervorgehobene Element
		var hl := Rect2(cx1, cy1, cx2 - cx1, cy2 - cy1)
		draw_rect(hl, Color(1.0, 0.85, 0.30, 0.95), false, 3.0)
