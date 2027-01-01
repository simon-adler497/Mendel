class_name DioramaStage
extends Node3D
## Verwaltet die 3D-Bühne ('lab_stage.glb'), 3-Punkt-Beleuchtung, ACES/SSAO-Environment,
## Eltern-Podeste, Brutnest-Animation und maximal 15 sichtbare 3D-Kreaturen.

signal creature_selected(creature_id: int)
signal eggs_hatched(offspring_list: Array)

const STAGE_PATH := "res://assets/models/lab_stage.glb"
const MAX_VISIBLE_CREATURES := 15

var camera: OrbitCamera
var egg_animator: EggAnimator
var slot_parent_a_pos: Vector3 = Vector3(-1.45, 0.14, -0.55)
var slot_parent_b_pos: Vector3 = Vector3(1.45, 0.14, -0.55)
var slot_nest_pos: Vector3 = Vector3(0.0, 0.165, 0.55)

var _creatures_container: Node3D
var _rigs: Dictionary = {} # creature_id -> CreatureRig
var _grazing_spots: Array[Vector3] = []
var _grazing_yaws: Array[float] = []


func _ready() -> void:
	_setup_environment()
	_load_stage_model()
	_build_grazing_spots()

	_creatures_container = Node3D.new()
	_creatures_container.name = "Creatures"
	add_child(_creatures_container)

	egg_animator = EggAnimator.new()
	egg_animator.name = "EggAnimator"
	egg_animator.all_eggs_hatched.connect(func(list: Array) -> void:
		eggs_hatched.emit(list)
	)
	add_child(egg_animator)

	camera = OrbitCamera.new()
	camera.name = "OrbitCamera"
	camera.creature_picked.connect(func(cid: int) -> void:
		creature_selected.emit(cid)
	)
	add_child(camera)


func _setup_environment() -> void:
	# Sanftes, nicht überbelichtetes Animal-Crossing-Garten-Licht mit ACES Tonemapping & SSAO
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.50, 0.74, 0.90, 1.0)
	sky_mat.sky_horizon_color = Color(0.84, 0.91, 0.95, 1.0)
	sky_mat.ground_horizon_color = Color(0.76, 0.84, 0.76, 1.0)
	sky_mat.ground_bottom_color = Color(0.58, 0.70, 0.58, 1.0)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.30
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85

	# SSAO (aktiv auf Forward+; im WebGL2/Compatibility-Renderer sicher & fehlerfrei ignoriert)
	env.ssao_enabled = true
	env.ssao_radius = 0.65
	env.ssao_intensity = 1.65
	env.ssao_power = 1.4

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	# 1. Warmes Hauptlicht (Key Light) – dezent gedämpft, damit helle Farben wie Gelb nicht überstrahlen!
	var key_light := DirectionalLight3D.new()
	key_light.name = "KeyLight_WarmSun"
	key_light.light_color = Color(1.0, 0.94, 0.85, 1.0)
	key_light.light_energy = 0.66
	key_light.shadow_enabled = true
	key_light.shadow_blur = 2.6
	key_light.shadow_opacity = 0.65
	key_light.rotation_degrees = Vector3(-46.0, 34.0, 0.0)
	add_child(key_light)

	# 2. Sanftes Aufhelllicht (Fill Light) von der Schattenseite
	var fill_light := DirectionalLight3D.new()
	fill_light.name = "FillLight_Soft"
	fill_light.light_color = Color(0.86, 0.92, 1.0, 1.0)
	fill_light.light_energy = 0.18
	fill_light.shadow_enabled = false
	fill_light.rotation_degrees = Vector3(-22.0, -118.0, 0.0)
	add_child(fill_light)

	# 3. Kühles Rim Light von hinten für weiche, plastische Silhouetten
	var rim_light := DirectionalLight3D.new()
	rim_light.name = "RimLight_CoolBack"
	rim_light.light_color = Color(0.74, 0.87, 1.0, 1.0)
	rim_light.light_energy = 0.42
	rim_light.shadow_enabled = false
	rim_light.rotation_degrees = Vector3(-28.0, 175.0, 0.0)
	add_child(rim_light)


func _load_stage_model() -> void:
	var scene := load(STAGE_PATH) as PackedScene
	if scene == null:
		return
	var stage := scene.instantiate()
	stage.name = "LabStageModel"
	add_child(stage)

	var sa: Node3D = stage.find_child("slot_parent_a", true, false)
	var sb: Node3D = stage.find_child("slot_parent_b", true, false)
	var sn: Node3D = stage.find_child("slot_nest", true, false)
	if sa:
		slot_parent_a_pos = sa.global_position
	if sb:
		slot_parent_b_pos = sb.global_position
	if sn:
		slot_nest_pos = sn.global_position


func _build_grazing_spots() -> void:
	var coords := [
		Vector3(-2.60, 0.01, 0.45),
		Vector3(2.60, 0.01, 0.45),
		Vector3(-2.15, 0.01, 1.75),
		Vector3(2.15, 0.01, 1.75),
		Vector3(-0.95, 0.01, 2.35),
		Vector3(0.95, 0.01, 2.35),
		Vector3(0.00, 0.01, 2.65),
		Vector3(-3.05, 0.01, -0.85),
		Vector3(3.05, 0.01, -0.85),
		Vector3(-2.45, 0.01, -2.00),
		Vector3(2.45, 0.01, -2.00),
		Vector3(-0.85, 0.01, -2.35),
		Vector3(0.85, 0.01, -2.35),
	]
	for p in coords:
		_grazing_spots.append(p)
		var look_dir := Vector3(-p.x * 0.25, 0.0, 2.2 - p.z * 0.2).normalized()
		_grazing_yaws.append(atan2(look_dir.x, look_dir.z))


func clear_all_rigs() -> void:
	## Entfernt alle 3D-Kreaturen sauber (z. B. beim Auftrags-, Kapitel- oder Moduswechsel).
	for cid in _rigs.keys():
		var rig: CreatureRig = _rigs[cid]
		if is_instance_valid(rig):
			rig.queue_free()
	_rigs.clear()


func sync_creatures(
	all_creatures: Array,
	parent_a_id: int,
	parent_b_id: int,
	selected_id: int
) -> void:
	## Synchronisiert die 3D-Rigs und baut jedes Rig neu, falls sich seine visuelle Signatur
	## (Fellfarbe, Ohrenform, Schwanzform, Flecken-Seed) geändert hat!
	var desired_ids: Dictionary = {}
	var active_non_parents: Array = []

	for c in all_creatures:
		if not bool(c.get("archived", false)):
			var cid := int(c["id"])
			desired_ids[cid] = c
			if cid != parent_a_id and cid != parent_b_id:
				active_non_parents.append(c)

	var to_remove: Array[int] = []
	for cid in _rigs.keys():
		if not desired_ids.has(cid):
			to_remove.append(cid)
	for cid in to_remove:
		var old_rig: CreatureRig = _rigs[cid]
		if is_instance_valid(old_rig):
			old_rig.queue_free()
		_rigs.erase(cid)

	for cid in desired_ids.keys():
		var cdata: Dictionary = desired_ids[cid]
		var wanted_sig := CreatureBuilder.get_visual_signature(cdata)
		var rig: CreatureRig
		var is_new := false

		if _rigs.has(cid):
			var existing: CreatureRig = _rigs[cid]
			if not is_instance_valid(existing) or existing.visual_signature != wanted_sig:
				if is_instance_valid(existing):
					existing.queue_free()
				_rigs.erase(cid)

		if not _rigs.has(cid):
			rig = CreatureBuilder.build_creature_rig(cdata)
			_creatures_container.add_child(rig)
			_rigs[cid] = rig
			is_new = true
		else:
			rig = _rigs[cid]
			rig.set_creature_data(cdata)

		var role := 0
		if cid == parent_a_id:
			role = 1
		elif cid == parent_b_id:
			role = 2
		rig.set_parent_role(role)
		rig.set_selected(cid == selected_id)

		if role == 1:
			rig.set_stage_target(slot_parent_a_pos, 0.28, is_new)
		elif role == 2:
			rig.set_stage_target(slot_parent_b_pos, -0.28, is_new)

		if is_new:
			rig.play_hop(1.1)

	for idx in range(active_non_parents.size()):
		var cid := int(active_non_parents[idx]["id"])
		if not _rigs.has(cid):
			continue
		var rig: CreatureRig = _rigs[cid]
		var spot_idx := idx % _grazing_spots.size()
		var pos := _grazing_spots[spot_idx]
		var yaw := _grazing_yaws[spot_idx]
		if rig.position.length() < 0.01 and int(active_non_parents[idx].get("gen_num", 0)) > 0:
			rig.position = slot_nest_pos
			rig.play_hop(1.2)
		rig.set_stage_target(pos, yaw, false)


func trigger_creature_hop(creature_id: int) -> void:
	if _rigs.has(creature_id) and is_instance_valid(_rigs[creature_id]):
		(_rigs[creature_id] as CreatureRig).play_hop(1.0)


func start_egg_hatch(offspring_list: Array) -> void:
	egg_animator.start_hatch(slot_nest_pos, offspring_list)


func is_hatching() -> bool:
	return egg_animator != null and egg_animator.is_hatching()
