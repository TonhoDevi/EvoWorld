class_name SensorSystem
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")
const NavigationGridScript = preload("res://src/navigation/navigation_grid.gd")
const RESOURCE_BUCKET_SIZE: float = 4.0
const RESOURCE_CACHE_RADIUS: float = 20.0
const RESOURCE_REFRESH_INTERVAL_STEPS: int = 10
const CACHE_STATE_SCHEMA: int = 2

var _world_width: int = 0
var _world_height: int = 0
var _bucket_columns: int = 1
var _bucket_rows: int = 1
var _bucket_count: int = 1
var _food_buckets: Array[PackedVector2Array] = []
var _water_buckets: Array[PackedVector2Array] = []
var _shelter_buckets: Array[PackedVector2Array] = []
var _food_by_bucket: PackedVector2Array = PackedVector2Array()
var _water_by_bucket: PackedVector2Array = PackedVector2Array()
var _shelter_by_bucket: PackedVector2Array = PackedVector2Array()
var _target_work_queue: PackedInt32Array = PackedInt32Array()
var _target_in_queue: PackedByteArray = PackedByteArray()
var _target_distance_squared: PackedFloat32Array = PackedFloat32Array()
var _cached_world: WorldGridScript = null
var _cached_revision: int = -1
var _refresh_step_count: int = 0
var _refresh_calls: int = 0
var _unchanged_refreshes: int = 0
var _deferred_refreshes: int = 0
var _rebuild_count: int = 0
var _navigation_grid: NavigationGridScript = null
# Alcance relativo da Forma de vida; 1.0 não altera o raio base do genoma.
var perception_scale: float = 1.0

func invalidate() -> void:
	_cached_revision = -1
	_refresh_step_count = RESOURCE_REFRESH_INTERVAL_STEPS

func set_navigation_grid(p_navigation_grid: NavigationGridScript) -> void:
	_navigation_grid = p_navigation_grid
	invalidate()

func is_invalidated() -> bool:
	return _cached_revision < 0

func get_cache_profile() -> Dictionary:
	return {
		"refresh_calls": _refresh_calls,
		"unchanged_refreshes": _unchanged_refreshes,
		"deferred_refreshes": _deferred_refreshes,
		"rebuild_count": _rebuild_count,
		"food_targets": _food_by_bucket.size(),
		"water_targets": _water_by_bucket.size(),
		"shelter_targets": _shelter_by_bucket.size(),
	}

func capture_state() -> Dictionary:
	return {
		"schema": CACHE_STATE_SCHEMA,
		"ready": _cached_world != null and _cached_revision >= 0,
		"revision_lag": (
			maxi(_cached_world.resource_revision - _cached_revision, 0)
			if _cached_world != null and _cached_revision >= 0
			else 0
		),
		"world_width": _world_width,
		"world_height": _world_height,
		"refresh_step_count": _refresh_step_count,
		"refresh_calls": _refresh_calls,
		"unchanged_refreshes": _unchanged_refreshes,
		"deferred_refreshes": _deferred_refreshes,
		"rebuild_count": _rebuild_count,
		"food_targets": _capture_targets(_food_by_bucket),
		"water_targets": _capture_targets(_water_by_bucket),
		"shelter_targets": _capture_targets(_shelter_by_bucket),
	}

func restore_state(p_world: WorldGridScript, p_data: Dictionary) -> bool:
	if p_world == null or p_data.is_empty():
		invalidate()
		return false
	if int(p_data.get("schema", 0)) < CACHE_STATE_SCHEMA:
		invalidate()
		return true

	_ensure_resource_buckets(p_world)
	if not bool(p_data.get("ready", false)):
		_cached_world = null
		_cached_revision = -1
		_refresh_step_count = int(p_data.get("refresh_step_count", 0))
		_restore_cache_profile_counters(p_data)
		_food_by_bucket.fill(Vector2(-INF, -INF))
		_water_by_bucket.fill(Vector2(-INF, -INF))
		_shelter_by_bucket.fill(Vector2(-INF, -INF))
		return true

	var food_targets: Array = p_data.get("food_targets", [])
	var water_targets: Array = p_data.get("water_targets", [])
	var shelter_targets: Array = p_data.get("shelter_targets", [])
	if (
		food_targets.size() != _bucket_count
		or water_targets.size() != _bucket_count
		or shelter_targets.size() != _bucket_count
	):
		invalidate()
		return false

	_food_by_bucket = _restore_targets(_food_by_bucket, food_targets)
	_water_by_bucket = _restore_targets(_water_by_bucket, water_targets)
	_shelter_by_bucket = _restore_targets(_shelter_by_bucket, shelter_targets)
	_cached_world = p_world
	_cached_revision = maxi(
		p_world.resource_revision - maxi(
			int(p_data.get("revision_lag", 0)),
			0
		),
		0
	)
	_refresh_step_count = int(p_data.get("refresh_step_count", 0))
	_restore_cache_profile_counters(p_data)
	return true

func is_ready_for_world(p_world: WorldGridScript) -> bool:
	return (
		p_world != null
		and _cached_world == p_world
		and _food_by_bucket.size() == _bucket_count
		and _water_by_bucket.size() == _bucket_count
		and _shelter_by_bucket.size() == _bucket_count
	)

func refresh(p_world: WorldGridScript) -> void:
	if p_world == null:
		return
	_refresh_calls += 1
	_refresh_step_count += 1
	if (
		_cached_world == p_world
		and _cached_revision == p_world.resource_revision
	):
		_unchanged_refreshes += 1
		return
	if (
		_cached_world == p_world
		and _refresh_step_count < RESOURCE_REFRESH_INTERVAL_STEPS
	):
		_deferred_refreshes += 1
		return

	_ensure_resource_buckets(p_world)
	for bucket_index in range(_bucket_count):
		var food_bucket: PackedVector2Array = _food_buckets[bucket_index]
		food_bucket.clear()
		_food_buckets[bucket_index] = food_bucket
		var water_bucket: PackedVector2Array = _water_buckets[bucket_index]
		water_bucket.clear()
		_water_buckets[bucket_index] = water_bucket
		var shelter_bucket: PackedVector2Array = _shelter_buckets[bucket_index]
		shelter_bucket.clear()
		_shelter_buckets[bucket_index] = shelter_bucket

	for y in range(p_world.height):
		for x in range(p_world.width):
			var index: int = p_world.index_at(x, y)
			var terrain_type: int = p_world.get_terrain(index)
			if terrain_type == WorldGridScript.TerrainType.OCEAN:
				continue

			var candidate: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var bucket_index: int = _get_bucket_index(candidate)

			if terrain_type == WorldGridScript.TerrainType.FRESH_WATER:
				if (
					_navigation_grid == null
					or _navigation_grid.is_drinkable_access(x, y, 0.0)
				):
					var water_bucket: PackedVector2Array = _water_buckets[bucket_index]
					water_bucket.append(candidate)
					_water_buckets[bucket_index] = water_bucket
				continue

			if (
				_navigation_grid != null
				and _navigation_grid.is_drinkable_access(x, y, 0.0)
			):
				var water_bucket: PackedVector2Array = _water_buckets[bucket_index]
				water_bucket.append(candidate)
				_water_buckets[bucket_index] = water_bucket

			if p_world.get_food(index) > 0.3:
				var food_bucket: PackedVector2Array = _food_buckets[bucket_index]
				food_bucket.append(candidate)
				_food_buckets[bucket_index] = food_bucket

			if terrain_type == WorldGridScript.TerrainType.FOREST:
				var shelter_bucket: PackedVector2Array = _shelter_buckets[bucket_index]
				shelter_bucket.append(candidate)
				_shelter_buckets[bucket_index] = shelter_bucket
	_rebuild_bucket_targets()
	_cached_world = p_world
	_cached_revision = p_world.resource_revision
	_refresh_step_count = 0
	_rebuild_count += 1

func build_observations(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> PackedFloat32Array:
	refresh(p_world)
	var observations: PackedFloat32Array = PackedFloat32Array()
	observations.resize(16)
	build_observations_into(p_creature, p_world, observations)
	return observations

func build_observations_into(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript,
	p_observations: PackedFloat32Array
) -> void:
	if p_creature == null or p_world == null:
		return
	if p_observations.size() != 16:
		p_observations.resize(16)

	p_observations[0] = clampf(p_creature.energy / 100.0, 0.0, 1.0)
	p_observations[1] = clampf(p_creature.hunger / 100.0, 0.0, 1.0)
	p_observations[2] = clampf(p_creature.thirst / 100.0, 0.0, 1.0)
	p_observations[3] = clampf(p_creature.tiredness / 100.0, 0.0, 1.0)
	p_observations[4] = clampf(p_creature.mood, 0.0, 1.0)
	p_observations[5] = clampf(p_creature.anxiety, 0.0, 1.0)
	p_observations[6] = clampf(p_creature.disease_remaining / 60.0, 0.0, 1.0)
	p_observations[7] = clampf(p_creature.age / maxf(p_creature.genome.lifespan, 1.0), 0.0, 1.0)

	var radius: float = 12.0 * p_creature.genome.perception * perception_scale
	_write_cached_resource_sensors(
		p_observations,
		8,
		p_creature.position,
		radius,
		_food_by_bucket
	)
	_write_cached_resource_sensors(
		p_observations,
		11,
		p_creature.position,
		radius,
		_water_by_bucket
	)
	p_observations[14] = clampf(p_creature.shelter, 0.0, 1.0)
	p_observations[15] = 1.0 if p_creature.partner_id >= 0 else 0.0

func find_nearest_food(p_position: Vector2, p_radius: float) -> Vector2:
	return _find_nearest_cached(p_position, p_radius, _food_by_bucket)

func find_nearest_fresh_water(p_position: Vector2, p_radius: float) -> Vector2:
	return _find_nearest_cached(p_position, p_radius, _water_by_bucket)

func find_nearest_shelter(p_position: Vector2, p_radius: float) -> Vector2:
	return _find_nearest_cached(p_position, p_radius, _shelter_by_bucket)

func _ensure_resource_buckets(p_world: WorldGridScript) -> void:
	if p_world.width == _world_width and p_world.height == _world_height:
		return

	_world_width = p_world.width
	_world_height = p_world.height
	_bucket_columns = maxi(ceili(float(_world_width) / RESOURCE_BUCKET_SIZE), 1)
	_bucket_rows = maxi(ceili(float(_world_height) / RESOURCE_BUCKET_SIZE), 1)
	_bucket_count = _bucket_columns * _bucket_rows
	_food_buckets.resize(_bucket_count)
	_water_buckets.resize(_bucket_count)
	_shelter_buckets.resize(_bucket_count)
	for bucket_index in range(_bucket_count):
		_food_buckets[bucket_index] = PackedVector2Array()
		_water_buckets[bucket_index] = PackedVector2Array()
		_shelter_buckets[bucket_index] = PackedVector2Array()
	_food_by_bucket.resize(_bucket_count)
	_water_by_bucket.resize(_bucket_count)
	_shelter_by_bucket.resize(_bucket_count)
	_target_in_queue.resize(_bucket_count)
	_target_distance_squared.resize(_bucket_count)
	_food_by_bucket.fill(Vector2(-INF, -INF))
	_water_by_bucket.fill(Vector2(-INF, -INF))
	_shelter_by_bucket.fill(Vector2(-INF, -INF))

func _get_bucket_index(p_position: Vector2) -> int:
	var bucket_x: int = clampi(floori(p_position.x / RESOURCE_BUCKET_SIZE), 0, _bucket_columns - 1)
	var bucket_y: int = clampi(floori(p_position.y / RESOURCE_BUCKET_SIZE), 0, _bucket_rows - 1)
	return bucket_y * _bucket_columns + bucket_x

func _write_cached_resource_sensors(
	p_observations: PackedFloat32Array,
	p_output_offset: int,
	p_position: Vector2,
	p_radius: float,
	p_cached: PackedVector2Array
) -> void:
	var nearest: Vector2 = _find_nearest_cached(p_position, p_radius, p_cached)
	if nearest == Vector2(-INF, -INF):
		p_observations[p_output_offset] = 0.0
		p_observations[p_output_offset + 1] = 0.0
		p_observations[p_output_offset + 2] = 0.0
		return

	var delta: Vector2 = nearest - p_position
	var normalized: Vector2 = (delta / maxf(p_radius, 1.0)).limit_length(1.0)
	p_observations[p_output_offset] = clampf(normalized.x, -1.0, 1.0)
	p_observations[p_output_offset + 1] = clampf(normalized.y, -1.0, 1.0)
	p_observations[p_output_offset + 2] = clampf(
		1.0 - delta.length() / maxf(p_radius, 1.0),
		0.0,
		1.0
	)

func _find_nearest_cached(
	p_position: Vector2,
	p_radius: float,
	p_cached: PackedVector2Array
) -> Vector2:
	var bucket_index: int = _get_bucket_index(p_position)
	var candidate: Vector2 = p_cached[bucket_index]
	if candidate == Vector2(-INF, -INF):
		return Vector2(-INF, -INF)
	var delta: Vector2 = candidate - p_position
	var radius_squared: float = p_radius * p_radius
	if delta.length_squared() > radius_squared:
		return Vector2(-INF, -INF)
	return candidate

func _rebuild_bucket_targets() -> void:
	_food_by_bucket = _propagate_bucket_targets(_food_buckets, _food_by_bucket)
	_water_by_bucket = _propagate_bucket_targets(_water_buckets, _water_by_bucket)
	_shelter_by_bucket = _propagate_bucket_targets(_shelter_buckets, _shelter_by_bucket)

func _propagate_bucket_targets(
	p_buckets: Array[PackedVector2Array],
	p_targets: PackedVector2Array
) -> PackedVector2Array:
	p_targets.fill(Vector2(-INF, -INF))
	_target_distance_squared.fill(INF)
	_target_in_queue.fill(0)
	_target_work_queue.clear()

	var radius_squared: float = RESOURCE_CACHE_RADIUS * RESOURCE_CACHE_RADIUS
	for bucket_y in range(_bucket_rows):
		for bucket_x in range(_bucket_columns):
			var bucket_index: int = bucket_y * _bucket_columns + bucket_x
			var candidates: PackedVector2Array = p_buckets[bucket_index]
			if candidates.is_empty():
				continue
			var center: Vector2 = _get_bucket_center(bucket_index)
			var nearest: Vector2 = candidates[0]
			var nearest_distance_squared: float = nearest.distance_squared_to(center)
			for candidate_index in range(1, candidates.size()):
				var candidate: Vector2 = candidates[candidate_index]
				var distance_squared: float = candidate.distance_squared_to(center)
				if distance_squared < nearest_distance_squared:
					nearest = candidate
					nearest_distance_squared = distance_squared
			p_targets[bucket_index] = nearest
			_target_distance_squared[bucket_index] = nearest_distance_squared
			_target_in_queue[bucket_index] = 1
			_target_work_queue.append(bucket_index)

	var queue_index: int = 0
	while queue_index < _target_work_queue.size():
		var bucket_index: int = _target_work_queue[queue_index]
		queue_index += 1
		_target_in_queue[bucket_index] = 0
		var target: Vector2 = p_targets[bucket_index]
		if target == Vector2(-INF, -INF):
			continue

		var bucket_y: int = bucket_index / _bucket_columns
		var bucket_x: int = bucket_index % _bucket_columns
		var min_y: int = maxi(bucket_y - 1, 0)
		var max_y: int = mini(bucket_y + 1, _bucket_rows - 1)
		var min_x: int = maxi(bucket_x - 1, 0)
		var max_x: int = mini(bucket_x + 1, _bucket_columns - 1)
		for neighbor_y in range(min_y, max_y + 1):
			for neighbor_x in range(min_x, max_x + 1):
				var neighbor_index: int = neighbor_y * _bucket_columns + neighbor_x
				if neighbor_index == bucket_index:
					continue
				var neighbor_distance_squared: float = target.distance_squared_to(
					_get_bucket_center(neighbor_index)
				)
				if neighbor_distance_squared > radius_squared:
					continue
				if neighbor_distance_squared >= _target_distance_squared[neighbor_index]:
					continue
				p_targets[neighbor_index] = target
				_target_distance_squared[neighbor_index] = neighbor_distance_squared
				if _target_in_queue[neighbor_index] == 0:
					_target_in_queue[neighbor_index] = 1
					_target_work_queue.append(neighbor_index)
	return p_targets

func _get_bucket_center(p_bucket_index: int) -> Vector2:
	var bucket_x: int = p_bucket_index % _bucket_columns
	var bucket_y: int = p_bucket_index / _bucket_columns
	return Vector2(
		(float(bucket_x) + 0.5) * RESOURCE_BUCKET_SIZE,
		(float(bucket_y) + 0.5) * RESOURCE_BUCKET_SIZE
	)

func _capture_targets(p_targets: PackedVector2Array) -> Array:
	var result: Array = []
	for target: Vector2 in p_targets:
		if target == Vector2(-INF, -INF):
			result.append([])
		else:
			result.append([float(target.x), float(target.y)])
	return result

func _restore_targets(
	p_targets: PackedVector2Array,
	p_data: Array
) -> PackedVector2Array:
	var targets: PackedVector2Array = p_targets.duplicate()
	targets.resize(p_data.size())
	for i in range(p_data.size()):
		var raw_target: Variant = p_data[i]
		if typeof(raw_target) != TYPE_ARRAY:
			targets[i] = Vector2(-INF, -INF)
			continue
		var target: Array = raw_target
		if target.size() != 2:
			targets[i] = Vector2(-INF, -INF)
			continue
		targets[i] = Vector2(float(target[0]), float(target[1]))
	return targets

func _restore_cache_profile_counters(p_data: Dictionary) -> void:
	_refresh_calls = maxi(int(p_data.get("refresh_calls", 0)), 0)
	_unchanged_refreshes = maxi(int(p_data.get("unchanged_refreshes", 0)), 0)
	_deferred_refreshes = maxi(int(p_data.get("deferred_refreshes", 0)), 0)
	_rebuild_count = maxi(int(p_data.get("rebuild_count", 0)), 0)
