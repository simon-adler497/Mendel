class_name PredictionModal
extends Control
## Vorhersage-Frage vor der Paarung:
## - Standard: 5 gut tippbare Antwortchips (0%, 25%, 50%, 75%, 100%; im Entdecker-Modus inkl. Bruch)
## - Geheimnis-Tier (F? / O?): Diagnose-Hypothesenfrage statt Prozentrate-Spiel.

signal prediction_submitted(result: Dictionary)
signal cancelled()

var _title_lbl: Label
var _question_lbl: Label
var _chips_box: HBoxContainer
var _mystery_box: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.55)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(560, 0)
	var sb := UITheme.make_box(Color(1.0, 1.0, 1.0, 1.0), Color(0.84, 0.88, 0.92, 1.0), 18, 1, 22, 18)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 20
	sb.shadow_offset = Vector2(0, 8)
	card.add_theme_stylebox_override("panel", sb)
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	card.add_child(vbox)

	_title_lbl = Label.new()
	_title_lbl.text = "Kurze Vorhersage vor dem Schlüpfen!"
	_title_lbl.add_theme_font_size_override("font_size", 19)
	_title_lbl.add_theme_color_override("font_color", UITheme.ACCENT_BLUE)
	vbox.add_child(_title_lbl)

	_question_lbl = Label.new()
	_question_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_question_lbl.add_theme_font_size_override("font_size", 16)
	vbox.add_child(_question_lbl)

	_chips_box = HBoxContainer.new()
	_chips_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_chips_box.add_theme_constant_override("separation", 10)
	vbox.add_child(_chips_box)

	_mystery_box = VBoxContainer.new()
	_mystery_box.add_theme_constant_override("separation", 8)
	vbox.add_child(_mystery_box)

	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(foot)

	var cancel_btn := Button.new()
	cancel_btn.text = "Abbrechen"
	cancel_btn.custom_minimum_size = Vector2(115, 38)
	cancel_btn.pressed.connect(func() -> void:
		AudioMgr.play_sfx("ui_click")
		visible = false
		cancelled.emit()
	)
	foot.add_child(cancel_btn)


func open_prediction(
	parent_a: Dictionary,
	parent_b: Dictionary,
	chapter_mode: String,
	lang_mode: String,
	target_trait: String,
	target_value: String,
	target_label: String
) -> void:
	AudioMgr.play_sfx("predict_chime")
	for ch in _chips_box.get_children(): ch.queue_free()
	for ch in _mystery_box.get_children(): ch.queue_free()

	var is_mystery := GeneticsEngine.is_trait_hidden(parent_a, target_trait) or GeneticsEngine.is_trait_hidden(parent_b, target_trait)

	if is_mystery:
		_chips_box.visible = false
		_mystery_box.visible = true
		_title_lbl.text = "Testkreuzungs-Hypothese"
		var term_het := "mischerbig" if lang_mode == "entdecker" else "heterozygot"
		var rec_label := "gelbes" if target_trait == "coat" else "rundohriges"
		_question_lbl.text = "Du paarst ein Geheimnis-Tier! Woran erkennst du gleich nach dem Schlüpfen sicher, dass es %s ist?" % term_het

		var opts := [
			{"id": "rec_appears", "correct": true, "text": "Mindestens ein %s Junges schlüpft (das schwache/rezessive Merkmal taucht auf!)." % rec_label},
			{"id": "always_dom", "correct": false, "text": "Alle Nachkommen sehen genau gleich aus wie das Geheimnis-Tier."},
			{"id": "random", "correct": false, "text": "Man kann das bei einer Testkreuzung gar nicht erkennen."},
		]
		for opt in opts:
			var b := Button.new()
			b.text = str(opt["text"])
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.custom_minimum_size = Vector2(520, 44)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var is_ok := bool(opt["correct"])
			b.pressed.connect(func() -> void:
				AudioMgr.play_sfx("predict_correct" if is_ok else "ui_click")
				visible = false
				prediction_submitted.emit({
					"is_mystery": true,
					"correct": is_ok,
					"chosen_text": str(opt["text"]),
					"target_trait": target_trait,
					"target_value": target_value,
					"target_label": target_label,
				})
			)
			_mystery_box.add_child(b)
	else:
		_chips_box.visible = true
		_mystery_box.visible = false
		_title_lbl.text = "Vorhersage vor dem Schlüpfen!"
		var exact_prob := GeneticsEngine.compute_target_probability(parent_a, parent_b, chapter_mode, {target_trait: target_value})
		var exact_pct := int(round(exact_prob * 100.0))

		_question_lbl.text = "Wie hoch ist die Chance, dass ein Junges mit „%s“ schlüpft?\n(%s × %s)" % [
			target_label,
			GeneticsEngine.format_creature_genotype(parent_a, [target_trait]),
			GeneticsEngine.format_creature_genotype(parent_b, [target_trait]),
		]

		for pct: int in [0, 25, 50, 75, 100]:
			var b := Button.new()
			b.custom_minimum_size = Vector2(96, 62)
			if lang_mode == "entdecker":
				b.text = "%d %%\n(%s)" % [pct, GeneticsEngine.fraction_text_for_percent(pct)]
			else:
				b.text = "%d %%" % pct
			b.add_theme_font_size_override("font_size", 14)
			var chosen_pct: int = pct
			b.pressed.connect(func() -> void:
				var ok := absi(chosen_pct - exact_pct) <= 2
				AudioMgr.play_sfx("predict_correct" if ok else "ui_click")
				visible = false
				prediction_submitted.emit({
					"is_mystery": false,
					"correct": ok,
					"chosen_pct": chosen_pct,
					"expected_pct": exact_pct,
					"target_trait": target_trait,
					"target_value": target_value,
					"target_label": target_label,
				})
			)
			_chips_box.add_child(b)

	visible = true
