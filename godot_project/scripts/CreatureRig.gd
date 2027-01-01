class_name CreatureRig
extends Node3D
## Animiertes 3D-Plüsch-Monster im Diorama:
## - Sanftes Atmen (Squash & Stretch), Ohren-Wackeln, Schwanz-Wedeln, freudiges Hüpfen
## - Klickbare Area3D-Hitbox für Desktop & Touch
## - Auswahl-Halo + Status-Badge (E1 / E2 / ?) auf socket_head_top

var creature_id: int = -1
var creature_data: Dictionary = {}
var visual_signature: String = ""

var body_pivot: Node3D
var ear_left: Node3D
var ear_right: Node3D
var tail_node: Node3D
var head_top_socket: Node3D
var left_eye: Node3D
var right_eye: Node3D
var left_arm: Node3D
var right_arm: Node3D
var fur_shader_mat: ShaderMaterial

var _halo_mesh: MeshInstance3D
var _status_label: Label3D
var _status_label_base_y: float = 0.30
var _phase: float = 0.0
var _hop_timer: float = 0.0
var _hop_duration: float = 0.42
var _is_selected: bool = false
var _parent_role: int = 0 # 0=keiner, 1=Elternteil 1, 2=Elternteil 2
var _blink_timer: Timer
var _wave_timer: Timer
var _is_waving: bool = false
var _right_arm_rest_rot: Vector3 = Vector3.ZERO
var _left_eye_base_scale: Vector3 = Vector3.ONE
var _right_eye_base_scale: Vector3 = Vector3.ONE

var target_position: Vector3 = Vector3.ZERO
var target_yaw: float = 0.0
var _has_target: bool = false


func _ready() -> void:
	_phase = randf() * TAU
	_create_hitbox()
	if right_arm != null:
		_right_arm_rest_rot = right_arm.rotation
	if left_eye != null:
		_left_eye_base_scale = left_eye.scale
	if right_eye != null:
		_right_eye_base_scale = right_eye.scale
	_setup_idle_timers()


func _setup_idle_timers() -> void:
	# Zufälliger Blinzel-Timer (3.0 bis 6.5 s, versetzter Start pro Kreatur)
	_blink_timer = Timer.new()
	_blink_timer.one_shot = true
	_blink_timer.timeout.connect(_on_blink_timeout)
	add_child(_blink_timer)
	_blink_timer.start(randf_range(1.0, 5.0))

	# Zufälliger Winke-Timer (ruhig & selten: 20 bis 45 s, stark versetzter Start)
	_wave_timer = Timer.new()
	_wave_timer.one_shot = true
	_wave_timer.timeout.connect(_on_wave_timeout)
	add_child(_wave_timer)
	_wave_timer.start(randf_range(6.0, 32.0))


func _append_single_blink(tw: Tween) -> void:
	# Sequenzieller Standard-Tween mit .parallel() nur für das jeweils zweite Auge:
	# 0.08s schließen -> 0.03s halten -> 0.09s öffnen
	tw.tween_property(left_eye, "scale:y", _left_eye_base_scale.y * 0.08, 0.08)
	tw.parallel().tween_property(right_eye, "scale:y", _right_eye_base_scale.y * 0.08, 0.08)
	tw.tween_interval(0.03)
	tw.tween_property(left_eye, "scale:y", _left_eye_base_scale.y, 0.09)
	tw.parallel().tween_property(right_eye, "scale:y", _right_eye_base_scale.y, 0.09)


func _on_blink_timeout() -> void:
	if left_eye != null and right_eye != null and is_inside_tree():
		var tw := create_tween()
		tw.set_trans(Tween.TRANS_SINE)
		tw.set_ease(Tween.EASE_IN_OUT)
		_append_single_blink(tw)

		# 20 % Chance auf kurzes Doppel-Blinzeln
		if randf() < 0.20:
			tw.tween_interval(0.08)
			_append_single_blink(tw)

	if _blink_timer != null:
		_blink_timer.start(randf_range(3.0, 6.5))


func _on_wave_timeout() -> void:
	if right_arm != null and not _is_waving and is_inside_tree():
		_is_waving = true
		var base_rot := _right_arm_rest_rot
		var wave_up_z := base_rot.z + deg_to_rad(112.0)
		var wave_fwd_x := base_rot.x + deg_to_rad(-14.0)
		var swing := deg_to_rad(20.0)
		var cycles := randi_range(2, 3)

		var tw := create_tween()
		tw.set_trans(Tween.TRANS_SINE)
		tw.set_ease(Tween.EASE_IN_OUT)
		# Arm nach oben in Winke-Position heben
		tw.tween_property(right_arm, "rotation:z", wave_up_z, 0.26)
		tw.parallel().tween_property(right_arm, "rotation:x", wave_fwd_x, 0.26)
		# 2-3 schnelle kleine Hin-und-Her-Drehungen (±20°)
		for _i in range(cycles):
			tw.tween_property(right_arm, "rotation:z", wave_up_z + swing, 0.13)
			tw.tween_property(right_arm, "rotation:z", wave_up_z - swing, 0.13)
		# Arm wieder sanft in die Ausgangsrotation absenken
		tw.tween_property(right_arm, "rotation:z", base_rot.z, 0.28)
		tw.parallel().tween_property(right_arm, "rotation:x", base_rot.x, 0.28)
		tw.tween_callback(func() -> void:
			_is_waving = false
		)

	if _wave_timer != null:
		_wave_timer.start(randf_range(20.0, 45.0))


func _create_hitbox() -> void:
	var area := Area3D.new()
	area.name = "PickArea"
	area.input_ray_pickable = true
	area.set_meta("creature_id", creature_id)
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 0.92
	col.shape = shape
	col.position = Vector3(0.0, 0.46, 0.0)
	area.add_child(col)
	add_child(area)


func setup_indicators() -> void:
	# Sanfte Kontaktschatten-Scheibe (weicher AO-Effekt im Animal-Crossing-Stil, auch in WebGL2!)
	var shadow_disc := MeshInstance3D.new()
	shadow_disc.name = "ContactShadow"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.34
	cyl.height = 0.008
	cyl.radial_segments = 20
	shadow_disc.mesh = cyl
	var smat := StandardMaterial3D.new()
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.albedo_color = Color(0.10, 0.16, 0.12, 0.24)
	shadow_disc.material_override = smat
	shadow_disc.position = Vector3(0.0, 0.012, 0.0)
	add_child(shadow_disc)

	# Sanfter Boden-Auswahlring
	_halo_mesh = MeshInstance3D.new()
	_halo_mesh.name = "SelectionHalo"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.34
	torus.outer_radius = 0.43
	torus.rings = 18
	torus.ring_segments = 8
	_halo_mesh.mesh = torus
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.98, 0.78, 0.20, 0.95)
	hmat.emission_enabled = true
	hmat.emission = Color(0.98, 0.78, 0.20, 1.0)
	hmat.emission_energy_multiplier = 0.65
	hmat.roughness = 0.5
	_halo_mesh.material_override = hmat
	_halo_mesh.position = Vector3(0.0, 0.03, 0.0)
	_halo_mesh.visible = false
	add_child(_halo_mesh)

	# Schwebendes Status-Label über dem Kopf (auf socket_head_top)
	_status_label = Label3D.new()
	_status_label.name = "HeadStatusLabel"
	_status_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_status_label.font_size = 44
	_status_label.outline_size = 10
	_status_label.outline_modulate = Color(0.12, 0.14, 0.18, 1.0)
	_status_label.pixel_size = 0.0048
	_status_label.no_depth_test = false
	if head_top_socket != null:
		_status_label_base_y = 0.30
		_status_label.position = Vector3(0.0, _status_label_base_y, 0.0)
		head_top_socket.add_child(_status_label)
	else:
		_status_label_base_y = 1.18
		_status_label.position = Vector3(0.0, _status_label_base_y, 0.0)
		add_child(_status_label)
	refresh_status_badge()


func set_creature_data(data: Dictionary) -> void:
	creature_data = data
	creature_id = int(data["id"])
	var area := get_node_or_null("PickArea")
	if area:
		area.set_meta("creature_id", creature_id)
	refresh_status_badge()


func set_selected(selected: bool) -> void:
	_is_selected = selected
	if _halo_mesh:
		_halo_mesh.visible = selected or _parent_role != 0
		var mat := _halo_mesh.material_override as StandardMaterial3D
		if mat:
			if selected:
				mat.albedo_color = Color(0.99, 0.80, 0.22, 1.0)
				mat.emission = Color(0.99, 0.80, 0.22, 1.0)
			elif _parent_role == 1:
				mat.albedo_color = Color(0.22, 0.56, 0.92, 1.0)
				mat.emission = Color(0.22, 0.56, 0.92, 1.0)
			elif _parent_role == 2:
				mat.albedo_color = Color(0.92, 0.54, 0.20, 1.0)
				mat.emission = Color(0.92, 0.54, 0.20, 1.0)
	if fur_shader_mat:
		fur_shader_mat.set_shader_parameter("highlight_boost", 0.55 if selected else 0.0)


func set_parent_role(role: int) -> void:
	_parent_role = role
	set_selected(_is_selected)
	refresh_status_badge()


func refresh_status_badge() -> void:
	if _status_label == null:
		return
	var is_mystery := false
	if creature_data.get("is_genotype_hidden", false):
		var hidden: Array = creature_data.get("hidden_traits", [])
		var diag: Dictionary = creature_data.get("diagnosed_traits", {})
		for t in hidden:
			if not bool(diag.get(t, false)):
				is_mystery = true
				break

	if _parent_role == 1:
		_status_label.text = "E1" + (" ?" if is_mystery else "")
		_status_label.modulate = Color(0.32, 0.72, 1.0, 1.0)
		_status_label.visible = true
	elif _parent_role == 2:
		_status_label.text = "E2" + (" ?" if is_mystery else "")
		_status_label.modulate = Color(1.0, 0.68, 0.30, 1.0)
		_status_label.visible = true
	elif is_mystery:
		_status_label.text = "?"
		_status_label.modulate = Color(1.0, 0.84, 0.25, 1.0)
		_status_label.visible = true
	else:
		_status_label.visible = false


func set_stage_target(pos: Vector3, yaw: float, immediate: bool = false) -> void:
	target_position = pos
	target_yaw = yaw
	_has_target = true
	if immediate:
		position = pos
		rotation.y = yaw


func play_hop(strength: float = 1.0) -> void:
	_hop_timer = _hop_duration * clampf(strength, 0.7, 1.3)


func _process(delta: float) -> void:
	_phase += delta * 2.4

	# Sanfte Bewegung zum Zielplatz
	if _has_target:
		position = position.lerp(target_position, minf(1.0, delta * 7.0))
		rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 7.0))

	# Weiches Atmen (Squash & Stretch) + Hüpf-Bogen
	var breath := sin(_phase)
	var sx := 1.0 + breath * 0.028
	var sy := 1.0 - breath * 0.032
	var hop_y := 0.0

	if _hop_timer > 0.0:
		_hop_timer = maxf(0.0, _hop_timer - delta)
		var u := 1.0 - (_hop_timer / _hop_duration)
		hop_y = sin(u * PI) * 0.34
		var stretch := sin(u * PI) * 0.12
		sy += stretch
		sx -= stretch * 0.45

	if body_pivot:
		body_pivot.scale = Vector3(sx, sy, sx)
		body_pivot.position.y = hop_y

	# Sanftes Ohren-Wackeln (ear_left & ear_right)
	var ear_wiggle := sin(_phase * 1.45 + 0.5) * 0.075
	if ear_left:
		ear_left.rotation.z = ear_wiggle
	if ear_right:
		ear_right.rotation.z = -ear_wiggle

	# Sanftes Schwanz-Wedeln
	if tail_node:
		tail_node.rotation.y = sin(_phase * 2.2) * 0.22
		tail_node.rotation.x = sin(_phase * 1.1) * 0.06

	# Sehr ruhiges, langsames Schweben des Status-Labels über den Ohren
	if _status_label and _status_label.visible:
		_status_label.position.y = _status_label_base_y + sin(_phase * 0.55) * 0.012
