class_name CameraRig3D
extends Node3D

const WorldBoundariesScript = preload("res://src/core/world_boundaries.gd")

@export var world_width: float = 96.0
@export var world_depth: float = 96.0
@export var min_orthographic_size: float = 28.0
@export var max_orthographic_size: float = 120.0
@export var default_orthographic_size: float = 76.0
@export var camera_offset: Vector3 = Vector3(72.0, 72.0, 72.0)
@export var pan_smoothing_rate: float = 12.0
@export var zoom_smoothing_rate: float = 10.0
@export var orbit_smoothing_rate: float = 14.0
@export var orbit_sensitivity: float = 0.005
@export var minimum_pitch_degrees: float = 20.0
@export var maximum_pitch_degrees: float = 80.0

var camera: Camera3D = null

var _boundaries: WorldBoundariesScript = null
var _focus: Vector3 = Vector3(48.0, 0.0, 48.0)
var _target_focus: Vector3 = Vector3(48.0, 0.0, 48.0)
var _target_orthographic_size: float = 76.0
var _orbit_distance: float = 1.0
var _yaw: float = 0.0
var _target_yaw: float = 0.0
var _pitch: float = 0.0
var _target_pitch: float = 0.0
var _follow_target: Vector3 = Vector3.ZERO
var _following: bool = false
var reduced_motion: bool = false


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "IsometricCamera"
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.near = 0.1
	camera.far = 500.0
	camera.position = camera_offset
	add_child(camera)

	if _boundaries == null:
		_boundaries = WorldBoundariesScript.new(world_width, world_depth)

	_reset_orbit()
	reset_camera()


func configure(
	p_world_width: float,
	p_world_depth: float,
	p_min_orthographic_size: float = 28.0,
	p_max_orthographic_size: float = 120.0,
	p_default_orthographic_size: float = 76.0
) -> void:
	world_width = maxf(p_world_width, 0.001)
	world_depth = maxf(p_world_depth, 0.001)
	min_orthographic_size = maxf(p_min_orthographic_size, 1.0)
	max_orthographic_size = maxf(p_max_orthographic_size, min_orthographic_size)
	default_orthographic_size = clampf(
		p_default_orthographic_size,
		min_orthographic_size,
		max_orthographic_size
	)
	_boundaries = WorldBoundariesScript.new(world_width, world_depth)
	_target_focus = _boundaries.clamp_3d(
		_target_focus,
		_get_view_margin(_target_orthographic_size)
	)


func reset_camera() -> void:
	if _boundaries == null:
		_boundaries = WorldBoundariesScript.new(world_width, world_depth)

	stop_following()
	_focus = _boundaries.center
	_target_focus = _focus
	_target_orthographic_size = default_orthographic_size
	_reset_orbit()
	_update_camera_transform()
	if camera != null:
		camera.size = default_orthographic_size
		camera.make_current()


func pan_world(p_delta: Vector2) -> void:
	stop_following()
	if _boundaries == null:
		_boundaries = WorldBoundariesScript.new(world_width, world_depth)

	var next_focus: Vector3 = Vector3(
		_target_focus.x + p_delta.x,
		_target_focus.y,
		_target_focus.z + p_delta.y
	)
	_target_focus = _boundaries.clamp_3d(
		next_focus,
		_get_view_margin(_target_orthographic_size)
	)


func pan_screen_delta(p_delta: Vector2) -> void:
	if camera == null:
		return

	var viewport: Viewport = get_viewport()
	if viewport == null:
		return

	var viewport_height: float = viewport.get_visible_rect().size.y
	if viewport_height <= 0.0:
		return

	var units_per_pixel: float = camera.size / viewport_height
	var horizontal: Vector3 = Vector3(
		camera.global_transform.basis.x.x,
		0.0,
		camera.global_transform.basis.x.z
	)
	var vertical: Vector3 = Vector3(
		camera.global_transform.basis.y.x,
		0.0,
		camera.global_transform.basis.y.z
	)

	if horizontal.length_squared() > 0.0001:
		horizontal = horizontal.normalized()
	else:
		horizontal = Vector3.RIGHT
	if vertical.length_squared() > 0.0001:
		vertical = vertical.normalized()
	else:
		vertical = Vector3.FORWARD

	var world_delta: Vector3 = (
		horizontal * (-p_delta.x * units_per_pixel)
		+ vertical * (-p_delta.y * units_per_pixel)
	)
	pan_world(Vector2(world_delta.x, world_delta.z))


func orbit_screen_delta(p_delta: Vector2) -> void:
	orbit_camera(
		Vector2(
			-p_delta.x * orbit_sensitivity,
			-p_delta.y * orbit_sensitivity
		)
	)


func orbit_camera(p_delta_radians: Vector2) -> void:
	_target_yaw += p_delta_radians.x
	_target_pitch = clampf(
		_target_pitch + p_delta_radians.y,
		deg_to_rad(minimum_pitch_degrees),
		deg_to_rad(maximum_pitch_degrees)
	)


func zoom_camera(p_factor: float) -> void:
	if p_factor <= 0.0:
		return

	_target_orthographic_size = clampf(
		_target_orthographic_size / p_factor,
		min_orthographic_size,
		max_orthographic_size
	)
	_clamp_target_focus()


func start_following(p_world_position: Vector3) -> void:
	_following = true
	update_follow_target(p_world_position)


func update_follow_target(p_world_position: Vector3) -> void:
	if _boundaries == null:
		_boundaries = WorldBoundariesScript.new(world_width, world_depth)
	_follow_target = _boundaries.clamp_3d(
		p_world_position,
		_get_view_margin(_target_orthographic_size)
	)
	if _following:
		_target_focus = _follow_target


func stop_following() -> void:
	_following = false


func is_following() -> bool:
	return _following


func get_target_xz() -> Vector2:
	return Vector2(_target_focus.x, _target_focus.z)


func frame_ground(p_height: float) -> void:
	if not _following:
		_target_focus.y = p_height * (1.0 - smoothstep(15.0, 38.0, _target_orthographic_size))


func set_camera_size(p_size: float) -> void:
	_target_orthographic_size = clampf(
		p_size,
		min_orthographic_size,
		max_orthographic_size
	)
	_clamp_target_focus()


func get_camera_state() -> Dictionary:
	return {
		"focus_x": _target_focus.x,
		"focus_z": _target_focus.z,
		"zoom": _target_orthographic_size,
		"actual_focus_x": _focus.x,
		"actual_focus_z": _focus.z,
		"actual_zoom": camera.size if camera != null else _target_orthographic_size,
		"yaw": rad_to_deg(_target_yaw),
		"pitch": rad_to_deg(_target_pitch),
		"following": _following,
	}


func screen_ray(p_screen_position: Vector2) -> Dictionary:
	if camera == null or not camera.is_inside_tree():
		return {}
	return {
		"origin": camera.project_ray_origin(p_screen_position),
		"direction": camera.project_ray_normal(p_screen_position),
	}


func get_camera() -> Camera3D:
	return camera


func _process(delta: float) -> void:
	if camera == null:
		return

	if _following:
		_target_focus = _follow_target
	_clamp_target_focus()
	var pan_weight: float = 1.0 - exp(-maxf(pan_smoothing_rate, 0.0) * delta)
	var zoom_weight: float = 1.0 - exp(-maxf(zoom_smoothing_rate, 0.0) * delta)
	var orbit_weight: float = 1.0 - exp(-maxf(orbit_smoothing_rate, 0.0) * delta)
	if reduced_motion:
		pan_weight = 1.0
		zoom_weight = 1.0
		orbit_weight = 1.0

	_focus = _focus.lerp(_target_focus, pan_weight)
	camera.size = lerpf(camera.size, _target_orthographic_size, zoom_weight)
	_yaw = lerpf(_yaw, _target_yaw, orbit_weight)
	_pitch = lerpf(_pitch, _target_pitch, orbit_weight)
	_focus = _boundaries.clamp_3d(
		_focus,
		_get_view_margin(camera.size)
	)
	_update_camera_transform()


func _reset_orbit() -> void:
	_orbit_distance = maxf(camera_offset.length(), 0.001)
	var horizontal_distance: float = maxf(Vector2(camera_offset.x, camera_offset.z).length(), 0.001)
	_target_yaw = atan2(camera_offset.x, camera_offset.z)
	_target_pitch = clampf(
		atan2(camera_offset.y, horizontal_distance),
		deg_to_rad(minimum_pitch_degrees),
		deg_to_rad(maximum_pitch_degrees)
	)
	_yaw = _target_yaw
	_pitch = _target_pitch


func _clamp_target_focus() -> void:
	if _boundaries == null:
		_boundaries = WorldBoundariesScript.new(world_width, world_depth)
	_target_focus = _boundaries.clamp_3d(
		_target_focus,
		_get_view_margin(_target_orthographic_size)
	)


func _get_view_margin(p_orthographic_size: float) -> float:
	return maxf(p_orthographic_size, min_orthographic_size) * 0.18


func _update_camera_transform() -> void:
	position = _focus
	if camera == null:
		return

	var horizontal_distance: float = cos(_pitch) * _orbit_distance
	camera.position = Vector3(
		sin(_yaw) * horizontal_distance,
		sin(_pitch) * _orbit_distance,
		cos(_yaw) * horizontal_distance
	)
	if camera.is_inside_tree():
		camera.look_at(_focus, Vector3.UP)
