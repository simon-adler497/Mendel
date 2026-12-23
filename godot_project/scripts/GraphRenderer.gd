class_name GraphRenderer
extends Control
## Kompaktes Live-Balkendiagramm: Theoretische Erwartung (Kreuzungsquadrat)
## direkt neben tatsächlich gezüchteten Nachkommen inkl. Stichprobengröße (n).

var categories: Array = [] # Array of {key, label, symbol, color, expected, actual, count, is_spotted}
var sample_n: int = 0
var title_text: String = "Erwartung vs. Realität"
var has_expected: bool = false


func _init() -> void:
	custom_minimum_size = Vector2(240, 152)


func set_data(cats: Array, n_count: int, title: String = "Erwartung vs. Realität", show_exp: bool = true) -> void:
	categories = cats
	sample_n = n_count
	title_text = title
	has_expected = show_exp
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var w := size.x
	var h := size.y

	# Hintergrund-Kasten
	draw_rect(Rect2(0, 0, w, h), Color(0.97, 0.98, 0.99, 1.0), true)
	draw_rect(Rect2(0, 0, w, h), UITheme.BORDER_SOFT, false, 1.0)

	# Titel & Stichprobengröße n
	draw_string(font, Vector2(10, 18), title_text, HORIZONTAL_ALIGNMENT_LEFT, w - 70, 13, UITheme.TEXT_DARK)
	draw_string(font, Vector2(w - 64, 18), "n = %d" % sample_n, HORIZONTAL_ALIGNMENT_RIGHT, 56, 13, UITheme.ACCENT_BLUE)

	# Legende oben rechts/links
	var leg_y := 32.0
	if has_expected:
		draw_rect(Rect2(10, leg_y - 8, 10, 8), Color(0.58, 0.66, 0.75, 0.75), true)
		draw_string(font, Vector2(24, leg_y), "Erwartung", HORIZONTAL_ALIGNMENT_LEFT, 74, 11, UITheme.TEXT_MUTED)
		draw_rect(Rect2(100, leg_y - 8, 10, 8), UITheme.ACCENT_BLUE, true)
		draw_string(font, Vector2(114, leg_y), "Gezüchtet", HORIZONTAL_ALIGNMENT_LEFT, 74, 11, UITheme.TEXT_MUTED)
	else:
		draw_string(font, Vector2(10, leg_y), "Wähle 2 Eltern für den Vergleich.", HORIZONTAL_ALIGNMENT_LEFT, w - 20, 11, UITheme.TEXT_MUTED)

	if categories.is_empty():
		draw_string(font, Vector2(12, h * 0.56), "Noch keine Daten.", HORIZONTAL_ALIGNMENT_LEFT, w - 24, 12, UITheme.TEXT_MUTED)
		return

	var chart_top := 42.0
	var chart_bottom := h - 30.0
	var chart_h := maxf(28.0, chart_bottom - chart_top)

	# 0%, 50%, 100% Hilfslinien
	for frac: float in [0.0, 0.5, 1.0]:
		var ly: float = chart_bottom - frac * chart_h
		draw_line(Vector2(28, ly), Vector2(w - 10, ly), Color(0.84, 0.88, 0.92, 0.8), 1.0)
		draw_string(font, Vector2(4, ly + 4), "%d%%" % int(frac * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 26, 9, UITheme.TEXT_MUTED)

	var count := categories.size()
	var usable_w := maxf(40.0, w - 42.0)
	var group_w := usable_w / float(count)
	var bar_w := minf(22.0, group_w * 0.30)

	for i in range(count):
		var cat: Dictionary = categories[i]
		var gx := 32.0 + float(i) * group_w + group_w * 0.5
		var exp_val: float = clampf(float(cat.get("expected", 0.0)), 0.0, 1.0)
		var act_val: float = clampf(float(cat.get("actual", 0.0)), 0.0, 1.0)
		var col: Color = cat.get("color", UITheme.ACCENT_BLUE)
		var is_spotted := bool(cat.get("is_spotted", false))

		# Erwartungs-Balken (links, hell/gestrichelt umrahmt)
		if has_expected:
			var eh := maxf(2.0, exp_val * chart_h)
			var er := Rect2(gx - bar_w - 2.0, chart_bottom - eh, bar_w, eh)
			draw_rect(er, Color(0.68, 0.75, 0.82, 0.55), true)
			draw_rect(er, Color(0.38, 0.46, 0.55, 0.85), false, 1.2)
			draw_string(font, Vector2(er.position.x - 4, er.position.y - 3), "%d%%" % int(round(exp_val * 100.0)), HORIZONTAL_ALIGNMENT_CENTER, bar_w + 8, 9, UITheme.TEXT_MUTED)

		# Tatsächlicher Balken (rechts, echte Merkmalsfarbe)
		var ah := maxf(2.0 if sample_n > 0 else 0.0, act_val * chart_h)
		var ax := gx + 2.0 if has_expected else gx - bar_w * 0.5
		var ar := Rect2(ax, chart_bottom - ah, bar_w, ah)
		if sample_n > 0:
			if is_spotted:
				draw_rect(ar, GeneticsEngine.COLOR_BLUE, true)
				# Gelbe Flecken-Streifen für kodominant
				var sy := ar.position.y + 4.0
				while sy < ar.end.y - 3.0:
					draw_circle(Vector2(ar.position.x + bar_w * 0.35, sy), 3.0, GeneticsEngine.COLOR_YELLOW)
					if sy + 5.0 < ar.end.y - 2.0:
						draw_circle(Vector2(ar.position.x + bar_w * 0.72, sy + 4.0), 2.8, GeneticsEngine.COLOR_YELLOW)
					sy += 10.0
			else:
				draw_rect(ar, col, true)
			draw_rect(ar, col.darkened(0.35), false, 1.2)
			draw_string(font, Vector2(ar.position.x - 4, ar.position.y - 3), "%d%%" % int(round(act_val * 100.0)), HORIZONTAL_ALIGNMENT_CENTER, bar_w + 8, 9, UITheme.TEXT_DARK)

		# Beschriftung unten mit Symbol-Badge
		var lbl := "%s %s" % [str(cat.get("symbol", "")), str(cat.get("label", ""))]
		draw_string(font, Vector2(gx - group_w * 0.48, h - 13), lbl, HORIZONTAL_ALIGNMENT_CENTER, group_w * 0.96, 10, UITheme.TEXT_DARK)
		if sample_n > 0:
			draw_string(font, Vector2(gx - group_w * 0.48, h - 2), "(%d)" % int(cat.get("count", 0)), HORIZONTAL_ALIGNMENT_CENTER, group_w * 0.96, 9, UITheme.TEXT_MUTED)
