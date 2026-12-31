class_name NavigationFieldSystem
extends RefCounted

const WorldGridScript = preload("res://src/world/world_grid.gd")
const WaterTraversalProfileScript = preload("res://src/navigation/water_traversal_profile.gd")
const NavigationGridScript = preload("res://src/navigation/navigation_grid.gd")

const WATER: int = 0
const FOOD: int = 1
const SHELTER: int = 2
const DESTINATION_KIND_COUNT: int = 3
const MAX_SHARED_SWIMMING_BANDS: int = 16
const DEFAULT_TARGET_SEARCH_MULTIPLIER: int = 2
const AUXILIARY_CAPACITY_STEP: float = 0.25
const DISTANCE_EPSILON: float = 0.000001
const INVALID_CELL: Vector2i = Vector2i(-1, -1)

enum DestinationKind {
	WATER = 0,
	FOOD = 1,
	SHELTER = 2,
}

var world: WorldGridScript = null
var navigation_grid: NavigationGridScript = null

var _distance_fields: Dictionary = {}
var _auxiliary_distance_fields: Dictionary = {}
var _auxiliary_observed_revisions: Dictionary = {}
var _target_counts: Dictionary = {}
var _category_observed_revisions: Dictionary = {}
var _capacity_bands: Array[float] = [0.0]
var _dirty: bool = true
var _cached_world_revision: int = -1
var _cached_signature: int = 0
var _rebuild_count: int = 0
var _last_build_time_usec: int = 0
var _last_build_cells: int = 0
var _query_count: int = 0
var _queries_since_rebuild: int = 0
var _last_query_neighbor_visits: int = 0
var _max_query_neighbor_visits: int = 0
var _last_query_world_scan_delta: int = 0
var _world_full_scan_count: int = 0
var _last_target_search_expansions: int = 0
var _last_target_search_limit_reached: bool = false
var _heap_distances: Array[float] = []
var _heap_indices: PackedInt32Array = PackedInt32Array()
var _last_popped_distance: float = 0.0
var _base_capacity_band_only: bool = false
var _traversable_cache: PackedByteArray = PackedByteArray()
var _entry_cost_cache: PackedFloat32Array = PackedFloat32Array()

func _init(
	p_world: WorldGridScript = null,
	p_profile: WaterTraversalProfileScript = null
) -> void:
	world = p_world
	navigation_grid = NavigationGridScript.new(p_world, p_profile)
	_dirty = true

func set_world(p_world: WorldGridScript) -> void:
	world = p_world
	navigation_grid.set_world(p_world)
	invalidate()

func get_navigation_grid() -> NavigationGridScript:
	return navigation_grid

func get_traversal_profile() -> WaterTraversalProfileScript:
	return (
		navigation_grid.traversal_profile
		if navigation_grid != null
		else null
	)

func invalidate() -> void:
	_dirty = true
	_distance_fields.clear()
	_auxiliary_distance_fields.clear()
	_auxiliary_observed_revisions.clear()
	_target_counts.clear()
	_category_observed_revisions.clear()
	_cached_world_revision = -1
	_traversable_cache.clear()
	_entry_cost_cache.clear()

func set_base_capacity_band_only(p_enabled: bool = true) -> void:
	_base_capacity_band_only = p_enabled
	invalidate()

func is_invalidated() -> bool:
	return _dirty

func is_cache_signature_current() -> bool:
	if _dirty or world == null:
		return false
	return _cached_signature == _compute_navigation_signature()

func rebuild(p_destination_kind: int = -1) -> bool:
	if world == null or navigation_grid == null:
		_dirty = true
		return false

	var started_at: int = Time.get_ticks_usec()
	var all_categories: bool = (
		p_destination_kind < DestinationKind.WATER
		or p_destination_kind >= DESTINATION_KIND_COUNT
	)
	var categories: Array[int] = []
	if all_categories:
		categories = [
			DestinationKind.WATER,
			DestinationKind.FOOD,
			DestinationKind.SHELTER,
		]
	else:
		categories.append(p_destination_kind)
		if _dirty:
			_distance_fields.clear()
			_target_counts.clear()
			_category_observed_revisions.clear()

	_capacity_bands = _build_capacity_bands()
	_last_build_cells = 0
	for destination_kind: int in categories:
		var targets: PackedInt32Array = _collect_destination_targets(
			destination_kind
		)
		_target_counts[destination_kind] = targets.size()
		var fields: Array[PackedFloat64Array] = []
		for band_capacity: float in _capacity_bands:
			fields.append(
				_build_distance_field(
					targets,
					band_capacity,
					-1
				)
			)
			_last_build_cells += world.width * world.height
		_distance_fields[destination_kind] = fields
		_clear_auxiliary_category(destination_kind)
		_category_observed_revisions[destination_kind] = (
			_category_domain_revision(destination_kind)
		)

	_cached_signature = _compute_navigation_signature()
	_cached_world_revision = world.resource_revision
	_dirty = false
	_rebuild_count += 1
	_queries_since_rebuild = 0
	_last_query_neighbor_visits = 0
	_max_query_neighbor_visits = 0
	_last_build_time_usec = maxi(Time.get_ticks_usec() - started_at, 0)
	return true

func rebuild_category(p_destination_kind: int) -> bool:
	return rebuild(p_destination_kind)

func rebuild_if_stale(p_verify_signature: bool = false) -> bool:
	if world == null:
		_dirty = true
		return false
	if _dirty:
		return rebuild()
	if p_verify_signature and not is_cache_signature_current():
		return rebuild()
	var needs_rebuild: bool = false
	for destination_kind: int in [
		DestinationKind.WATER,
		DestinationKind.FOOD,
		DestinationKind.SHELTER,
	]:
		var observed_revision: int = int(
			_category_observed_revisions.get(destination_kind, -1)
		)
		if (
			observed_revision
			!= _category_domain_revision(destination_kind)
		):
			_category_observed_revisions[destination_kind] = (
				_category_domain_revision(destination_kind)
			)
			rebuild(destination_kind)
			needs_rebuild = true
	_cached_world_revision = world.resource_revision
	return true if not needs_rebuild else not _dirty

func has_field(p_destination_kind: int) -> bool:
	return _distance_fields.has(p_destination_kind)

func get_world_signature() -> int:
	_world_full_scan_count += 1
	return navigation_grid.compute_world_signature() if navigation_grid != null else 0

func get_navigation_signature() -> int:
	return _compute_navigation_signature()

func query_food_step(from: Vector2i, swimming: float) -> Dictionary:
	# A reachable zero-distance neighbour always wins, in the same order as the field.
	if world != null and navigation_grid.is_traversable(from.x, from.y, 0.0):
		_last_query_world_scan_delta = 0
		_last_query_neighbor_visits = 0
		if _is_destination_target(FOOD, from.x, from.y, world.index_at(from.x, from.y)):
			_register_query()
			return _result(from, Vector2i.ZERO, NavigationGridScript.BlockedReason.AT_DESTINATION, 0.0, false)
		for offset: Vector2i in NavigationGridScript.NEIGHBOR_OFFSETS:
			if not navigation_grid.use_diagonals and offset.x != 0 and offset.y != 0:
				continue
			_last_query_neighbor_visits += 1
			var cell := from + offset
			if not world.in_bounds(cell.x, cell.y):
				continue
			if not _is_destination_target(FOOD, cell.x, cell.y, world.index_at(cell.x, cell.y)):
				continue
			var cost: float = navigation_grid.movement_step_cost(from, cell, 0.0)
			if is_finite(cost):
				_register_query()
				_max_query_neighbor_visits = maxi(_max_query_neighbor_visits, _last_query_neighbor_visits)
				return _result(cell, offset, NavigationGridScript.BlockedReason.NONE, cost, false)
	return query_next_step(FOOD, from, swimming)

func query_next_step(
	p_destination_kind: int,
	p_from: Vector2i,
	p_swimming_capacity: float = 0.0
) -> Dictionary:
	var scan_count_before: int = _world_full_scan_count
	var ready: bool = _ensure_category_ready(p_destination_kind)
	_last_query_world_scan_delta = _world_full_scan_count - scan_count_before
	_register_query()
	_last_query_neighbor_visits = 0

	if not _is_destination_kind_valid(p_destination_kind):
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.NO_DESTINATIONS,
			INF
		)
	if not ready:
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.FIELD_NOT_BUILT,
			INF
		)
	if world == null or navigation_grid == null:
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.INVALID_TERRAIN,
			INF
		)

	var start_reason: int = navigation_grid.get_blocked_reason(
		p_from.x,
		p_from.y,
		p_swimming_capacity
	)
	if int(_target_counts.get(p_destination_kind, 0)) <= 0:
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.NO_DESTINATIONS,
			INF
		)

	var band_index: int = _capacity_band_index(p_swimming_capacity)
	var category_fields: Array = _distance_fields.get(
		p_destination_kind,
		[]
	) as Array
	if (
		category_fields.is_empty()
		or band_index < 0
		or band_index >= category_fields.size()
	):
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.FIELD_NOT_BUILT,
			INF
		)
	var distance_field: PackedFloat64Array = (
		category_fields[band_index] as PackedFloat64Array
	)
	if start_reason != NavigationGridScript.BlockedReason.NONE:
		return _query_escape_from_distance_field(
			p_from,
			p_swimming_capacity,
			distance_field,
			start_reason
		)
	var base_result: Dictionary = _query_from_distance_field(
		p_from,
		p_swimming_capacity,
		distance_field
	)
	if not bool(base_result.get("blocked", false)):
		return base_result
	var auxiliary_band: float = _auxiliary_capacity_band(
		p_swimming_capacity
	)
	if auxiliary_band <= 0.0:
		return base_result
	return _query_auxiliary_capacity_field(
		p_destination_kind,
		p_from,
		auxiliary_band,
		p_swimming_capacity,
		base_result
	)

func get_next_step(
	p_destination_kind: int,
	p_from: Vector2i,
	p_swimming_capacity: float = 0.0
) -> Dictionary:
	return query_next_step(
		p_destination_kind,
		p_from,
		p_swimming_capacity
	)

func query_next_direction(
	p_destination_kind: int,
	p_from: Vector2i,
	p_swimming_capacity: float = 0.0
) -> Vector2i:
	var result: Dictionary = query_next_step(
		p_destination_kind,
		p_from,
		p_swimming_capacity
	)
	return result.get("next_direction", Vector2i.ZERO) as Vector2i

func get_next_cell(
	p_destination_kind: int,
	p_from: Vector2i,
	p_swimming_capacity: float = 0.0
) -> Vector2i:
	var result: Dictionary = query_next_step(
		p_destination_kind,
		p_from,
		p_swimming_capacity
	)
	return result.get("next_cell", INVALID_CELL) as Vector2i

func get_distance(
	p_destination_kind: int,
	p_cell: Vector2i,
	p_swimming_capacity: float = 0.0
) -> float:
	if (
		not _ensure_category_ready(p_destination_kind)
		or world == null
		or not world.in_bounds(p_cell.x, p_cell.y)
	):
		return INF
	var category_fields: Array = _distance_fields.get(
		p_destination_kind,
		[]
	) as Array
	var band_index: int = _capacity_band_index(p_swimming_capacity)
	if (
		band_index < 0
		or band_index >= category_fields.size()
	):
		return INF
	var distance_field: PackedFloat64Array = (
		category_fields[band_index] as PackedFloat64Array
	)
	return distance_field[world.index_at(p_cell.x, p_cell.y)]

func query_next_step_to_target(
	p_from: Vector2i,
	p_target: Vector2i,
	p_swimming_capacity: float = 0.0,
	p_max_expansions: int = -1
) -> Dictionary:
	_register_query()
	_last_query_neighbor_visits = 0
	_last_query_world_scan_delta = 0
	_last_target_search_expansions = 0
	_last_target_search_limit_reached = false

	if world == null or navigation_grid == null:
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.INVALID_TERRAIN,
			INF
		)
	var start_reason: int = navigation_grid.get_blocked_reason(
		p_from.x,
		p_from.y,
		p_swimming_capacity
	)
	if start_reason != NavigationGridScript.BlockedReason.NONE:
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			start_reason,
			INF
		)
	if not world.in_bounds(p_target.x, p_target.y):
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.INVALID_TARGET,
			INF
		)

	var resolved_target: Vector2i = p_target
	if (
		world.get_terrain_at(p_target.x, p_target.y)
		== WorldGridScript.TerrainType.FRESH_WATER
	):
		resolved_target = navigation_grid.find_water_access_cell(
			p_target,
			p_swimming_capacity
		)
		if resolved_target == INVALID_CELL:
			return _result(
				INVALID_CELL,
				Vector2i.ZERO,
				NavigationGridScript.BlockedReason.UNREACHABLE,
				INF
			)

	if not navigation_grid.is_traversable(
		resolved_target.x,
		resolved_target.y,
		p_swimming_capacity
	):
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.INVALID_TARGET,
			INF
		)
	if p_from == resolved_target:
		return _result(
			p_from,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.AT_DESTINATION,
			0.0,
			false
		)

	var expansions: int = (
		p_max_expansions
		if p_max_expansions >= 0
		else (
			world.width
			* world.height
			* DEFAULT_TARGET_SEARCH_MULTIPLIER
		)
	)
	expansions = mini(
		maxi(expansions, 1),
		world.width * world.height * DEFAULT_TARGET_SEARCH_MULTIPLIER
	)
	var targets: PackedInt32Array = PackedInt32Array([
		world.index_at(resolved_target.x, resolved_target.y),
	])
	_last_query_world_scan_delta += 1
	var field: PackedFloat64Array = _build_distance_field(
		targets,
		p_swimming_capacity,
		expansions
	)
	var result: Dictionary = _query_from_distance_field(
		p_from,
		p_swimming_capacity,
		field
	)
	if (
		bool(result.get("blocked", false))
		and _last_target_search_limit_reached
	):
		result = _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.SEARCH_LIMIT_REACHED,
			INF
		)
	result["resolved_target"] = resolved_target
	result["target"] = p_target
	return result

func trace_path(
	p_destination_kind: int,
	p_from: Vector2i,
	p_swimming_capacity: float = 0.0,
	p_max_steps: int = -1
) -> Array[Vector2i]:
	var path: Array[Vector2i] = [p_from]
	var bounded_steps: int = (
		p_max_steps
		if p_max_steps >= 0
		else world.width * world.height
	) if world != null else 0
	var current: Vector2i = p_from
	for step_index in range(maxi(bounded_steps, 0)):
		var result: Dictionary = query_next_step(
			p_destination_kind,
			current,
			p_swimming_capacity
		)
		if bool(result.get("at_destination", false)):
			break
		if bool(result.get("blocked", true)):
			break
		var next_cell: Vector2i = (
			result.get("next_cell", INVALID_CELL) as Vector2i
		)
		if next_cell == INVALID_CELL or next_cell == current:
			break
		path.append(next_cell)
		current = next_cell
	return path

func reset_query_counters() -> void:
	_query_count = 0
	_queries_since_rebuild = 0
	_last_query_neighbor_visits = 0
	_max_query_neighbor_visits = 0
	_last_query_world_scan_delta = 0

func destination_kind_name(p_destination_kind: int) -> StringName:
	match p_destination_kind:
		DestinationKind.WATER:
			return &"water"
		DestinationKind.FOOD:
			return &"food"
		DestinationKind.SHELTER:
			return &"shelter"
		_:
			return &"invalid"

func get_capacity_bands() -> PackedFloat32Array:
	return PackedFloat32Array(_capacity_bands)

func get_cache_profile() -> Dictionary:
	var target_counts: Dictionary = {}
	for destination_kind: int in [
		DestinationKind.WATER,
		DestinationKind.FOOD,
		DestinationKind.SHELTER,
	]:
		target_counts[destination_kind_name(destination_kind)] = int(
			_target_counts.get(destination_kind, 0)
		)
	return {
		"build_time_usec": _last_build_time_usec,
		"build_time_ms": float(_last_build_time_usec) / 1000.0,
		"build_cells": _last_build_cells,
		"last_build_time_usec": _last_build_time_usec,
		"last_build_time_ms": float(_last_build_time_usec) / 1000.0,
		"last_build_cells": _last_build_cells,
		"rebuild_count": _rebuild_count,
		"last_query_count": _queries_since_rebuild,
		"queries_since_rebuild": _queries_since_rebuild,
		"query_count": _queries_since_rebuild,
		"total_query_count": _query_count,
		"last_query_neighbor_visits": _last_query_neighbor_visits,
		"max_query_neighbor_visits": _max_query_neighbor_visits,
		"last_query_world_scan_delta": _last_query_world_scan_delta,
		"world_full_scan_count": _world_full_scan_count,
		"capacity_band_count": _capacity_bands.size(),
		"base_capacity_band_only": _base_capacity_band_only,
		"capacity_bands": get_capacity_bands(),
		"cached_signature": _cached_signature,
		"cached_resource_revision": _cached_world_revision,
		"target_counts": target_counts,
		"fields_built": _distance_fields.size(),
		"auxiliary_fields_built": _auxiliary_distance_fields.size(),
	}

func get_last_query_neighbor_visits() -> int:
	return _last_query_neighbor_visits

func get_last_target_search_expansions() -> int:
	return _last_target_search_expansions

func _ensure_category_ready(p_destination_kind: int) -> bool:
	if world == null or navigation_grid == null:
		return false
	if not _is_destination_kind_valid(p_destination_kind):
		return false
	var category_is_missing: bool = not _distance_fields.has(
		p_destination_kind
	)
	var observed_revision: int = int(
		_category_observed_revisions.get(p_destination_kind, -1)
	)
	if (
		not _dirty
		and not category_is_missing
		and observed_revision
		== _category_domain_revision(p_destination_kind)
	):
		return true
	_category_observed_revisions[p_destination_kind] = (
		_category_domain_revision(p_destination_kind)
	)
	return rebuild(p_destination_kind)

func _collect_destination_targets(
	p_destination_kind: int
) -> PackedInt32Array:
	_world_full_scan_count += 1
	var targets: PackedInt32Array = PackedInt32Array()
	if world == null:
		return targets
	for y in range(world.height):
		for x in range(world.width):
			var index: int = world.index_at(x, y)
			if _is_destination_target(
				p_destination_kind,
				x,
				y,
				index
			):
				targets.append(index)
	return targets

func _is_destination_target(
	p_destination_kind: int,
	p_grid_x: int,
	p_grid_y: int,
	p_index: int
) -> bool:
	match p_destination_kind:
		DestinationKind.WATER:
			return navigation_grid.is_drinkable_access(
				p_grid_x,
				p_grid_y,
				0.0
			)
		DestinationKind.FOOD:
			return (
				world.get_food(p_index)
				> WaterTraversalProfileScript.FOOD_AVAILABILITY_THRESHOLD
				and navigation_grid.is_traversable(
					p_grid_x,
					p_grid_y,
					0.0
				)
			)
		DestinationKind.SHELTER:
			return (
				world.get_terrain(p_index)
				== WorldGridScript.TerrainType.FOREST
				and navigation_grid.is_traversable(
					p_grid_x,
					p_grid_y,
					0.0
				)
			)
		_:
			return false

func _build_capacity_bands() -> Array[float]:
	var required_capacities: Array[float] = [0.0]
	if _base_capacity_band_only:
		return required_capacities
	if world == null:
		return required_capacities
	for index in range(world.terrain.size()):
		if (
			world.get_terrain(index)
			!= WorldGridScript.TerrainType.FRESH_WATER
		):
			continue
		var x: int = index % world.width
		var y: int = index / world.width
		var required: float = navigation_grid.minimum_swimming_capacity(x, y)
		if required > WaterTraversalProfileScript.TRAVERSAL_EPSILON:
			required_capacities.append(required)

	required_capacities.sort()
	var distinct: Array[float] = []
	for required: float in required_capacities:
		if (
			distinct.is_empty()
			or absf(required - distinct[distinct.size() - 1])
			> WaterTraversalProfileScript.TRAVERSAL_EPSILON
		):
			distinct.append(clampf(required, 0.0, 1.0))
	if distinct.size() <= MAX_SHARED_SWIMMING_BANDS:
		return distinct

	var sampled: Array[float] = [0.0]
	for sample_index in range(1, MAX_SHARED_SWIMMING_BANDS):
		var source_position: int = roundi(
			float(sample_index)
			* float(distinct.size() - 1)
			/ float(MAX_SHARED_SWIMMING_BANDS - 1)
		)
		var sample: float = distinct[
			clampi(source_position, 0, distinct.size() - 1)
		]
		if (
			absf(sample - sampled[sampled.size() - 1])
			> WaterTraversalProfileScript.TRAVERSAL_EPSILON
		):
			sampled.append(sample)
	return sampled

func _build_distance_field(
	p_targets: PackedInt32Array,
	p_swimming_capacity: float,
	p_max_expansions: int
) -> PackedFloat64Array:
	var field: PackedFloat64Array = PackedFloat64Array()
	if world == null:
		return field
	field.resize(world.width * world.height)
	field.fill(INF)
	_heap_distances.clear()
	_heap_indices.clear()
	_rebuild_traversal_caches(p_swimming_capacity)

	for target_index: int in p_targets:
		if _traversable_cache[target_index] == 0:
			continue
		if field[target_index] == 0.0:
			continue
		field[target_index] = 0.0
		_heap_push(0.0, target_index)

	var expansions: int = 0
	_last_target_search_limit_reached = false
	_last_target_search_expansions = 0
	while not _heap_indices.is_empty():
		if p_max_expansions >= 0 and expansions >= p_max_expansions:
			_last_target_search_limit_reached = true
			break
		var current_index: int = _heap_pop()
		var current_distance: float = _last_popped_distance
		if absf(field[current_index] - current_distance) > DISTANCE_EPSILON:
			continue
		expansions += 1

		var current: Vector2i = Vector2i(
			current_index % world.width,
			current_index / world.width
		)
		for offset: Vector2i in NavigationGridScript.NEIGHBOR_OFFSETS:
			if (
				not navigation_grid.use_diagonals
				and offset.x != 0
				and offset.y != 0
			):
				continue
			var predecessor: Vector2i = current + offset
			if not _cached_step_traversable(predecessor, current):
				continue
			var predecessor_index: int = world.index_at(
				predecessor.x,
				predecessor.y
			)
			var step_cost: float = (
				NavigationGridScript.DIAGONAL_STEP_COST
				if offset.x != 0 and offset.y != 0
				else 1.0
			) * _entry_cost_cache[current_index]
			var proposed_distance: float = current_distance + step_cost
			if (
				is_finite(proposed_distance)
				and proposed_distance
				< field[predecessor_index] - DISTANCE_EPSILON
			):
				field[predecessor_index] = proposed_distance
				_heap_push(proposed_distance, predecessor_index)
	_last_target_search_expansions = expansions
	return field

func _rebuild_traversal_caches(p_swimming_capacity: float) -> void:
	var cell_count: int = world.width * world.height
	_traversable_cache.resize(cell_count)
	_entry_cost_cache.resize(cell_count)
	for index in range(cell_count):
		var x: int = index % world.width
		var y: int = index / world.width
		var traversable: bool = navigation_grid.is_traversable(
			x,
			y,
			p_swimming_capacity
		)
		_traversable_cache[index] = 1 if traversable else 0
		_entry_cost_cache[index] = (
			navigation_grid.movement_cost_factor(
				x,
				y,
				p_swimming_capacity
			)
			if traversable
			else INF
		)

func _cached_step_traversable(
	p_from: Vector2i,
	p_to: Vector2i
) -> bool:
	if (
		p_from == p_to
		or not world.in_bounds(p_from.x, p_from.y)
		or not world.in_bounds(p_to.x, p_to.y)
	):
		return false
	var from_index: int = world.index_at(p_from.x, p_from.y)
	var to_index: int = world.index_at(p_to.x, p_to.y)
	if (
		_traversable_cache[from_index] == 0
		or _traversable_cache[to_index] == 0
	):
		return false
	var delta: Vector2i = p_to - p_from
	var diagonal: bool = delta.x != 0 and delta.y != 0
	if not diagonal:
		return true
	return (
		_traversable_cache[
			world.index_at(p_from.x + delta.x, p_from.y)
		] != 0
		and _traversable_cache[
			world.index_at(p_from.x, p_from.y + delta.y)
		] != 0
	)

func _query_from_distance_field(
	p_from: Vector2i,
	p_swimming_capacity: float,
	p_distance_field: PackedFloat64Array
) -> Dictionary:
	if world == null:
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.INVALID_TERRAIN,
			INF
		)
	var from_index: int = world.index_at(p_from.x, p_from.y)
	if (
		from_index < 0
		or from_index >= p_distance_field.size()
	):
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.OUT_OF_BOUNDS,
			INF
		)

	var current_distance: float = p_distance_field[from_index]
	if not is_finite(current_distance):
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.UNREACHABLE,
			INF
		)
	if current_distance <= DISTANCE_EPSILON:
		return _result(
			p_from,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.AT_DESTINATION,
			0.0,
			false
		)

	var best_cell: Vector2i = INVALID_CELL
	var best_distance: float = INF
	for offset: Vector2i in NavigationGridScript.NEIGHBOR_OFFSETS:
		_last_query_neighbor_visits += 1
		if (
			not navigation_grid.use_diagonals
			and offset.x != 0
			and offset.y != 0
		):
			_last_query_neighbor_visits -= 1
			continue
		var candidate: Vector2i = p_from + offset
		if not navigation_grid.is_step_traversable(
			p_from,
			candidate,
			p_swimming_capacity
		):
			continue
		var candidate_index: int = world.index_at(
			candidate.x,
			candidate.y
		)
		var candidate_distance: float = p_distance_field[candidate_index]
		if (
			is_finite(candidate_distance)
			and candidate_distance < current_distance - DISTANCE_EPSILON
			and (
				candidate_distance
				< best_distance - DISTANCE_EPSILON
			)
		):
			best_cell = candidate
			best_distance = candidate_distance
	_max_query_neighbor_visits = maxi(
		_max_query_neighbor_visits,
		_last_query_neighbor_visits
	)

	if best_cell == INVALID_CELL:
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			NavigationGridScript.BlockedReason.NO_DECREASING_NEIGHBOR,
			current_distance
		)
	return _result(
		best_cell,
		best_cell - p_from,
		NavigationGridScript.BlockedReason.NONE,
		current_distance,
		false
	)

func _query_escape_from_distance_field(
	p_from: Vector2i,
	p_swimming_capacity: float,
	p_distance_field: PackedFloat64Array,
	p_blocked_reason: int
) -> Dictionary:
	var best_cell: Vector2i = INVALID_CELL
	var best_distance: float = INF
	for offset: Vector2i in NavigationGridScript.NEIGHBOR_OFFSETS:
		_last_query_neighbor_visits += 1
		var candidate: Vector2i = p_from + offset
		if not navigation_grid.is_escape_step_traversable(
			p_from,
			candidate,
			p_swimming_capacity
		):
			continue
		var candidate_index: int = world.index_at(
			candidate.x,
			candidate.y
		)
		var candidate_distance: float = p_distance_field[candidate_index]
		if (
			is_finite(candidate_distance)
			and candidate_distance
			< best_distance - DISTANCE_EPSILON
		):
			best_cell = candidate
			best_distance = candidate_distance
	_max_query_neighbor_visits = maxi(
		_max_query_neighbor_visits,
		_last_query_neighbor_visits
	)
	if best_cell == INVALID_CELL:
		return _result(
			INVALID_CELL,
			Vector2i.ZERO,
			p_blocked_reason,
			INF
		)
	return _result(
		best_cell,
		best_cell - p_from,
		NavigationGridScript.BlockedReason.NONE,
		best_distance,
		false
	)

func _query_auxiliary_capacity_field(
	p_destination_kind: int,
	p_from: Vector2i,
	p_capacity_band: float,
	p_swimming_capacity: float,
	p_fallback: Dictionary
) -> Dictionary:
	var key: String = _auxiliary_field_key(
		p_destination_kind,
		p_capacity_band
	)
	var category_revision: int = _category_domain_revision(
		p_destination_kind
	)
	var field: PackedFloat64Array = PackedFloat64Array()
	if (
		_auxiliary_distance_fields.has(key)
		and int(_auxiliary_observed_revisions.get(key, -1))
		== category_revision
	):
		field = _auxiliary_distance_fields[key] as PackedFloat64Array
	else:
		_clear_stale_auxiliary_category(
			p_destination_kind,
			category_revision
		)
		var targets: PackedInt32Array = _collect_destination_targets(
			p_destination_kind
		)
		field = _build_distance_field(
			targets,
			p_capacity_band,
			-1
		)
		_auxiliary_distance_fields[key] = field
		_auxiliary_observed_revisions[key] = category_revision
	var auxiliary_result: Dictionary = _query_from_distance_field(
		p_from,
		p_swimming_capacity,
		field
	)
	return (
		auxiliary_result
		if not bool(auxiliary_result.get("blocked", true))
		else p_fallback
	)

func _clear_auxiliary_category(p_destination_kind: int) -> void:
	var prefix: String = str(p_destination_kind) + ":"
	for key_value: Variant in _auxiliary_distance_fields.keys():
		var key: String = str(key_value)
		if key.begins_with(prefix):
			_auxiliary_distance_fields.erase(key)
			_auxiliary_observed_revisions.erase(key)

func _clear_stale_auxiliary_category(
	p_destination_kind: int,
	p_category_revision: int
) -> void:
	var prefix: String = str(p_destination_kind) + ":"
	for key_value: Variant in _auxiliary_distance_fields.keys():
		var key: String = str(key_value)
		if (
			key.begins_with(prefix)
			and int(_auxiliary_observed_revisions.get(key, -1))
				!= p_category_revision
		):
			_auxiliary_distance_fields.erase(key)
			_auxiliary_observed_revisions.erase(key)

func _auxiliary_capacity_band(p_capacity: float) -> float:
	var capacity: float = clampf(
		p_capacity if is_finite(p_capacity) else 0.0,
		0.0,
		1.0
	)
	return minf(
		floorf(
			capacity / AUXILIARY_CAPACITY_STEP
		) * AUXILIARY_CAPACITY_STEP,
		1.0
	)

func _auxiliary_field_key(
	p_destination_kind: int,
	p_capacity_band: float
) -> String:
	return (
		str(p_destination_kind)
		+ ":"
		+ str(roundi(p_capacity_band / AUXILIARY_CAPACITY_STEP))
	)

func _capacity_band_index(p_swimming_capacity: float) -> int:
	var capacity: float = clampf(
		p_swimming_capacity if is_finite(p_swimming_capacity) else 0.0,
		0.0,
		1.0
	)
	var band_index: int = 0
	for index in range(_capacity_bands.size()):
		if (
			_capacity_bands[index]
			<= capacity + WaterTraversalProfileScript.TRAVERSAL_EPSILON
		):
			band_index = index
		else:
			break
	return band_index

func _result(
	p_next_cell: Vector2i,
	p_next_direction: Vector2i,
	p_reason_id: int,
	p_distance: float,
	p_blocked: bool = true
) -> Dictionary:
	var at_destination: bool = (
		p_reason_id
		== NavigationGridScript.BlockedReason.AT_DESTINATION
	)
	return {
		"ok": not p_blocked,
		"blocked": p_blocked,
		"at_destination": at_destination,
		"next_cell": p_next_cell,
		"next_direction": p_next_direction,
		"next_direction_float": (
			Vector2.ZERO
			if p_next_direction == Vector2i.ZERO
			else Vector2(
				p_next_direction.x,
				p_next_direction.y
			).normalized()
		),
		"blocked_reason": navigation_grid.blocked_reason_name(p_reason_id)
		if navigation_grid != null
		else &"invalid_terrain",
		"blocked_reason_id": p_reason_id,
		"distance": p_distance,
		"neighbor_visits": _last_query_neighbor_visits,
	}

func _register_query() -> void:
	_query_count += 1
	_queries_since_rebuild += 1

func _is_destination_kind_valid(p_destination_kind: int) -> bool:
	return (
		p_destination_kind >= DestinationKind.WATER
		and p_destination_kind < DESTINATION_KIND_COUNT
	)

func _compute_navigation_signature() -> int:
	_world_full_scan_count += 1
	return (
		navigation_grid.compute_navigation_signature()
		if navigation_grid != null
		else 0
	)

func _category_domain_revision(p_destination_kind: int) -> int:
	var revision: int = _mix_category_signature(
		0x56455253,
		int(world.terrain_revision)
	)
	revision = _mix_category_signature(
		revision,
		int(world.water_revision)
	)
	match p_destination_kind:
		DestinationKind.FOOD:
			revision = _mix_category_signature(
				revision,
				int(world.food_revision)
			)
	return revision

func _mix_category_signature(p_signature: int, p_value: int) -> int:
	return (
		(p_signature ^ (p_value & 0x7FFFFFFF)) * 16777619
	) & 0x7FFFFFFFFFFFFFFF

func _heap_push(p_distance: float, p_index: int) -> void:
	_heap_distances.append(p_distance)
	_heap_indices.append(p_index)
	var child: int = _heap_indices.size() - 1
	while child > 0:
		var parent: int = (child - 1) / 2
		if not _heap_item_before(child, parent):
			break
		_heap_swap(child, parent)
		child = parent

func _heap_pop() -> int:
	var last_index: int = _heap_indices.size() - 1
	_last_popped_distance = _heap_distances[0]
	var result: int = int(_heap_indices[0])
	_heap_distances[0] = _heap_distances[last_index]
	_heap_indices[0] = _heap_indices[last_index]
	_heap_distances.remove_at(last_index)
	_heap_indices.remove_at(last_index)
	if _heap_indices.is_empty():
		return result

	var parent: int = 0
	while true:
		var left: int = parent * 2 + 1
		if left >= _heap_indices.size():
			break
		var right: int = left + 1
		var best: int = left
		if (
			right < _heap_indices.size()
			and _heap_item_before(right, left)
		):
			best = right
		if not _heap_item_before(best, parent):
			break
		_heap_swap(best, parent)
		parent = best
	return result

func _heap_item_before(p_left: int, p_right: int) -> bool:
	var left_distance: float = _heap_distances[p_left]
	var right_distance: float = _heap_distances[p_right]
	if absf(left_distance - right_distance) > DISTANCE_EPSILON:
		return left_distance < right_distance
	return int(_heap_indices[p_left]) < int(_heap_indices[p_right])

func _heap_swap(p_left: int, p_right: int) -> void:
	var distance: float = _heap_distances[p_left]
	_heap_distances[p_left] = _heap_distances[p_right]
	_heap_distances[p_right] = distance
	var index: int = int(_heap_indices[p_left])
	_heap_indices[p_left] = _heap_indices[p_right]
	_heap_indices[p_right] = index
