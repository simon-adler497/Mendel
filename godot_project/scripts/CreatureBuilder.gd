class_name CreatureBuilder
extends RefCounted
## Baut modulare 3D-Plüsch-Monster (CreatureRig) aus den Blender-GLB-Teilen zusammen
## und wendet den samtigen Plüsch-/Muster-ShaderMaterial einheitlich auf alle
## Oberflächen mit 'fur_material' an (inkl. eingebetteter Noise-Normal-Map).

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


static func get_visual_signature(creature_data: Dictionary) -> String:
	var p: Dictionary = creature_data.get("phenotype", {})
	return "%s|%s|%s|%.2f" % [
		str(p.get("coat", "")),
		str(p.get("ears", "")),
		str(p.get("tail", "")),
		float(creature_data.get("spot_seed", 0.0)),
	]


static func build_creature_rig(creature_data: Dictionary) -> CreatureRig:
	var rig := CreatureRig.new()
	rig.name = "Creature_%d" % int(creature_data["id"])
	rig.visual_signature = get_visual_signature(creature_data)

	var pivot := Node3D.new()
	pivot.name = "BodyPivot"
	rig.add_child(pivot)
	rig.body_pivot = pivot

	# 1. Grundkörper laden
	var body_inst := _get_scene(BODY_PATH).instantiate()
	pivot.add_child(body_inst)

	var socket_ears: Node3D = body_inst.find_child("socket_ears", true, false)
	var socket_tail: Node3D = body_inst.find_child("socket_tail", true, false)
	var socket_head_top: Node3D = body_inst.find_child("socket_head_top", true, false)
	rig.head_top_socket = socket_head_top
	rig.left_eye = body_inst.find_child("LeftEye", true, false)
	rig.right_eye = body_inst.find_child("RightEye", true, false)
	rig.left_arm = body_inst.find_child("LeftArm", true, false)
	rig.right_arm = body_inst.find_child("RightArm", true, false)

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

	# 4. Eingebettete samtige Normal-Map aus dem Körper-GLB auslesen und einheitlich teilen
	var shared_normal_tex: Texture2D = _find_fur_normal_texture(body_inst)
	var fur_mat := _create_fur_shader_material(creature_data, shared_normal_tex)
	rig.fur_shader_mat = fur_mat
	_apply_fur_material_recursive(pivot, fur_mat)

	rig.set_creature_data(creature_data)
	rig.setup_indicators()
	return rig


static func _find_fur_normal_texture(node: Node) -> Texture2D:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for idx in range(mi.mesh.get_surface_count()):
				var orig := mi.mesh.surface_get_material(idx)
				if orig is BaseMaterial3D and orig.resource_name.begins_with("fur_material"):
					var bm := orig as BaseMaterial3D
					if bm.normal_texture != null:
						return bm.normal_texture
	for ch in node.get_children():
		var found := _find_fur_normal_texture(ch)
		if found != null:
			return found
	return null


static func _create_fur_shader_material(creature_data: Dictionary, normal_tex: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_fur_shader()
	var coat: String = str(creature_data["phenotype"]["coat"])

	mat.set_shader_parameter("color_secondary", GeneticsEngine.COLOR_YELLOW)
	mat.set_shader_parameter("color_intermediate", GeneticsEngine.COLOR_GREEN)
	mat.set_shader_parameter("spot_seed", float(creature_data.get("spot_seed", 1.0)))
	mat.set_shader_parameter("highlight_boost", 0.0)
	if normal_tex != null:
		mat.set_shader_parameter("has_normal_map", true)
		mat.set_shader_parameter("velvet_normal_map", normal_tex)
	else:
		mat.set_shader_parameter("has_normal_map", false)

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
