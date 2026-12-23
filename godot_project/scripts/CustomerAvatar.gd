class_name CustomerAvatar
extends Control
## Zeichnet 5 sympathische fiktive Bestellkunden als leichte 2D-Vektor-Avatare (_draw).

var customer_data: Dictionary = {}


func _init() -> void:
	custom_minimum_size = Vector2(56, 56)


func set_customer(data: Dictionary) -> void:
	customer_data = data
	queue_redraw()


func _draw() -> void:
	var w := size.x
	var h := size.y
	var cx := w * 0.5
	var cy := h * 0.5
	var r := minf(w, h) * 0.48

	var bg_col := Color.from_string(str(customer_data.get("bg_color", "#DCEEFB")), Color(0.86, 0.93, 0.98))
	var acc_col := Color.from_string(str(customer_data.get("accent_color", "#2D7DD2")), Color(0.18, 0.49, 0.82))
	var skin_col := Color.from_string(str(customer_data.get("skin_color", "#F3C9A8")), Color(0.95, 0.79, 0.66))
	var hair_col := Color.from_string(str(customer_data.get("hair_color", "#4A3B32")), Color(0.29, 0.23, 0.20))
	var accessory := str(customer_data.get("accessory", "glasses"))

	# Kreis-Hintergrund & Rahmen
	draw_circle(Vector2(cx, cy), r, bg_col)
	draw_arc(Vector2(cx, cy), r, 0.0, TAU, 36, acc_col, 2.5, true)

	# Schultern / Oberteil
	draw_circle(Vector2(cx, cy + r * 0.74), r * 0.58, acc_col)
	if accessory == "labcoat":
		# Weißer Laborkittel mit farbigem Kragen
		draw_circle(Vector2(cx, cy + r * 0.76), r * 0.56, Color(0.98, 0.99, 1.0))
		draw_line(Vector2(cx, cy + r * 0.34), Vector2(cx, cy + r * 0.95), acc_col, 2.0)

	# Haare (hinter dem Kopf)
	draw_circle(Vector2(cx, cy - r * 0.14), r * 0.44, hair_col)

	# Gesicht
	draw_circle(Vector2(cx, cy - r * 0.04), r * 0.36, skin_col)

	# Pony / Haarkrone
	draw_arc(Vector2(cx, cy - r * 0.10), r * 0.35, PI * 1.12, PI * 1.88, 16, hair_col, r * 0.16, true)

	# Freundliche Augen & Lächeln
	var eye_y := cy - r * 0.07
	var eye_dx := r * 0.13
	draw_circle(Vector2(cx - eye_dx, eye_y), r * 0.045, Color(0.14, 0.14, 0.18))
	draw_circle(Vector2(cx + eye_dx, eye_y), r * 0.045, Color(0.14, 0.14, 0.18))
	draw_arc(Vector2(cx, cy + r * 0.05), r * 0.11, 0.25, PI - 0.25, 12, Color(0.42, 0.22, 0.20), 1.8, true)

	# Charakter-spezifisches Accessoire
	match accessory:
		"glasses":
			draw_arc(Vector2(cx - eye_dx, eye_y), r * 0.10, 0.0, TAU, 16, Color(0.18, 0.24, 0.34), 1.8, true)
			draw_arc(Vector2(cx + eye_dx, eye_y), r * 0.10, 0.0, TAU, 16, Color(0.18, 0.24, 0.34), 1.8, true)
			draw_line(Vector2(cx - eye_dx + r * 0.10, eye_y), Vector2(cx + eye_dx - r * 0.10, eye_y), Color(0.18, 0.24, 0.34), 1.6)
		"camera":
			var cam_rect := Rect2(cx - r * 0.26, cy + r * 0.30, r * 0.52, r * 0.30)
			draw_rect(cam_rect, Color(0.20, 0.23, 0.28), true)
			draw_circle(Vector2(cx, cy + r * 0.45), r * 0.10, Color(0.55, 0.80, 0.96))
		"hat":
			# Bäcker-/Café-Mütze
			draw_circle(Vector2(cx, cy - r * 0.52), r * 0.22, Color(1.0, 0.99, 0.97))
			draw_circle(Vector2(cx - r * 0.16, cy - r * 0.46), r * 0.15, Color(1.0, 0.99, 0.97))
			draw_circle(Vector2(cx + r * 0.16, cy - r * 0.46), r * 0.15, Color(1.0, 0.99, 0.97))
			draw_rect(Rect2(cx - r * 0.28, cy - r * 0.42, r * 0.56, r * 0.12), Color(0.95, 0.94, 0.92), true)
		"flower":
			# Sonnenblumen-Blüte am Haar
			var fx := cx + r * 0.28
			var fy := cy - r * 0.28
			for i in range(6):
				var a := float(i) * TAU / 6.0
				draw_circle(Vector2(fx + cos(a) * r * 0.11, fy + sin(a) * r * 0.11), r * 0.06, Color(0.98, 0.78, 0.18))
			draw_circle(Vector2(fx, fy), r * 0.06, Color(0.52, 0.32, 0.14))
		"labcoat":
			# Kleines Reagenzglas-Symbol am Kragen
			draw_line(Vector2(cx + r * 0.24, cy + r * 0.36), Vector2(cx + r * 0.34, cy + r * 0.56), Color(0.20, 0.62, 0.42), 3.0)
