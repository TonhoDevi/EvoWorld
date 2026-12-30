class_name WorldView
extends Node2D

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const IsometricWorldViewScript = preload("res://src/rendering/isometric_world_view.gd")

var cell_size: float = 12.0
var _world: WorldGridScript = null
var _creatures: CreatureSystemScript = null
var _selected_id: int = -1
var daylight: float = 1.0
var _sub_viewport_container: SubViewportContainer = null
var _sub_viewport: SubViewport = null
var _world_view_3d: IsometricWorldViewScript = null

func _ready() -> void:
	_sub_viewport_container = SubViewportContainer.new()
	_sub_viewport_container.name = "World3DContainer"
	_sub_viewport_container.position = Vector2.ZERO
	_sub_viewport_container.stretch = true
	_sub_viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sub_viewport_container)

	_sub_viewport = SubViewport.new()
	_sub_viewport.name = "World3DViewport"
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_sub_viewport_container.add_child(_sub_viewport)

	_world_view_3d = IsometricWorldViewScript.new()
	_sub_viewport.add_child(_world_view_3d)

	_apply_world_size()
	if _world != null:
		_world_view_3d.set_world(_world, _creatures)
		_world_view_3d.set_selected_id(_selected_id)
		_world_view_3d.set_daylight(daylight)

func set_world(p_world: WorldGridScript, p_creatures: CreatureSystemScript) -> void:
	_world = p_world
	_creatures = p_creatures
	_apply_world_size()
	if _world_view_3d != null:
		_world_view_3d.set_world(p_world, p_creatures)

func set_selected_id(p_id: int) -> void:
	_selected_id = p_id
	if _world_view_3d != null:
		_world_view_3d.set_selected_id(p_id)

func set_daylight(p_daylight: float) -> void:
	daylight = clampf(p_daylight, 0.12, 1.0)
	if _world_view_3d != null:
		_world_view_3d.set_daylight(daylight)

@warning_ignore("native_method_override")
func make_canvas_position_local(p_screen_position: Vector2) -> Vector2:
	var fallback: Vector2 = get_global_transform_with_canvas().affine_inverse() * p_screen_position
	if _world_view_3d == null or _sub_viewport_container == null or _sub_viewport == null:
		return fallback

	var container_size: Vector2 = _sub_viewport_container.size
	if container_size.x <= 1.0 or container_size.y <= 1.0:
		return fallback

	var local_position: Vector2 = fallback
	if local_position.x < 0.0 or local_position.y < 0.0 or local_position.x > container_size.x or local_position.y > container_size.y:
		return fallback

	var viewport_size: Vector2 = Vector2(
		float(_sub_viewport.size.x),
		float(_sub_viewport.size.y)
	)
	var viewport_position: Vector2 = Vector2(
		local_position.x / container_size.x * viewport_size.x,
		local_position.y / container_size.y * viewport_size.y
	)

	var ground: Vector3 = _world_view_3d.screen_to_world_ground(viewport_position)
	var grid: Vector2i = _world_view_3d.world_to_grid(ground)
	if _world != null and not _world.in_bounds(grid.x, grid.y):
		return fallback
	return Vector2(float(grid.x) + 0.5, float(grid.y) + 0.5) * cell_size

func _apply_world_size() -> void:
	var width: int = 48
	var height: int = 48
	if _world != null:
		width = maxi(_world.width, 1)
		height = maxi(_world.height, 1)

	var viewport_size: Vector2i = Vector2i(
		ceili(float(width) * cell_size),
		ceili(float(height) * cell_size)
	)
	if _sub_viewport_container != null:
		_sub_viewport_container.size = Vector2(viewport_size)
	if _sub_viewport != null:
		_sub_viewport.size = viewport_size
