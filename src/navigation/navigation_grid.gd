class_name NavigationGrid
extends RefCounted

const WorldGridScript = preload("res://src/world/world_grid.gd")
const WaterTraversalProfileScript = preload("res://src/navigation/water_traversal_profile.gd")

const DIAGONAL_STEP_COST: float = 1.4142135623730951
const CARDINAL_NEIGHBOR_LIMIT: int = 4
const EIGHT_NEIGHBOR_LIMIT: int = 8
const INVALID_CELL: Vector2i = Vector2i(-1, -1)

const NEIGHBOR_OFFSETS: Array[Vector2i] = [
	Vector2i(0, -1),
	Vector2i(1, 0),
	Vector2i(0, 1),
	Vector2i(-1, 0),
	Vector2i(1, -1),
	Vector2i(1, 1),
	Vector2i(-1, 1),
	Vector2i(-1, -1),
]

enum BlockedReason {
	NONE,
	OUT_OF_BOUNDS,
	OCEAN_BLOCKED,
	SLOPE_TOO_STEEP,
	INSUFFICIENT_SWIMMING_CAPACITY,
	INVALID_TERRAIN,
	AT_DESTINATION,
	NO_DESTINATIONS,
	UNREACHABLE,
	FIELD_NOT_BUILT,
	INVALID_TARGET,
	SEARCH_LIMIT_REACHED,
	CACHE_STALE,
	START_BLOCKED,
	NO_DECREASING_NEIGHBOR,
	HABITAT_BLOCKED,
}

var world: WorldGridScript = null
var traversal_profile: WaterTraversalProfileScript = null
var use_diagonals: bool = true

func _init(
	p_world: WorldGridScript = null,
	p_profile: WaterTraversalProfileScript = null
) -> void:
	world = p_world
	traversal_profile = (
		p_profile
		if p_profile != null
		else WaterTraversalProfileScript.new(p_world)
	)
	traversal_profile.set_world(p_world)

func set_world(p_world: WorldGridScript) -> void:
	world = p_world
	traversal_profile.set_world(p_world)

func set_traversal_profile(
	p_profile: WaterTraversalProfileScript
) -> void:
	traversal_profile = (
		p_profile
		if p_profile != null
		else WaterTraversalProfileScript.new(world)
	)
	traversal_profile.set_world(world)

func is_in_bounds(p_grid_x: int, p_grid_y: int) -> bool:
	return world != null and world.in_bounds(p_grid_x, p_grid_y)

func is_traversable(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> bool:
	return (
		traversal_profile != null
		and traversal_profile.is_traversable(
			p_grid_x,
			p_grid_y,
			p_swimming_capacity
		)
	)

func get_blocked_reason(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> int:
	if traversal_profile == null:
		return BlockedReason.INVALID_TERRAIN
	var profile_reason: int = int(traversal_profile.get_blocked_reason(
		p_grid_x,
		p_grid_y,
		p_swimming_capacity
	))
	if profile_reason == WaterTraversalProfileScript.BlockedReason.HABITAT_BLOCKED:
		return BlockedReason.HABITAT_BLOCKED
	return profile_reason

func blocked_reason_name(p_reason: int) -> StringName:
	match p_reason:
		BlockedReason.NONE:
			return &"none"
		BlockedReason.OUT_OF_BOUNDS:
			return &"out_of_bounds"
		BlockedReason.OCEAN_BLOCKED:
			return &"ocean_blocked"
		BlockedReason.SLOPE_TOO_STEEP:
			return &"slope_too_steep"
		BlockedReason.INSUFFICIENT_SWIMMING_CAPACITY:
			return &"insufficient_swimming_capacity"
		BlockedReason.INVALID_TERRAIN:
			return &"invalid_terrain"
		BlockedReason.AT_DESTINATION:
			return &"at_destination"
		BlockedReason.NO_DESTINATIONS:
			return &"no_destinations"
		BlockedReason.UNREACHABLE:
			return &"unreachable"
		BlockedReason.FIELD_NOT_BUILT:
			return &"field_not_built"
		BlockedReason.INVALID_TARGET:
			return &"invalid_target"
		BlockedReason.SEARCH_LIMIT_REACHED:
			return &"search_limit_reached"
		BlockedReason.CACHE_STALE:
			return &"cache_stale"
		BlockedReason.START_BLOCKED:
			return &"start_blocked"
		BlockedReason.NO_DECREASING_NEIGHBOR:
			return &"no_decreasing_neighbor"
		BlockedReason.HABITAT_BLOCKED:
			return &"habitat_blocked"
		_:
			return &"unknown"

func movement_speed_factor(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> float:
	if traversal_profile == null:
		return 0.0
	return traversal_profile.movement_speed_factor(
		p_grid_x,
		p_grid_y,
		p_swimming_capacity
	)

func movement_energy_cost_factor(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> float:
	if traversal_profile == null:
		return INF
	return traversal_profile.movement_energy_cost_factor(
		p_grid_x,
		p_grid_y,
		p_swimming_capacity
	)

func get_movement_sample(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> Vector3:
	return (
		traversal_profile.get_movement_sample(
			p_grid_x,
			p_grid_y,
			p_swimming_capacity
		)
		if traversal_profile != null
		else Vector3(0.0, INF, float(BlockedReason.INVALID_TERRAIN))
	)

func movement_cost_factor(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> float:
	if traversal_profile == null:
		return INF
	return traversal_profile.movement_cost_factor(
		p_grid_x,
		p_grid_y,
		p_swimming_capacity
	)

func normalized_water_depth(p_grid_x: int, p_grid_y: int) -> float:
	if traversal_profile == null:
		return 0.0
	return traversal_profile.normalized_water_depth(p_grid_x, p_grid_y)

func minimum_swimming_capacity(
	p_grid_x: int,
	p_grid_y: int
) -> float:
	if traversal_profile == null:
		return 1.0
	return traversal_profile.minimum_swimming_capacity(p_grid_x, p_grid_y)

func is_drinkable_access(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> bool:
	return (
		traversal_profile != null
		and traversal_profile.is_drinkable_access(
			p_grid_x,
			p_grid_y,
			p_swimming_capacity
		)
	)

func find_water_access_cell(
	p_fresh_water_target: Vector2i,
	p_swimming_capacity: float = 0.0,
	p_max_radius: int = WaterTraversalProfileScript.DEFAULT_WATER_ACCESS_SEARCH_RADIUS
) -> Vector2i:
	if traversal_profile == null:
		return INVALID_CELL
	return traversal_profile.find_water_access_cell(
		p_fresh_water_target,
		p_swimming_capacity,
		p_max_radius
	)

func is_step_traversable(
	p_from: Vector2i,
	p_to: Vector2i,
	p_swimming_capacity: float = 0.0
) -> bool:
	if (
		not is_traversable(p_from.x, p_from.y, p_swimming_capacity)
		or not is_traversable(p_to.x, p_to.y, p_swimming_capacity)
	):
		return false

	var delta: Vector2i = p_to - p_from
	var x_distance: int = absi(delta.x)
	var y_distance: int = absi(delta.y)
	if (
		x_distance > 1
		or y_distance > 1
		or (x_distance == 0 and y_distance == 0)
	):
		return false
	if x_distance == 1 and y_distance == 1:
		if not use_diagonals:
			return false
		return (
			is_traversable(
				p_from.x + delta.x,
				p_from.y,
				p_swimming_capacity
			)
			and is_traversable(
				p_from.x,
				p_from.y + delta.y,
				p_swimming_capacity
			)
		)
	return true

func is_escape_step_traversable(
	p_from: Vector2i,
	p_to: Vector2i,
	p_swimming_capacity: float = 0.0
) -> bool:
	if not is_traversable(p_to.x, p_to.y, p_swimming_capacity):
		return false
	var delta: Vector2i = p_to - p_from
	var x_distance: int = absi(delta.x)
	var y_distance: int = absi(delta.y)
	if (
		x_distance > 1
		or y_distance > 1
		or (x_distance == 0 and y_distance == 0)
	):
		return false
	if x_distance == 1 and y_distance == 1:
		if not use_diagonals:
			return false
		return (
			is_traversable(
				p_from.x + delta.x,
				p_from.y,
				p_swimming_capacity
			)
			and is_traversable(
				p_from.x,
				p_from.y + delta.y,
				p_swimming_capacity
			)
		)
	return true

func movement_step_cost(
	p_from: Vector2i,
	p_to: Vector2i,
	p_swimming_capacity: float = 0.0
) -> float:
	if not is_step_traversable(
		p_from,
		p_to,
		p_swimming_capacity
	):
		return INF
	var delta: Vector2i = p_to - p_from
	var distance: float = (
		DIAGONAL_STEP_COST
		if delta.x != 0 and delta.y != 0
		else 1.0
	)
	return distance * movement_cost_factor(
		p_to.x,
		p_to.y,
		p_swimming_capacity
	)

func get_traversable_neighbors(
	p_cell: Vector2i,
	p_swimming_capacity: float = 0.0
) -> Array[Vector2i]:
	var neighbors: Array[Vector2i] = []
	for offset: Vector2i in NEIGHBOR_OFFSETS:
		if not use_diagonals and (offset.x != 0 and offset.y != 0):
			continue
		var candidate: Vector2i = p_cell + offset
		if is_step_traversable(
			p_cell,
			candidate,
			p_swimming_capacity
		):
			neighbors.append(candidate)
		if neighbors.size() >= neighbor_limit():
			break
	return neighbors

func neighbor_limit() -> int:
	return EIGHT_NEIGHBOR_LIMIT if use_diagonals else CARDINAL_NEIGHBOR_LIMIT

func find_first_blocked_reason(
	p_from: Vector2i,
	p_to: Vector2i,
	p_swimming_capacity: float = 0.0
) -> int:
	var source_reason: int = get_blocked_reason(
		p_from.x,
		p_from.y,
		p_swimming_capacity
	)
	if source_reason != BlockedReason.NONE:
		return source_reason
	var target_reason: int = get_blocked_reason(
		p_to.x,
		p_to.y,
		p_swimming_capacity
	)
	if target_reason != BlockedReason.NONE:
		return target_reason
	return BlockedReason.NONE

func compute_world_signature() -> int:
	if world == null:
		return 0

	var signature: int = 0x4E415649
	signature = _mix_signature(signature, world.width)
	signature = _mix_signature(signature, world.height)
	signature = _mix_signature(signature, world.resource_revision)
	for index in range(world.terrain.size()):
		signature = _mix_signature(
			signature,
			int(world.terrain[index])
		)
		signature = _mix_signature(
			signature,
			_quantize_world_float(world.height_field[index])
		)
		signature = _mix_signature(
			signature,
			_quantize_world_float(world.water[index])
		)
		signature = _mix_signature(
			signature,
			_quantize_world_float(world.slope[index])
		)
		signature = _mix_signature(
			signature,
			_quantize_world_float(world.food[index])
		)
		signature = _mix_signature(
			signature,
			_quantize_world_float(world.shelter_capacity[index])
		)
	return signature

func compute_navigation_signature() -> int:
	var profile_signature: int = (
		traversal_profile.configuration_signature()
		if traversal_profile != null
		else 0
	)
	return _mix_signature(
		compute_world_signature(),
		profile_signature
	)

func get_configuration_profile() -> Dictionary:
	var result: Dictionary = (
		traversal_profile.get_configuration_profile()
		if traversal_profile != null
		else {}
	)
	result["use_diagonals"] = use_diagonals
	result["neighbor_limit"] = neighbor_limit()
	return result

func _quantize_world_float(p_value: float) -> int:
	if not is_finite(p_value):
		return -0x7FFFFFFF
	return floori(p_value * 1000000.0)

func _mix_signature(p_signature: int, p_value: int) -> int:
	return (
		(p_signature ^ (p_value & 0x7FFFFFFF)) * 16777619
	) & 0x7FFFFFFFFFFFFFFF
