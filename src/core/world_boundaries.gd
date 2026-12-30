class_name WorldBoundaries
extends RefCounted

var world_width: float = 96.0
var world_depth: float = 96.0
var center: Vector3 = Vector3(48.0, 0.0, 48.0)


func _init(p_world_width: float = 96.0, p_world_depth: float = 96.0) -> void:
	world_width = maxf(p_world_width, 0.001)
	world_depth = maxf(p_world_depth, 0.001)
	center = Vector3(world_width * 0.5, 0.0, world_depth * 0.5)


func clamp_grid_position(p_position: Vector2, p_margin: float = 0.0) -> Vector2:
	return clamp_grid_position_with_margins(p_position, p_margin, p_margin)


func clamp_grid_position_with_margins(
	p_position: Vector2,
	p_margin_x: float,
	p_margin_z: float
) -> Vector2:
	var margin_x: float = clampf(maxf(p_margin_x, 0.0), 0.0, world_width * 0.5)
	var margin_z: float = clampf(maxf(p_margin_z, 0.0), 0.0, world_depth * 0.5)
	return Vector2(
		clampf(p_position.x, margin_x, world_width - margin_x),
		clampf(p_position.y, margin_z, world_depth - margin_z)
	)


func clamp_3d(p_position: Vector3, p_margin: float = 0.0) -> Vector3:
	return clamp_3d_with_margins(p_position, p_margin, p_margin)


func clamp_3d_with_margins(
	p_position: Vector3,
	p_margin_x: float,
	p_margin_z: float
) -> Vector3:
	var clamped: Vector2 = clamp_grid_position_with_margins(
		Vector2(p_position.x, p_position.z),
		p_margin_x,
		p_margin_z
	)
	return Vector3(
		clamped.x,
		p_position.y,
		clamped.y
	)


func contains_grid_position(p_position: Vector2) -> bool:
	return p_position.x >= 0.0 and p_position.x <= world_width and p_position.y >= 0.0 and p_position.y <= world_depth


func contains_3d(p_position: Vector3) -> bool:
	return p_position.x >= 0.0 and p_position.x <= world_width and p_position.z >= 0.0 and p_position.z <= world_depth


func grid_to_world(p_grid_position: Vector2, p_cell_size: float) -> Vector3:
	var cell_size: float = maxf(p_cell_size, 0.001)
	var grid_x: float = clampf(p_grid_position.x, 0.0, world_width / cell_size)
	var grid_z: float = clampf(p_grid_position.y, 0.0, world_depth / cell_size)
	return Vector3(grid_x * cell_size, 0.0, grid_z * cell_size)
