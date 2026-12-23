class_name OrbitCamera
extends Camera3D
## Sanfte Orbit-Kamera für Desktop (Maus-Ziehen, Mausrad) und Tablet/iPad
## (1-Finger-Drehen, 2-Finger-Pinch-Zoom) inkl. Raycast-Klick auf Kreaturen.

signal creature_picked(creature_id: int)
signal empty_clicked()

var target: Vector3 = Vector3(0.0, 0.45, 0.05)
var distance: float = 7.4
var min_distance: float = 4.5
var max_distance: float = 11.0
var yaw_deg: float = 0.0
var pitch_deg: float = 34.0
var min_pitch_deg: float = 16.0
var max_pitch_deg: float = 62.0

var _target_distance: float = 7.4
var _target_yaw: float = 0.0
var _target_pitch: float = 34.0

var _dragging: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _moved_dist: float = 0.0
var _touches: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var input_blocked: bool = false


func _ready() -> void:
	fov = 42.0
	near = 0.1
	far = 100.0
	_update_camera_transform()


func reset_view() -> void:
	_target_yaw = 0.0
	_target_pitch = 34.0
	_target_distance = 7.4


func _process(delta: float) -> void:
	var t := minf(1.0, delta * 10.0)
	yaw_deg = lerpf(yaw_deg, _target_yaw, t)
	pitch_deg = lerpf(pitch_deg, _target_pitch, t)
	distance = lerpf(distance, _target_distance, t)
	_update_camera_transform()


func _update_camera_transform() -> void:
	var yaw := deg_to_rad(yaw_deg)
	var pitch := deg_to_rad(pitch_deg)
	var horiz := cos(pitch) * distance
	var offset := Vector3(sin(yaw) * horiz, sin(pitch) * distance, cos(yaw) * horiz)
	position = target + offset
	look_at(target, Vector3.UP)


func _unhandled_input(event: InputEvent) -> void:
	if input_blocked:
		_dragging = false
		_touches.clear()
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_target_distance = clampf(_target_distance - 0.55, min_distance, max_distance)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_target_distance = clampf(_target_distance + 0.55, min_distance, max_distance)
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_dragging = true
				_press_pos = mb.position
				_moved_dist = 0.0
			else:
				if _dragging and mb.button_index == MOUSE_BUTTON_LEFT and _moved_dist < 9.0:
					_pick_at(mb.position)
				_dragging = false

	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		_moved_dist += mm.relative.length()
		_target_yaw -= mm.relative.x * 0.34
		_target_pitch = clampf(_target_pitch + mm.relative.y * 0.28, min_pitch_deg, max_pitch_deg)

	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				_press_pos = st.position
				_moved_dist = 0.0
			elif _touches.size() == 2:
				_prev_pinch_dist = _current_pinch_dist()
		else:
			if _touches.size() == 1 and _moved_dist < 14.0:
				_pick_at(st.position)
			_touches.erase(st.index)
			_prev_pinch_dist = 0.0

	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			_moved_dist += sd.relative.length()
			_target_yaw -= sd.relative.x * 0.36
			_target_pitch = clampf(_target_pitch + sd.relative.y * 0.30, min_pitch_deg, max_pitch_deg)
		elif _touches.size() >= 2:
			_moved_dist = 99.0
			var cur_d := _current_pinch_dist()
			if _prev_pinch_dist > 1.0:
				var diff := _prev_pinch_dist - cur_d
				_target_distance = clampf(_target_distance + diff * 0.014, min_distance, max_distance)
			_prev_pinch_dist = cur_d


func _current_pinch_dist() -> float:
	var vals := _touches.values()
	if vals.size() < 2:
		return 0.0
	return (vals[0] as Vector2).distance_to(vals[1] as Vector2)


func _pick_at(screen_pos: Vector2) -> void:
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var from := project_ray_origin(screen_pos)
	var to := from + project_ray_normal(screen_pos) * 40.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit := space.intersect_ray(query)
	if hit and hit.has("collider"):
		var col: Object = hit["collider"]
		if col and col.has_meta("creature_id"):
			var cid := int(col.get_meta("creature_id"))
			creature_picked.emit(cid)
			return
	empty_clicked.emit()
