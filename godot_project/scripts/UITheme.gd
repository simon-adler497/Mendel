class_name UITheme
extends RefCounted
## Einheitliches, helles, freundliches Garten-Labor-UI-Design (Desktop + iPad).
## Hoher Kontrast, großzügige Touch-Flächen (>= 40 px), keine G/M-Begriffe.

const BG_CARD := Color(0.985, 0.982, 0.965, 0.95)
const BG_PANEL_DARK := Color(0.94, 0.955, 0.975, 0.96)
const BG_HEADER := Color(0.145, 0.255, 0.365, 0.96)
const BORDER_SOFT := Color(0.78, 0.84, 0.89, 1.0)
const TEXT_DARK := Color(0.14, 0.19, 0.25, 1.0)
const TEXT_MUTED := Color(0.36, 0.43, 0.50, 1.0)
const ACCENT_BLUE := Color(0.176, 0.490, 0.824, 1.0)
const ACCENT_GOLD := Color(0.89, 0.65, 0.10, 1.0)
const ACCENT_GREEN := Color(0.19, 0.61, 0.38, 1.0)
const ACCENT_ORANGE := Color(0.88, 0.47, 0.16, 1.0)
const ACCENT_RED := Color(0.80, 0.26, 0.26, 1.0)


static func build_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 15

	# Standard-Button
	var btn_norm := make_box(Color(1.0, 1.0, 1.0, 1.0), BORDER_SOFT, 10, 1, 10, 6)
	var btn_hover := make_box(Color(0.92, 0.96, 1.0, 1.0), ACCENT_BLUE, 10, 2, 10, 6)
	var btn_press := make_box(Color(0.84, 0.92, 0.99, 1.0), ACCENT_BLUE, 10, 2, 10, 6)
	var btn_dis := make_box(Color(0.92, 0.93, 0.94, 0.85), Color(0.82, 0.84, 0.86, 1.0), 10, 1, 10, 6)

	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hover)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("focus", "Button", btn_hover)
	th.set_stylebox("disabled", "Button", btn_dis)
	th.set_color("font_color", "Button", TEXT_DARK)
	th.set_color("font_hover_color", "Button", ACCENT_BLUE)
	th.set_color("font_pressed_color", "Button", ACCENT_BLUE)
	th.set_color("font_disabled_color", "Button", Color(0.55, 0.60, 0.65, 1.0))

	# PanelContainer Standard-Karte
	th.set_stylebox("panel", "PanelContainer", make_box(BG_CARD, BORDER_SOFT, 14, 1, 12, 10))
	th.set_color("font_color", "Label", TEXT_DARK)
	th.set_color("default_color", "RichTextLabel", TEXT_DARK)

	# TextEdit / LineEdit
	var edit_bg := make_box(Color(1.0, 1.0, 1.0, 1.0), BORDER_SOFT, 8, 1, 8, 6)
	th.set_stylebox("normal", "TextEdit", edit_bg)
	th.set_stylebox("focus", "TextEdit", make_box(Color(1.0, 1.0, 1.0, 1.0), ACCENT_BLUE, 8, 2, 8, 6))
	th.set_color("font_color", "TextEdit", TEXT_DARK)
	th.set_color("font_placeholder_color", "TextEdit", TEXT_MUTED)

	return th


static func make_box(
	bg: Color,
	border: Color,
	radius: int = 10,
	border_w: int = 1,
	pad_x: int = 10,
	pad_y: int = 8
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb


static func style_primary_button(btn: Button, bg: Color = ACCENT_GREEN) -> void:
	btn.add_theme_stylebox_override("normal", make_box(bg, bg.darkened(0.18), 11, 2, 14, 8))
	btn.add_theme_stylebox_override("hover", make_box(bg.lightened(0.08), bg.darkened(0.10), 11, 2, 14, 8))
	btn.add_theme_stylebox_override("pressed", make_box(bg.darkened(0.10), bg.darkened(0.24), 11, 2, 14, 8))
	btn.add_theme_stylebox_override("disabled", make_box(Color(0.75, 0.78, 0.80, 0.8), Color(0.68, 0.70, 0.72, 1.0), 11, 1, 14, 8))
	btn.add_theme_color_override("font_color", Color(1, 1, 1, 1))
	btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	btn.add_theme_color_override("font_pressed_color", Color(1, 1, 1, 1))
	btn.add_theme_color_override("font_disabled_color", Color(0.95, 0.96, 0.97, 0.9))


static func style_header_pill(btn: Button, active: bool, accent: Color = ACCENT_BLUE) -> void:
	if active:
		btn.add_theme_stylebox_override("normal", make_box(accent, accent.lightened(0.25), 9, 2, 10, 5))
		btn.add_theme_stylebox_override("hover", make_box(accent.lightened(0.08), Color(1, 1, 1, 0.9), 9, 2, 10, 5))
		btn.add_theme_color_override("font_color", Color(1, 1, 1, 1))
		btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	else:
		btn.add_theme_stylebox_override("normal", make_box(Color(1, 1, 1, 0.14), Color(1, 1, 1, 0.30), 9, 1, 10, 5))
		btn.add_theme_stylebox_override("hover", make_box(Color(1, 1, 1, 0.24), Color(1, 1, 1, 0.55), 9, 1, 10, 5))
		btn.add_theme_color_override("font_color", Color(0.94, 0.97, 1.0, 1.0))
		btn.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))


static func make_coat_swatch(coat_key: String, sz: Vector2 = Vector2(18, 18)) -> Control:
	var sw := CoatSwatchControl.new()
	sw.coat_key = coat_key
	sw.custom_minimum_size = sz
	return sw


class CoatSwatchControl extends Control:
	var coat_key: String = "blue"

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if coat_key == "spotted":
			draw_rect(r, GeneticsEngine.COLOR_BLUE, true)
			draw_circle(Vector2(size.x * 0.32, size.y * 0.35), size.x * 0.24, GeneticsEngine.COLOR_YELLOW)
			draw_circle(Vector2(size.x * 0.72, size.y * 0.68), size.x * 0.26, GeneticsEngine.COLOR_YELLOW)
		else:
			draw_rect(r, GeneticsEngine.coat_color(coat_key), true)
		draw_rect(r, Color(0.16, 0.20, 0.26, 0.7), false, 1.5)


static func make_vector_icon(icon_kind: String, col: Color = Color(1, 1, 1, 1), sz: Vector2 = Vector2(18, 18)) -> VectorIconControl:
	var ic := VectorIconControl.new()
	ic.icon_kind = icon_kind
	ic.icon_color = col
	ic.custom_minimum_size = sz
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return ic


class VectorIconControl extends Control:
	## Zeichnet gestochen scharfe Vektor-Icons ohne Emoji-Font-Abhängigkeit (0 Tofu-Rechtecke!):
	## "lock", "speaker_on", "speaker_off", "menu", "info", "chevron_left", "chevron_right"
	var icon_kind: String = "info"
	var icon_color: Color = Color(1, 1, 1, 1)

	func set_icon(kind: String, col: Color = Color(-1, -1, -1, -1)) -> void:
		icon_kind = kind
		if col.r >= 0.0:
			icon_color = col
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var cx := w * 0.5
		var cy := h * 0.5
		var s := minf(w, h)
		var c := icon_color

		match icon_kind:
			"lock":
				# Bügel oben
				draw_arc(Vector2(cx, cy - s * 0.12), s * 0.20, PI, TAU, 14, c, 2.0, true)
				# Schlosskörper
				draw_rect(Rect2(cx - s * 0.28, cy - s * 0.10, s * 0.56, s * 0.44), c, true)
				draw_circle(Vector2(cx, cy + s * 0.10), s * 0.07, Color(0.145, 0.255, 0.365, 0.9))
			"speaker_on":
				# Lautsprecher-Kegel
				draw_rect(Rect2(cx - s * 0.36, cy - s * 0.14, s * 0.18, s * 0.28), c, true)
				var pts := PackedVector2Array([
					Vector2(cx - s * 0.20, cy - s * 0.14),
					Vector2(cx + s * 0.04, cy - s * 0.32),
					Vector2(cx + s * 0.04, cy + s * 0.32),
					Vector2(cx - s * 0.20, cy + s * 0.14),
				])
				draw_colored_polygon(pts, c)
				# Schallwellen
				draw_arc(Vector2(cx + s * 0.06, cy), s * 0.16, -0.85, 0.85, 10, c, 1.8, true)
				draw_arc(Vector2(cx + s * 0.06, cy), s * 0.30, -0.85, 0.85, 12, c, 1.8, true)
			"speaker_off":
				draw_rect(Rect2(cx - s * 0.36, cy - s * 0.14, s * 0.18, s * 0.28), c, true)
				var pts2 := PackedVector2Array([
					Vector2(cx - s * 0.20, cy - s * 0.14),
					Vector2(cx + s * 0.04, cy - s * 0.32),
					Vector2(cx + s * 0.04, cy + s * 0.32),
					Vector2(cx - s * 0.20, cy + s * 0.14),
				])
				draw_colored_polygon(pts2, c)
				# Kreuz rechts
				draw_line(Vector2(cx + s * 0.14, cy - s * 0.16), Vector2(cx + s * 0.36, cy + s * 0.16), Color(1.0, 0.55, 0.55, 1.0), 2.2)
				draw_line(Vector2(cx + s * 0.36, cy - s * 0.16), Vector2(cx + s * 0.14, cy + s * 0.16), Color(1.0, 0.55, 0.55, 1.0), 2.2)
			"menu":
				for dy: float in [-0.24, 0.0, 0.24]:
					var y: float = cy + s * dy
					draw_line(Vector2(cx - s * 0.30, y), Vector2(cx + s * 0.30, y), c, 2.3)
			"info":
				draw_arc(Vector2(cx, cy), s * 0.42, 0.0, TAU, 20, c, 1.8, true)
				draw_circle(Vector2(cx, cy - s * 0.18), s * 0.065, c)
				draw_line(Vector2(cx, cy - s * 0.04), Vector2(cx, cy + s * 0.24), c, 2.1)
			"chevron_left":
				draw_line(Vector2(cx + s * 0.14, cy - s * 0.26), Vector2(cx - s * 0.16, cy), c, 2.4)
				draw_line(Vector2(cx - s * 0.16, cy), Vector2(cx + s * 0.14, cy + s * 0.26), c, 2.4)
			"chevron_right":
				draw_line(Vector2(cx - s * 0.14, cy - s * 0.26), Vector2(cx + s * 0.16, cy), c, 2.4)
				draw_line(Vector2(cx + s * 0.16, cy), Vector2(cx - s * 0.14, cy + s * 0.26), c, 2.4)
