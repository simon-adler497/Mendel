class_name CreatureBuilder
extends RefCounted
## Baut modulare 3D-Plüsch-Monster (CreatureRig) aus den Blender-GLB-Teilen zusammen
## und wendet den Plüsch-/Muster-ShaderMaterial (Einfarbig, Intermediär, Kodominant)
## auf alle Oberflächen mit 'fur_material' an.

const BODY_PATH := "res://assets/models/creature_body.glb"
const EARS_POINTY_PATH := "res://assets/models/ears_pointy.glb"
const EARS_ROUND_PATH := "res://assets/models/ears_round.glb"
const TAIL_BUSHY_PATH := "res://assets/models/tail_bushy.glb"
const TAIL_SMOOTH_PATH := "res://assets/models/tail_smooth.glb"
const FUR_SHADER_PATH := "res://shaders/plush_fur.gdshader"

static var _cache: Dictionary = {}
static var _fur_shader: Shader


static func _get_scene(path: String) -> PackedScene:
	if not _cache.has(path):
		_cache[path] = load(path)
	return _cache[path]


static func _get_fur_shader() -> Shader:
	if _fur_shader == null:
		_fur_shader = load(FUR_SHADER_PATH)
	return _fur_shader


static func build_creature_rig(creature_data: Dictionary) -> CreatureRig:
	var rig := CreatureRig.new()
	rig.name = "Creature_%d" % int(creature_data["id"])

	var pivot := Node3D.new()
	pivot.name = "BodyPivot"
	rig.add_child(pivot)
	rig.body_pivot = pivot

	# 1. Grundkörper laden
	var body_scene := _get_scene(BODY_PATH)
	var body_inst := body_scene.instantiate()
	pivot.add_child(body_inst)

	var socket_ears: Node3D = body_inst.find_child("socket_ears", true, false)
	var socket_tail: Node3D = body_inst.find_child("socket_tail", true, false)
	var socket_head_top: Node3D = body_inst.find_child("socket_head_top", true, false)
	rig.head_top_socket = socket_head_top

	# 2. Passende Ohren auf socket_ears montieren
	var pheno: Dictionary = creature_data["phenotype"]
	var ears_path := EARS_POINTY_PATH if str(pheno["ears"]) == "pointy" else EARS_ROUND_PATH
	var ears_inst := _get_scene(ears_path).instantiate()
	if socket_ears:
		socket_ears.add_child(ears_inst)
	else:
		pivot.add_child(ears_inst)
	rig.ear_left = ears_inst.find_child("ear_left", true, false)
	rig.ear_right = ears_inst.find_child("ear_right", true, false)

	# 3. Passenden Schwanz auf socket_tail montieren
	var tail_path := TAIL_BUSHY_PATH if str(pheno["tail"]) == "bushy" else TAIL_SMOOTH_PATH
	var tail_inst := _get_scene(tail_path).instantiate()
	if socket_tail:
		socket_tail.add_child(tail_inst)
	else:
		pivot.add_child(tail_inst)
	rig.tail_node = tail_inst

	# 4. Plüsch-/Muster-Shader auf alle 'fur_material'-Flächen anwenden
	var fur_mat := _create_fur_shader_material(creature_data)
	rig.fur_shader_mat = fur_mat
	_apply_fur_material_recursive(pivot, fur_mat)

	rig.set_creature_data(creature_data)
	rig.setup_indicators()
	return rig


static func _create_fur_shader_material(creature_data: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_fur_shader()
	var coat: String = str(creature_data["phenotype"]["coat"])

	mat.set_shader_parameter("color_secondary", GeneticsEngine.COLOR_YELLOW)
	mat.set_shader_parameter("color_intermediate", GeneticsEngine.COLOR_GREEN)
	mat.set_shader_parameter("spot_seed", float(creature_data.get("spot_seed", 1.0)))
	mat.set_shader_parameter("highlight_boost", 0.0)

	match coat:
		"blue":
			mat.set_shader_parameter("pattern_mode", 0)
			mat.set_shader_parameter("color_primary", GeneticsEngine.COLOR_BLUE)
		"yellow":
			mat.set_shader_parameter("pattern_mode", 0)
			mat.set_shader_parameter("color_primary", GeneticsEngine.COLOR_YELLOW)
		"green":
			mat.set_shader_parameter("pattern_mode", 1)
			mat.set_shader_parameter("color_primary", GeneticsEngine.COLOR_GREEN)
		"spotted":
			mat.set_shader_parameter("pattern_mode", 2)
			mat.set_shader_parameter("color_primary", GeneticsEngine.COLOR_BLUE)
			mat.set_shader_parameter("color_secondary", GeneticsEngine.COLOR_YELLOW)
		_:
			mat.set_shader_parameter("pattern_mode", 0)
			mat.set_shader_parameter("color_primary", GeneticsEngine.COLOR_BLUE)
	return mat


static func _apply_fur_material_recursive(node: Node, fur_mat: ShaderMaterial) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var sc := mi.mesh.get_surface_count()
			for idx in range(sc):
				var orig := mi.mesh.surface_get_material(idx)
				if orig != null and orig.resource_name.begins_with("fur_material"):
					mi.set_surface_override_material(idx, fur_mat)
	for child in node.get_children():
		_apply_fur_material_recursive(child, fur_mat)
