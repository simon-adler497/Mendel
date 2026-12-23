class_name EggAnimator
extends Node3D
## Animiert 1 Ei oder einen 4er-Wurf auf dem Brutnest:
## Wackeln -> Knacken + Deckel-Aufplatzen -> Schimmer-Partikel -> Signal 'hatched'.

signal all_eggs_hatched(offspring_list: Array)

const EGG_SCENE_PATH := "res://assets/models/egg.glb"

static var _egg_scene: PackedScene
var _active_eggs: Array[Node3D] = []
var _is_hatching: bool = false


func is_hatching() -> bool:
	return _is_hatching


func start_hatch(nest_pos: Vector3, offspring_list: Array) -> void:
	if offspring_list.is_empty():
		all_eggs_hatched.emit([])
		return
	_clear_eggs()
	_is_hatching = true

	if _egg_scene == null:
		_egg_scene = load(EGG_SCENE_PATH)

	var count := offspring_list.size()
	var offsets: Array[Vector3] = []
	if count == 1:
		offsets.append(Vector3.ZERO)
	else:
		# 4er-Wurf sauber nebeneinander im Bogen vor dem Nest
		var spread := 0.56
		for i in range(count):
			var frac := float(i) - float(count - 1) * 0.5
			offsets.append(Vector3(frac * spread, 0.0, absf(frac) * 0.14))

	for i in range(count):
		var egg_root := _egg_scene.instantiate() as Node3D
		egg_root.position = nest_pos + offsets[i]
		egg_root.scale = Vector3(0.05, 0.05, 0.05)
		add_child(egg_root)
		_active_eggs.append(egg_root)
		_tint_egg_subtle(egg_root, str(offspring_list[i]["phenotype"]["coat"]))

		var delay := float(i) * 0.10
		_animate_single_egg(egg_root, delay, i == 0)

	# Nach Abschluss der Schlüpf-Sequenz alle Tiere übergeben
	var total_wait := 1.05 + float(count - 1) * 0.10
	var tw := create_tween()
	tw.tween_interval(total_wait)
	tw.tween_callback(func() -> void:
		AudioMgr.play_sfx("egg_hatch", -3.0, 0.03)
		for egg in _active_eggs:
			if is_instance_valid(egg):
				_spawn_hatch_particles(egg.global_position + Vector3(0.0, 0.30, 0.0))
		_clear_eggs()
		_is_hatching = false
		all_eggs_hatched.emit(offspring_list)
	)


func _animate_single_egg(egg_root: Node3D, delay: float, play_crack_sound: bool) -> void:
	var egg_top: Node3D = egg_root.find_child("egg_top", true, false)
	var tw := create_tween()
	tw.tween_interval(delay)
	# Einploppen
	tw.tween_property(egg_root, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# Wackeln
	tw.tween_property(egg_root, "rotation:z", 0.22, 0.09)
	tw.tween_property(egg_root, "rotation:z", -0.22, 0.12)
	tw.tween_property(egg_root, "rotation:z", 0.16, 0.10)
	tw.tween_property(egg_root, "rotation:z", 0.0, 0.08)
	# Knacken & Deckel aufspringen
	tw.tween_callback(func() -> void:
		if play_crack_sound:
			AudioMgr.play_sfx("egg_crack", -3.5, 0.05)
	)
	if egg_top != null:
		tw.set_parallel(true)
		tw.tween_property(egg_top, "position:y", egg_top.position.y + 0.34, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(egg_top, "rotation:z", 0.65, 0.26)
		tw.tween_property(egg_top, "rotation:x", -0.35, 0.26)
		tw.set_parallel(false)
	tw.tween_interval(0.16)
	tw.tween_property(egg_root, "scale", Vector3(0.05, 0.05, 0.05), 0.16)


func _tint_egg_subtle(egg_root: Node3D, coat: String) -> void:
	# Dezenter Pastell-Schimmer an der Eierschale (verrät noch nicht alles, wirkt lebendig)
	var tint := Color(0.98, 0.94, 0.86, 1.0)
	match coat:
		"blue": tint = Color(0.92, 0.95, 1.0, 1.0)
		"yellow": tint = Color(1.0, 0.97, 0.87, 1.0)
		"green": tint = Color(0.91, 0.98, 0.92, 1.0)
		"spotted": tint = Color(0.96, 0.96, 0.90, 1.0)
	for child in egg_root.find_children("*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi and mi.mesh and mi.mesh.get_surface_count() > 0:
			var smat := StandardMaterial3D.new()
			smat.albedo_color = tint
			smat.roughness = 0.55
			mi.set_surface_override_material(0, smat)


func _spawn_hatch_particles(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = pos
	p.emitting = true
	p.one_shot = true
	p.explosiveness = 0.92
	p.amount = 16
	p.lifetime = 0.65
	p.direction = Vector3(0.0, 1.0, 0.0)
	p.spread = 58.0
	p.initial_velocity_min = 1.6
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0.0, -4.5, 0.0)
	p.scale_amount_min = 0.06
	p.scale_amount_max = 0.12
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 6
	sm.rings = 4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.90, 0.42, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.88, 0.35, 1.0)
	mat.emission_energy_multiplier = 0.8
	sm.material = mat
	p.mesh = sm
	add_child(p)
	var tw := create_tween()
	tw.tween_interval(0.9)
	tw.tween_callback(p.queue_free)


func _clear_eggs() -> void:
	for e in _active_eggs:
		if is_instance_valid(e):
			e.queue_free()
	_active_eggs.clear()
