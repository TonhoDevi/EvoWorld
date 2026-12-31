class_name WaterTraversalProfile
extends RefCounted

const WorldGridScript = preload("res://src/world/world_grid.gd")

const WATER_DEPTH_NORMALIZATION: float = 100.0
const DEFAULT_SHALLOW_DEPTH_MAX: float = 0.35
const DEFAULT_SLOPE_BLOCK_THRESHOLD: float = WorldGridScript.MAX_WALKABLE_SLOPE
const DEFAULT_WADING_SPEED_FACTOR: float = 0.55
const DEFAULT_WADING_ENERGY_COST_FACTOR: float = 1.80
const DEFAULT_SWIMMING_SPEED_FACTOR: float = 0.70
const DEFAULT_SWIMMING_ENERGY_COST_FACTOR: float = 2.20
const DEFAULT_SLOPE_SPEED_PENALTY: float = 0.80
const DEFAULT_SLOPE_ENERGY_PENALTY: float = 1.25
const DEFAULT_WATER_ACCESS_SEARCH_RADIUS: int = 48
const OCEAN_IS_BLOCKED: bool = true
const FOOD_AVAILABILITY_THRESHOLD: float = 0.30
const TRAVERSAL_EPSILON: float = 0.0001
const INVALID_CELL: Vector2i = Vector2i(-1, -1)

enum BlockedReason {
	NONE,
	OUT_OF_BOUNDS,
	OCEAN_BLOCKED,
	SLOPE_TOO_STEEP,
	INSUFFICIENT_SWIMMING_CAPACITY,
	INVALID_TERRAIN,
	HABITAT_BLOCKED,
}

var world: WorldGridScript = null
var shallow_depth_max: float = DEFAULT_SHALLOW_DEPTH_MAX
var slope_block_threshold: float = DEFAULT_SLOPE_BLOCK_THRESHOLD
var wading_speed_factor: float = DEFAULT_WADING_SPEED_FACTOR
var wading_energy_cost_factor: float = DEFAULT_WADING_ENERGY_COST_FACTOR
var swimming_speed_factor: float = DEFAULT_SWIMMING_SPEED_FACTOR
var swimming_energy_cost_factor: float = DEFAULT_SWIMMING_ENERGY_COST_FACTOR
var slope_speed_penalty: float = DEFAULT_SLOPE_SPEED_PENALTY
var slope_energy_penalty: float = DEFAULT_SLOPE_ENERGY_PENALTY
var water_access_search_radius: int = DEFAULT_WATER_ACCESS_SEARCH_RADIUS

func _init(
	p_world: WorldGridScript = null,
	p_shallow_depth_max: float = DEFAULT_SHALLOW_DEPTH_MAX,
	p_slope_block_threshold: float = DEFAULT_SLOPE_BLOCK_THRESHOLD,
	p_wading_speed_factor: float = DEFAULT_WADING_SPEED_FACTOR,
	p_wading_energy_cost_factor: float = DEFAULT_WADING_ENERGY_COST_FACTOR
) -> void:
	world = p_world
	configure(
		p_shallow_depth_max,
		p_slope_block_threshold,
		p_wading_speed_factor,
		p_wading_energy_cost_factor
	)

func set_world(p_world: WorldGridScript) -> void:
	world = p_world

func configure(
	p_shallow_depth_max: float = DEFAULT_SHALLOW_DEPTH_MAX,
	p_slope_block_threshold: float = DEFAULT_SLOPE_BLOCK_THRESHOLD,
	p_wading_speed_factor: float = DEFAULT_WADING_SPEED_FACTOR,
	p_wading_energy_cost_factor: float = DEFAULT_WADING_ENERGY_COST_FACTOR
) -> void:
	shallow_depth_max = _finite_clamp(
		p_shallow_depth_max,
		0.0,
		1.0,
		DEFAULT_SHALLOW_DEPTH_MAX
	)
	slope_block_threshold = maxf(
		_finite_value(
			p_slope_block_threshold,
			DEFAULT_SLOPE_BLOCK_THRESHOLD
		),
		0.0001
	)
	wading_speed_factor = _finite_clamp(
		p_wading_speed_factor,
		0.05,
		1.0,
		DEFAULT_WADING_SPEED_FACTOR
	)
	wading_energy_cost_factor = maxf(
		_finite_value(
			p_wading_energy_cost_factor,
			DEFAULT_WADING_ENERGY_COST_FACTOR
		),
		1.0
	)

func is_traversable(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> bool:
	return get_blocked_reason(
		p_grid_x,
		p_grid_y,
		p_swimming_capacity
	) == BlockedReason.NONE

func get_blocked_reason(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> BlockedReason:
	if world == null or not world.in_bounds(p_grid_x, p_grid_y):
		return BlockedReason.OUT_OF_BOUNDS

	var index: int = world.index_at(p_grid_x, p_grid_y)
	if world.is_habitat_blocked(index):
		return BlockedReason.HABITAT_BLOCKED
	var terrain_type: int = world.get_terrain(index)
	if terrain_type == WorldGridScript.TerrainType.OCEAN and OCEAN_IS_BLOCKED:
		return BlockedReason.OCEAN_BLOCKED

	var cell_slope: float = world.get_slope(index)
	if not is_finite(cell_slope):
		return BlockedReason.INVALID_TERRAIN
	if cell_slope >= slope_block_threshold - TRAVERSAL_EPSILON:
		return BlockedReason.SLOPE_TOO_STEEP

	if terrain_type == WorldGridScript.TerrainType.FRESH_WATER:
		var depth: float = normalized_water_depth(p_grid_x, p_grid_y)
		if depth <= shallow_depth_max + TRAVERSAL_EPSILON:
			return BlockedReason.NONE
		var capacity: float = _finite_clamp(
			p_swimming_capacity,
			0.0,
			1.0,
			0.0
		)
		if capacity + TRAVERSAL_EPSILON < depth:
			return BlockedReason.INSUFFICIENT_SWIMMING_CAPACITY
	return BlockedReason.NONE

func blocked_reason_name(p_reason: BlockedReason) -> StringName:
	match p_reason:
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
		BlockedReason.HABITAT_BLOCKED:
			return &"habitat_blocked"
		_:
			return &"none"

func normalized_water_depth(p_grid_x: int, p_grid_y: int) -> float:
	if world == null or not world.in_bounds(p_grid_x, p_grid_y):
		return 0.0
	var depth: float = world.get_water(
		world.index_at(p_grid_x, p_grid_y)
	) / WATER_DEPTH_NORMALIZATION
	return clampf(depth, 0.0, 1.0) if is_finite(depth) else 0.0

func minimum_swimming_capacity(p_grid_x: int, p_grid_y: int) -> float:
	if world == null or not world.in_bounds(p_grid_x, p_grid_y):
		return 1.0
	var terrain_type: int = world.get_terrain_at(p_grid_x, p_grid_y)
	if terrain_type == WorldGridScript.TerrainType.OCEAN:
		return 1.0
	if terrain_type != WorldGridScript.TerrainType.FRESH_WATER:
		return 0.0
	var depth: float = normalized_water_depth(p_grid_x, p_grid_y)
	return 0.0 if depth <= shallow_depth_max + TRAVERSAL_EPSILON else depth

func movement_speed_factor(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> float:
	if not is_traversable(p_grid_x, p_grid_y, p_swimming_capacity):
		return 0.0

	var base_factor: float = 1.0
	if world.get_terrain_at(
		p_grid_x,
		p_grid_y
	) == WorldGridScript.TerrainType.FRESH_WATER:
		var depth: float = normalized_water_depth(p_grid_x, p_grid_y)
		base_factor = (
			wading_speed_factor
			if depth <= shallow_depth_max + TRAVERSAL_EPSILON
			else swimming_speed_factor
		)

	var slope_ratio: float = 0.0
	if world != null and world.in_bounds(p_grid_x, p_grid_y):
		slope_ratio = clampf(
			world.get_slope(world.index_at(p_grid_x, p_grid_y))
			/ maxf(slope_block_threshold, 0.0001),
			0.0,
			1.0
		)
	return maxf(
		base_factor / (1.0 + slope_speed_penalty * slope_ratio),
		0.01
	)

func movement_energy_cost_factor(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> float:
	if not is_traversable(p_grid_x, p_grid_y, p_swimming_capacity):
		return INF

	var base_factor: float = 1.0
	if world.get_terrain_at(
		p_grid_x,
		p_grid_y
	) == WorldGridScript.TerrainType.FRESH_WATER:
		var depth: float = normalized_water_depth(p_grid_x, p_grid_y)
		base_factor = (
			wading_energy_cost_factor
			if depth <= shallow_depth_max + TRAVERSAL_EPSILON
			else swimming_energy_cost_factor
		)

	var slope_ratio: float = 0.0
	if world != null and world.in_bounds(p_grid_x, p_grid_y):
		slope_ratio = clampf(
			world.get_slope(world.index_at(p_grid_x, p_grid_y))
			/ maxf(slope_block_threshold, 0.0001),
			0.0,
			1.0
		)
	return base_factor * (1.0 + slope_energy_penalty * slope_ratio)

func get_movement_sample(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> Vector3:
	var blocked_reason: BlockedReason = get_blocked_reason(
		p_grid_x,
		p_grid_y,
		p_swimming_capacity
	)
	if blocked_reason != BlockedReason.NONE:
		return Vector3(0.0, INF, float(blocked_reason))

	var slope_ratio: float = clampf(
		world.get_slope(world.index_at(p_grid_x, p_grid_y))
		/ maxf(slope_block_threshold, 0.0001),
		0.0,
		1.0
	)
	var speed_factor: float = 1.0
	var energy_factor: float = 1.0
	if (
		world.get_terrain_at(p_grid_x, p_grid_y)
		== WorldGridScript.TerrainType.FRESH_WATER
	):
		var depth: float = normalized_water_depth(p_grid_x, p_grid_y)
		speed_factor = (
			wading_speed_factor
			if depth <= shallow_depth_max + TRAVERSAL_EPSILON
			else swimming_speed_factor
		)
		energy_factor = (
			wading_energy_cost_factor
			if depth <= shallow_depth_max + TRAVERSAL_EPSILON
			else swimming_energy_cost_factor
		)
	return Vector3(
		maxf(
			speed_factor
			/ (1.0 + slope_speed_penalty * slope_ratio),
			0.01
		),
		energy_factor
		* (1.0 + slope_energy_penalty * slope_ratio),
		float(BlockedReason.NONE)
	)

func movement_cost_factor(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> float:
	var speed: float = movement_speed_factor(
		p_grid_x,
		p_grid_y,
		p_swimming_capacity
	)
	if speed <= 0.0:
		return INF
	return movement_energy_cost_factor(
		p_grid_x,
		p_grid_y,
		p_swimming_capacity
	) / speed

func is_drinkable_access(
	p_grid_x: int,
	p_grid_y: int,
	p_swimming_capacity: float = 0.0
) -> bool:
	if not is_traversable(p_grid_x, p_grid_y, p_swimming_capacity):
		return false
	var terrain_type: int = world.get_terrain_at(p_grid_x, p_grid_y)
	if terrain_type == WorldGridScript.TerrainType.FRESH_WATER:
		return (
			normalized_water_depth(p_grid_x, p_grid_y)
			<= shallow_depth_max + TRAVERSAL_EPSILON
		)
	return _has_fresh_water_neighbor(p_grid_x, p_grid_y)

func find_water_access_cell(
	p_fresh_water_target: Vector2i,
	p_swimming_capacity: float = 0.0,
	p_max_radius: int = DEFAULT_WATER_ACCESS_SEARCH_RADIUS
) -> Vector2i:
	if (
		world == null
		or not world.in_bounds(
			p_fresh_water_target.x,
			p_fresh_water_target.y
		)
		or world.get_terrain_at(
			p_fresh_water_target.x,
			p_fresh_water_target.y
		) != WorldGridScript.TerrainType.FRESH_WATER
	):
		return INVALID_CELL

	var bounded_radius: int = mini(
		maxi(p_max_radius, 0),
		maxi(world.width, world.height)
	)
	for radius in range(bounded_radius + 1):
		var best: Vector2i = INVALID_CELL
		var min_x: int = maxi(p_fresh_water_target.x - radius, 0)
		var max_x: int = mini(p_fresh_water_target.x + radius, world.width - 1)
		var min_y: int = maxi(p_fresh_water_target.y - radius, 0)
		var max_y: int = mini(p_fresh_water_target.y + radius, world.height - 1)
		for y in range(min_y, max_y + 1):
			for x in range(min_x, max_x + 1):
				var candidate: Vector2i = Vector2i(x, y)
				var dx: int = candidate.x - p_fresh_water_target.x
				var dy: int = candidate.y - p_fresh_water_target.y
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				if not is_drinkable_access(
					candidate.x,
					candidate.y,
					p_swimming_capacity
				):
					continue
				if _access_before(candidate, best, p_fresh_water_target):
					best = candidate
		if best != INVALID_CELL:
			return best
	return INVALID_CELL

func get_configuration_profile() -> Dictionary:
	return {
		"shallow_depth_max": shallow_depth_max,
		"slope_block_threshold": slope_block_threshold,
		"wading_speed_factor": wading_speed_factor,
		"wading_energy_cost_factor": wading_energy_cost_factor,
		"swimming_speed_factor": swimming_speed_factor,
		"swimming_energy_cost_factor": swimming_energy_cost_factor,
		"slope_speed_penalty": slope_speed_penalty,
		"slope_energy_penalty": slope_energy_penalty,
		"ocean_is_blocked": OCEAN_IS_BLOCKED,
		"water_access_search_radius": water_access_search_radius,
	}

func configuration_signature() -> int:
	var signature: int = 0x3456789
	signature = _mix_signature(
		signature,
		floori(shallow_depth_max * 1000000.0)
	)
	signature = _mix_signature(
		signature,
		floori(slope_block_threshold * 1000000.0)
	)
	signature = _mix_signature(
		signature,
		floori(wading_speed_factor * 1000000.0)
	)
	signature = _mix_signature(
		signature,
		floori(wading_energy_cost_factor * 1000000.0)
	)
	signature = _mix_signature(
		signature,
		floori(swimming_speed_factor * 1000000.0)
	)
	signature = _mix_signature(
		signature,
		floori(swimming_energy_cost_factor * 1000000.0)
	)
	return signature

func _has_fresh_water_neighbor(p_grid_x: int, p_grid_y: int) -> bool:
	if world == null:
		return false
	for y_offset in range(-1, 2):
		for x_offset in range(-1, 2):
			if x_offset == 0 and y_offset == 0:
				continue
			var x: int = p_grid_x + x_offset
			var y: int = p_grid_y + y_offset
			if not world.in_bounds(x, y):
				continue
			if (
				world.get_terrain_at(x, y)
				== WorldGridScript.TerrainType.FRESH_WATER
			):
				return true
	return false

func _access_before(
	p_candidate: Vector2i,
	p_best: Vector2i,
	p_target: Vector2i
) -> bool:
	if p_best == INVALID_CELL:
		return true
	var candidate_delta: Vector2i = p_candidate - p_target
	var best_delta: Vector2i = p_best - p_target
	var candidate_distance_squared: int = (
		candidate_delta.x * candidate_delta.x
		+ candidate_delta.y * candidate_delta.y
	)
	var best_distance_squared: int = (
		best_delta.x * best_delta.x
		+ best_delta.y * best_delta.y
	)
	if candidate_distance_squared != best_distance_squared:
		return candidate_distance_squared < best_distance_squared
	if p_candidate.y != p_best.y:
		return p_candidate.y < p_best.y
	return p_candidate.x < p_best.x

func _finite_clamp(
	p_value: float,
	p_minimum: float,
	p_maximum: float,
	p_fallback: float
) -> float:
	return clampf(
		p_value if is_finite(p_value) else p_fallback,
		p_minimum,
		p_maximum
	)

func _finite_value(p_value: float, p_fallback: float) -> float:
	return p_value if is_finite(p_value) else p_fallback

func _mix_signature(p_signature: int, p_value: int) -> int:
	return (
		(p_signature ^ (p_value & 0x7FFFFFFF)) * 16777619
	) & 0x7FFFFFFFFFFFFFFF
