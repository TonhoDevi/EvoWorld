class_name CreatureSystem
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const GeneticsSystemScript = preload("res://src/evolution/genetics_system.gd")
const SensorSystemScript = preload("res://src/evolution/sensor_system.gd")
const NeuralControllerScript = preload("res://src/evolution/neural_controller.gd")

var creatures: Array[CreatureStateScript] = []
var next_id: int = 1
var max_population: int = 180
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _genetics: GeneticsSystemScript = null
var _sensor_system: SensorSystemScript = null
var _neural_controller: NeuralControllerScript = null
var _mutation_enabled: bool = true
var birth_count: int = 0
var death_count: int = 0
var food_obtained_total: float = 0.0
var _step_snapshot: Array[CreatureStateScript] = []
var _neural_snapshot: Array[CreatureStateScript] = []
var _living_snapshot: Array[CreatureStateScript] = []
var _creature_buckets: Array[Array] = []
var _bucket_world_width: int = 0
var _bucket_world_height: int = 0
var _bucket_columns: int = 1
var _bucket_rows: int = 1
var _bucket_count: int = 1
var _bucket_population_count: int = 0
var _creature_buckets_current: bool = false
var _dead_count_pending: int = -1
var _profile_partner_queries: int = 0
var _profile_partner_candidate_visits: int = 0
var _profile_reproduction_queries: int = 0
var _profile_reproduction_candidate_visits: int = 0
var profiling_enabled: bool = false
var last_step_profile: Dictionary = {}
const CREATURE_BUCKET_SIZE: float = 4.0
const NEURAL_UPDATE_STRIDE: int = 6

signal creature_born
signal creature_died

func _init(p_seed: int = 1, p_initial_population: int = 45, p_max_population: int = 180) -> void:
	_rng.seed = p_seed
	max_population = maxi(p_max_population, 1)
	next_id = 1
	_genetics = GeneticsSystemScript.new(p_seed, 0.10, 0.20)
	_sensor_system = SensorSystemScript.new()
	_neural_controller = NeuralControllerScript.new()
	for i in range(maxi(p_initial_population, 0)):
		_spawn_initial_creature()

func set_mutation_enabled(p_enabled: bool) -> void:
	_mutation_enabled = p_enabled

func set_profiling_enabled(p_enabled: bool) -> void:
	profiling_enabled = p_enabled
	last_step_profile.clear()

func invalidate_sensor_index() -> void:
	_sensor_system.invalidate()

func get_sensor_cache_profile() -> Dictionary:
	return _sensor_system.get_cache_profile()

func _spawn_initial_creature() -> CreatureStateScript:
	return spawn_creature(Vector2.ZERO, 0, null)

func spawn_creature(p_position: Vector2, p_generation: int, p_genome: GenomeScript) -> CreatureStateScript:
	if creatures.size() >= max_population:
		return null

	var position: Vector2 = p_position
	if position == Vector2.ZERO:
		position = Vector2(
			_rng.randf_range(2.0, 45.0),
			_rng.randf_range(2.0, 45.0)
		)

	var genome: GenomeScript
	if p_genome == null:
		genome = GenomeScript.new(_rng, true)
	else:
		genome = p_genome.clone()

	var creature: CreatureStateScript = CreatureStateScript.new(next_id, position, genome, p_generation)
	creature.wander_angle = _rng.randf_range(-PI, PI)
	creature.energy = _rng.randf_range(70.0, 100.0)
	creature.thirst = _rng.randf_range(0.0, 25.0)
	creature.hunger = _rng.randf_range(5.0, 20.0)
	creature.tiredness = _rng.randf_range(5.0, 25.0)
	creature.mood = _rng.randf_range(0.65, 0.90)
	creature.anxiety = _rng.randf_range(0.05, 0.20)
	creature.body_temperature = 22.0
	creature.health = _rng.randf_range(0.85, 1.0)
	creature.shelter = 0.0
	creatures.append(creature)
	if _creature_buckets_current:
		var bucket_index: int = _get_creature_bucket_index(creature.position)
		var bucket: Array = _creature_buckets[bucket_index]
		bucket.append(creature)
		creature.spatial_bucket_index = bucket_index
		_bucket_population_count += 1
	next_id += 1
	return creature

func spawn_initial_population(p_world: WorldGrid, p_count: int) -> void:
	if p_world == null:
		return

	creatures.clear()
	next_id = 1
	_creature_buckets_current = false
	_bucket_population_count = 0
	_dead_count_pending = -1
	for i in range(maxi(p_count, 0)):
		var position: Vector2 = _find_spawn_position(p_world)
		spawn_creature(position, 0, null)

func _find_spawn_position(p_world: WorldGrid) -> Vector2:
	for attempt in range(100):
		var position: Vector2 = Vector2(
			_rng.randf_range(1.0, float(p_world.width - 2)),
			_rng.randf_range(1.0, float(p_world.height - 2))
		)
		var index: int = p_world.get_index_at_position(position)
		if index >= 0 and p_world.is_walkable_at_position(position) and p_world.get_terrain(index) != WorldGrid.TerrainType.BEACH:
			return position
	return Vector2(float(p_world.width) * 0.5, float(p_world.height) * 0.5)

func step(p_world: WorldGrid, delta: float) -> void:
	_step_internal(p_world, delta, 0, 1)

func step_batch(
	p_world: WorldGrid,
	delta: float,
	p_batch_index: int,
	p_batch_count: int
) -> void:
	_step_internal(
		p_world,
		delta,
		clampi(p_batch_index, 0, maxi(p_batch_count - 1, 0)),
		maxi(p_batch_count, 1)
	)

func _step_internal(
	p_world: WorldGrid,
	delta: float,
	p_batch_index: int,
	p_batch_count: int
) -> void:
	if p_world == null:
		return

	var step_started_usec: int = Time.get_ticks_usec() if profiling_enabled else 0
	var resource_index_usec: int = 0
	var bucket_rebuild_usec: int = 0
	var physiology_usec: int = 0
	var disease_usec: int = 0
	var observation_usec: int = 0
	var neural_usec: int = 0
	var target_query_usec: int = 0
	var movement_reproduction_usec: int = 0
	var effective_delta: float = maxf(delta, 0.0)
	var checkpoint: int = 0
	var spatial_index_rebuilt: bool = false
	_profile_partner_queries = 0
	_profile_partner_candidate_visits = 0
	_profile_reproduction_queries = 0
	_profile_reproduction_candidate_visits = 0

	if _creature_buckets_current:
		var index_population_changed: bool = _bucket_population_count != creatures.size()
		var world_size_changed: bool = (
			_bucket_world_width != p_world.width
			or _bucket_world_height != p_world.height
		)
		var restored_creatures: bool = (
			not creatures.is_empty()
			and creatures[0].spatial_bucket_index < 0
		)
		if index_population_changed or world_size_changed or restored_creatures:
			_creature_buckets_current = false
			_dead_count_pending = -1
			_sensor_system.invalidate()

	var sensor_refresh_batch: int = 1 if p_batch_count > 1 else 0
	var refresh_sensor_cache: bool = (
		not _sensor_system.is_ready_for_world(p_world)
		or _sensor_system.is_invalidated()
		or p_batch_index == sensor_refresh_batch
	)
	if refresh_sensor_cache:
		if profiling_enabled:
			checkpoint = Time.get_ticks_usec()
		_sensor_system.refresh(p_world)
		if profiling_enabled:
			resource_index_usec = Time.get_ticks_usec() - checkpoint
			checkpoint = Time.get_ticks_usec()

	if not _creature_buckets_current:
		if profiling_enabled and checkpoint == 0:
			checkpoint = Time.get_ticks_usec()
		_rebuild_creature_buckets(p_world)
		spatial_index_rebuilt = true
		if profiling_enabled:
			bucket_rebuild_usec = Time.get_ticks_usec() - checkpoint
	_step_snapshot.clear()
	_neural_snapshot.clear()
	var creature_index: int = 0
	for creature in creatures:
		if creature.alive and creature_index % p_batch_count == p_batch_index:
			_step_snapshot.append(creature)
		creature_index += 1

	for creature in _step_snapshot:
		if not creature.alive:
			continue

		if profiling_enabled:
			checkpoint = Time.get_ticks_usec()

		creature.age += effective_delta
		creature.reproduction_cooldown = maxf(creature.reproduction_cooldown - effective_delta, 0.0)

		var terrain_index: int = p_world.get_index_at_position(creature.position)
		var terrain_type: int = p_world.get_terrain(terrain_index) if terrain_index >= 0 else WorldGrid.TerrainType.GRASS
		var shelter_target: float = 0.0
		if terrain_type == WorldGrid.TerrainType.FOREST:
			shelter_target = 1.0
		elif terrain_type == WorldGrid.TerrainType.GRASS:
			shelter_target = 0.35
		elif terrain_type == WorldGrid.TerrainType.BEACH:
			shelter_target = 0.10
		creature.shelter = move_toward(creature.shelter, shelter_target, effective_delta * 0.30)

		var regional_offset: float = 0.0
		match terrain_type:
			WorldGrid.TerrainType.FOREST:
				regional_offset = -2.0
			WorldGrid.TerrainType.DRYLAND:
				regional_offset = 5.0
			WorldGrid.TerrainType.BEACH:
				regional_offset = 2.0
		creature.body_temperature = move_toward(
			creature.body_temperature,
			p_world.ambient_temperature + regional_offset,
			effective_delta * 0.12
		)

		creature.resting = (
			creature.tiredness >= 65.0
			and terrain_type == WorldGrid.TerrainType.FOREST
		)
		creature.hunger = minf(creature.hunger + 0.32 * creature.genome.metabolism * effective_delta, 100.0)
		creature.thirst = minf(creature.thirst + 0.72 * effective_delta, 100.0)
		var tiredness_delta: float = (
			0.18
			if not creature.resting
			else -0.42 * creature.genome.rest_efficiency
		) * effective_delta
		creature.tiredness = clampf(creature.tiredness + tiredness_delta, 0.0, 100.0)

		var temperature_stress: float = 0.0
		if creature.body_temperature < 12.0:
			temperature_stress = (12.0 - creature.body_temperature) / 12.0
		elif creature.body_temperature > 34.0:
			temperature_stress = (creature.body_temperature - 34.0) / 12.0

		var disease_load: float = creature.disease_remaining / 60.0
		creature.anxiety = clampf(
			creature.anxiety
			+ (creature.hunger * 0.0008 + creature.thirst * 0.0007 + creature.tiredness * 0.0005 + temperature_stress * 0.004 + disease_load * 0.012) * effective_delta
			- (0.004 * creature.shelter + 0.003 * (1.0 if creature.resting else 0.0)) * effective_delta,
			0.0,
			1.0
		)
		creature.mood = clampf(
			1.0
			- creature.hunger * 0.003
			- creature.thirst * 0.003
			- creature.tiredness * 0.002
			- creature.anxiety * 0.55
			- disease_load * 0.45,
			0.0,
			1.0
		)

		if profiling_enabled:
			physiology_usec += Time.get_ticks_usec() - checkpoint
			checkpoint = Time.get_ticks_usec()
		_update_disease(creature, p_world, effective_delta)
		if profiling_enabled:
			disease_usec += Time.get_ticks_usec() - checkpoint

		var energy_cost: float = (
			0.018
			+ creature.hunger * 0.00005
			+ temperature_stress * 0.006
			+ disease_load * 0.006
		) * creature.genome.metabolism * effective_delta
		creature.energy = maxf(creature.energy - energy_cost, 0.0)

		if p_world.is_fresh_water_at_position(creature.position):
			creature.thirst = maxf(creature.thirst - 12.0 * effective_delta, 0.0)

		creature.neural_update_counter += 1
		var neural_phase: int = (creature.id - 1) / maxi(p_batch_count, 1)
		var should_update_neural: bool = (
			not creature.neural_initialized
			or (creature.neural_update_counter + neural_phase) % NEURAL_UPDATE_STRIDE == 0
		)
		if should_update_neural:
			if profiling_enabled:
				checkpoint = Time.get_ticks_usec()
			_sensor_system.build_observations_into(creature, p_world, creature.observations)
			_neural_snapshot.append(creature)
			creature.neural_initialized = true
			if profiling_enabled:
				observation_usec += Time.get_ticks_usec() - checkpoint

	if profiling_enabled:
		checkpoint = Time.get_ticks_usec()
	_neural_controller.evaluate_batch(_neural_snapshot)
	if profiling_enabled:
		neural_usec = Time.get_ticks_usec() - checkpoint

	for creature in _step_snapshot:
		if not creature.alive:
			continue

		var direction: Vector2 = Vector2(creature.neural_decision.x, creature.neural_decision.y)
		var peak_activity: float = 0.0
		for hidden_value in creature.hidden_state:
			peak_activity = maxf(peak_activity, absf(hidden_value))
		creature.brain_activity = lerpf(creature.brain_activity, peak_activity, 0.25)
		if direction.length_squared() > 0.0001:
			direction = direction.normalized()

		if profiling_enabled:
			checkpoint = Time.get_ticks_usec()
		var target_direction: Vector2 = Vector2.ZERO
		var has_target: bool = false
		var target_position: Vector2 = Vector2.ZERO

		if creature.thirst >= 55.0:
			target_position = _find_nearest_fresh_water(p_world, creature.position)
			has_target = target_position != Vector2(-INF, -INF)
		elif creature.hunger >= 55.0:
			target_position = _find_nearest_food(p_world, creature.position)
			has_target = target_position != Vector2(-INF, -INF)
		elif creature.tiredness >= 65.0:
			target_position = _find_nearest_shelter(p_world, creature.position)
			has_target = target_position != Vector2(-INF, -INF)
		elif (
			creatures.size() < max_population
			and creature.reproduction_cooldown <= 0.0
			and creature.age >= 10.0
			and creature.energy >= 75.0
			and creature.thirst < 45.0
			and creature.hunger < 45.0
		):
			target_position = _find_nearest_eligible_partner(creature)
			has_target = target_position != Vector2(-INF, -INF)

		if profiling_enabled:
			target_query_usec += Time.get_ticks_usec() - checkpoint
			checkpoint = Time.get_ticks_usec()

		if has_target:
			var to_target: Vector2 = target_position - creature.position
			if to_target.length_squared() > 0.04:
				target_direction = to_target.normalized()
			else:
				target_direction = Vector2.ZERO
			direction = target_direction

		var safe_margin: int = p_world.ocean_margin + 3
		var center: Vector2 = Vector2(
			float(p_world.width) * 0.5,
			float(p_world.height) * 0.5
		)
		var near_left_or_right: bool = creature.position.x < float(safe_margin) or creature.position.x > float(p_world.width - safe_margin)
		var near_top_or_bottom: bool = creature.position.y < float(safe_margin) or creature.position.y > float(p_world.height - safe_margin)
		if near_left_or_right or near_top_or_bottom:
			var interior_direction: Vector2 = (center - creature.position).normalized()
			direction = direction.lerp(interior_direction, 0.75).normalized()

		creature.last_movement = direction
		var speed: float = 1.15 * creature.genome.speed
		var target: Vector2 = creature.position
		if creature.resting:
			target = creature.position
		else:
			target = creature.position + direction * speed * effective_delta

		var target_x: int = floori(target.x)
		var target_y: int = floori(target.y)
		if p_world.in_bounds(target_x, target_y) and not p_world.is_ocean_at_position(target):
			var previous_position: Vector2 = creature.position
			creature.position = target
			_move_creature_bucket(creature, previous_position)
		else:
			creature.wander_angle = creature.wander_angle + PI

		var consumed: float = p_world.consume_food_at_position(creature.position, 0.48 * effective_delta)
		if consumed > 0.0:
			creature.energy = minf(creature.energy + consumed * 8.0, 100.0)
			creature.hunger = maxf(creature.hunger - consumed * 12.0, 0.0)
			creature.food_obtained += consumed
			food_obtained_total += consumed

		try_reproduce(creature, p_world, effective_delta, false)

		if (
			creature.energy <= 0.0
			or creature.thirst >= 100.0
			or creature.hunger >= 100.0
			or creature.age >= creature.genome.lifespan
			or creature.health <= 0.0
		):
			creature.alive = false
			death_count += 1
			_dead_count_pending = maxi(_dead_count_pending, 0) + 1
			creature_died.emit()
		if profiling_enabled:
			movement_reproduction_usec += Time.get_ticks_usec() - checkpoint

	if p_batch_count == 1 or p_batch_index == p_batch_count - 1:
		_remove_dead()
	if profiling_enabled:
		var total_usec: int = Time.get_ticks_usec() - step_started_usec
		last_step_profile = {
			"resource_index_ms": float(resource_index_usec) / 1000.0,
			"bucket_rebuild_ms": float(bucket_rebuild_usec) / 1000.0,
			"physiology_ms": float(physiology_usec) / 1000.0,
			"disease_ms": float(disease_usec) / 1000.0,
			"observation_ms": float(observation_usec) / 1000.0,
			"neural_ms": float(neural_usec) / 1000.0,
			"target_query_ms": float(target_query_usec) / 1000.0,
			"movement_reproduction_ms": float(movement_reproduction_usec) / 1000.0,
			"total_ms": float(total_usec) / 1000.0,
			"processed_creatures": _step_snapshot.size(),
			"brain_updates": _neural_snapshot.size(),
			"spatial_index_rebuilt": spatial_index_rebuilt,
			"partner_queries": _profile_partner_queries,
			"partner_candidate_visits": _profile_partner_candidate_visits,
			"reproduction_queries": _profile_reproduction_queries,
			"reproduction_candidate_visits": _profile_reproduction_candidate_visits,
		}

func _ensure_creature_buckets(p_world: WorldGrid) -> void:
	if p_world.width == _bucket_world_width and p_world.height == _bucket_world_height:
		return
	_bucket_world_width = p_world.width
	_bucket_world_height = p_world.height
	_bucket_columns = maxi(ceili(float(p_world.width) / CREATURE_BUCKET_SIZE), 1)
	_bucket_rows = maxi(ceili(float(p_world.height) / CREATURE_BUCKET_SIZE), 1)
	_bucket_count = _bucket_columns * _bucket_rows
	_creature_buckets.resize(_bucket_count)
	for bucket_index in range(_bucket_count):
		_creature_buckets[bucket_index] = []
	_creature_buckets_current = false
	_bucket_population_count = 0

func _rebuild_creature_buckets(p_world: WorldGrid) -> void:
	_ensure_creature_buckets(p_world)
	for bucket_index in range(_bucket_count):
		var bucket: Array = _creature_buckets[bucket_index]
		bucket.clear()
	for creature in creatures:
		if not creature.alive:
			continue
		var bucket_index: int = _get_creature_bucket_index(creature.position)
		var bucket: Array = _creature_buckets[bucket_index]
		bucket.append(creature)
		creature.spatial_bucket_index = bucket_index
	_creature_buckets_current = true
	_bucket_population_count = creatures.size()

func _get_creature_bucket_index(p_position: Vector2) -> int:
	var bucket_x: int = clampi(
		floori(p_position.x / CREATURE_BUCKET_SIZE),
		0,
		_bucket_columns - 1
	)
	var bucket_y: int = clampi(
		floori(p_position.y / CREATURE_BUCKET_SIZE),
		0,
		_bucket_rows - 1
	)
	return bucket_y * _bucket_columns + bucket_x

func _move_creature_bucket(p_creature: CreatureStateScript, p_previous_position: Vector2) -> void:
	var previous_index: int = p_creature.spatial_bucket_index
	if previous_index < 0 or previous_index >= _bucket_count:
		previous_index = _get_creature_bucket_index(p_previous_position)
	var next_index: int = _get_creature_bucket_index(p_creature.position)
	if previous_index == next_index:
		p_creature.spatial_bucket_index = next_index
		return

	var previous_bucket: Array = _creature_buckets[previous_index]
	for bucket_index in range(previous_bucket.size()):
		if previous_bucket[bucket_index] == p_creature:
			previous_bucket.remove_at(bucket_index)
			break
	var next_bucket: Array = _creature_buckets[next_index]
	next_bucket.append(p_creature)
	p_creature.spatial_bucket_index = next_index

func _update_disease(p_creature: CreatureStateScript, p_world: WorldGrid, delta: float) -> void:
	p_creature.immunity_remaining = maxf(p_creature.immunity_remaining - delta, 0.0)

	if p_creature.disease_remaining > 0.0:
		p_creature.disease_remaining = maxf(p_creature.disease_remaining - delta, 0.0)
		p_creature.tiredness = minf(p_creature.tiredness + 0.12 * delta, 100.0)
		p_creature.hunger = minf(p_creature.hunger + 0.08 * delta, 100.0)
		p_creature.health = maxf(
			p_creature.health - 0.0020 * (1.0 / p_creature.genome.disease_resistance) * delta,
			0.0
		)
		if p_creature.disease_remaining <= 0.0:
			p_creature.immunity_remaining = 90.0

		var bucket_x: int = clampi(
			floori(p_creature.position.x / CREATURE_BUCKET_SIZE),
			0,
			_bucket_columns - 1
		)
		var bucket_y: int = clampi(
			floori(p_creature.position.y / CREATURE_BUCKET_SIZE),
			0,
			_bucket_rows - 1
		)
		var bucket_radius: int = maxi(ceili(2.8 / CREATURE_BUCKET_SIZE), 1)
		var min_x: int = maxi(bucket_x - bucket_radius, 0)
		var max_x: int = mini(bucket_x + bucket_radius, _bucket_columns - 1)
		var min_y: int = maxi(bucket_y - bucket_radius, 0)
		var max_y: int = mini(bucket_y + bucket_radius, _bucket_rows - 1)

		for neighbor_y in range(min_y, max_y + 1):
			for neighbor_x in range(min_x, max_x + 1):
				var bucket: Array = _creature_buckets[neighbor_y * _bucket_columns + neighbor_x]
				for partner_variant in bucket:
					var partner: CreatureStateScript = partner_variant as CreatureStateScript
					if partner == p_creature or not partner.alive or partner.disease_remaining > 0.0:
						continue
					if partner.immunity_remaining > 0.0:
						continue
					var delta_position: Vector2 = partner.position - p_creature.position
					if delta_position.length_squared() > 2.8 * 2.8:
						continue
					var spread_chance: float = 0.018 * delta / partner.genome.disease_resistance
					if _rng.randf() < spread_chance:
						partner.disease_remaining = 45.0
		return

	if p_creature.immunity_remaining > 0.0:
		return

	var temperature_risk: float = 0.0
	if p_creature.body_temperature < 10.0:
		temperature_risk = 1.0
	elif p_creature.body_temperature > 36.0:
		temperature_risk = 0.50

	var risk: float = (
		0.000025
		* temperature_risk
		* p_creature.genome.lifespan
		/ maxf(p_creature.genome.disease_resistance, 0.45)
		* maxf(delta, 0.0)
	)
	if p_creature.energy < 25.0:
		risk *= 2.0
	if p_creature.age > p_creature.genome.lifespan * 0.75:
		risk *= 1.5
	if _rng.randf() < risk:
		p_creature.disease_remaining = _rng.randf_range(25.0, 55.0)

func _find_nearest_food(p_world: WorldGrid, p_position: Vector2) -> Vector2:
	return _sensor_system.find_nearest_food(p_position, 14.0)

func _find_nearest_fresh_water(p_world: WorldGrid, p_position: Vector2) -> Vector2:
	return _sensor_system.find_nearest_fresh_water(p_position, 16.0)

func _find_nearest_shelter(p_world: WorldGrid, p_position: Vector2) -> Vector2:
	return _sensor_system.find_nearest_shelter(p_position, 18.0)

func _find_nearest_eligible_partner(p_creature: CreatureStateScript) -> Vector2:
	_profile_partner_queries += 1 if profiling_enabled else 0
	var nearest: Vector2 = Vector2(-INF, -INF)
	var nearest_distance_squared: float = INF
	var radius: float = 16.0
	var bucket_x: int = clampi(
		floori(p_creature.position.x / CREATURE_BUCKET_SIZE),
		0,
		_bucket_columns - 1
	)
	var bucket_y: int = clampi(
		floori(p_creature.position.y / CREATURE_BUCKET_SIZE),
		0,
		_bucket_rows - 1
	)
	var bucket_radius: int = maxi(ceili(radius / CREATURE_BUCKET_SIZE), 1)
	var min_x: int = maxi(bucket_x - bucket_radius, 0)
	var max_x: int = mini(bucket_x + bucket_radius, _bucket_columns - 1)
	var min_y: int = maxi(bucket_y - bucket_radius, 0)
	var max_y: int = mini(bucket_y + bucket_radius, _bucket_rows - 1)

	for neighbor_y in range(min_y, max_y + 1):
		for neighbor_x in range(min_x, max_x + 1):
			var bucket: Array = _creature_buckets[neighbor_y * _bucket_columns + neighbor_x]
			for partner_variant in bucket:
				if profiling_enabled:
					_profile_partner_candidate_visits += 1
				var partner: CreatureStateScript = partner_variant as CreatureStateScript
				if partner == p_creature or not partner.alive:
					continue
				if partner.genome.sex == p_creature.genome.sex:
					continue
				if partner.age < 10.0 or partner.energy < 75.0 or partner.thirst >= 45.0 or partner.hunger >= 45.0:
					continue
				var delta: Vector2 = partner.position - p_creature.position
				var distance_squared: float = delta.length_squared()
				if distance_squared < nearest_distance_squared and distance_squared <= radius * radius:
					nearest_distance_squared = distance_squared
					nearest = partner.position
	return nearest

func _find_partner_for_reproduction(p_parent: CreatureStateScript) -> CreatureStateScript:
	_profile_reproduction_queries += 1 if profiling_enabled else 0
	var radius: float = 2.5
	var bucket_x: int = clampi(
		floori(p_parent.position.x / CREATURE_BUCKET_SIZE),
		0,
		_bucket_columns - 1
	)
	var bucket_y: int = clampi(
		floori(p_parent.position.y / CREATURE_BUCKET_SIZE),
		0,
		_bucket_rows - 1
	)
	var bucket_radius: int = maxi(ceili(radius / CREATURE_BUCKET_SIZE), 1)
	var min_x: int = maxi(bucket_x - bucket_radius, 0)
	var max_x: int = mini(bucket_x + bucket_radius, _bucket_columns - 1)
	var min_y: int = maxi(bucket_y - bucket_radius, 0)
	var max_y: int = mini(bucket_y + bucket_radius, _bucket_rows - 1)

	for neighbor_y in range(min_y, max_y + 1):
		for neighbor_x in range(min_x, max_x + 1):
			var bucket: Array = _creature_buckets[neighbor_y * _bucket_columns + neighbor_x]
			for candidate_variant in bucket:
				if profiling_enabled:
					_profile_reproduction_candidate_visits += 1
				var candidate: CreatureStateScript = candidate_variant as CreatureStateScript
				if candidate == p_parent or not candidate.alive:
					continue
				if candidate.genome.sex == p_parent.genome.sex:
					continue
				var delta: Vector2 = candidate.position - p_parent.position
				if delta.length_squared() > radius * radius:
					continue
				if candidate.age >= 10.0 and candidate.energy >= 75.0 and candidate.thirst < 45.0 and candidate.hunger < 45.0 and candidate.tiredness < 55.0:
					return candidate
	return null

func try_reproduce(
	p_parent: CreatureStateScript,
	p_world: WorldGrid,
	delta: float,
	forced: bool = false
) -> CreatureStateScript:
	if p_parent == null or not p_parent.alive or p_world == null:
		return null
	if not _creature_buckets_current:
		_rebuild_creature_buckets(p_world)
	if creatures.size() >= max_population:
		return null
	if p_parent.reproduction_cooldown > 0.0:
		return null
	if p_parent.age < 10.0 or p_parent.energy < 75.0 or p_parent.thirst >= 45.0 or p_parent.hunger >= 45.0 or p_parent.tiredness >= 55.0:
		return null

	var partner: CreatureStateScript = null
	if not forced:
		partner = _find_partner_for_reproduction(p_parent)
		if partner == null:
			return null

	var chance: float = 0.028 * maxf(delta, 0.0)
	if not forced and _rng.randf() >= chance:
		return null

	var child_position: Vector2 = Vector2.ZERO
	for attempt in range(12):
		var angle: float = _rng.randf_range(-PI, PI)
		var distance: float = _rng.randf_range(0.8, 1.8)
		var candidate: Vector2 = p_parent.position + Vector2.from_angle(angle) * distance
		var candidate_x: int = floori(candidate.x)
		var candidate_y: int = floori(candidate.y)
		if p_world.in_bounds(candidate_x, candidate_y) and not p_world.is_ocean_at_position(candidate):
			child_position = candidate
			break

	if child_position == Vector2.ZERO:
		return null

	p_parent.energy = maxf(p_parent.energy - 20.0, 0.0)
	p_parent.hunger = minf(p_parent.hunger + 18.0, 100.0)
	p_parent.tiredness = minf(p_parent.tiredness + 14.0, 100.0)
	p_parent.reproduction_cooldown = 12.0
	p_parent.partner_id = partner.id if partner != null else -1

	if partner != null:
		partner.energy = maxf(partner.energy - 12.0, 0.0)
		partner.hunger = minf(partner.hunger + 12.0, 100.0)
		partner.tiredness = minf(partner.tiredness + 12.0, 100.0)
		partner.reproduction_cooldown = 12.0
		partner.partner_id = p_parent.id

	var child_genome: GenomeScript
	if partner != null:
		child_genome = _genetics.cross(p_parent.genome, partner.genome, _mutation_enabled)
	else:
		child_genome = _genetics.inherit(p_parent.genome, _mutation_enabled)

	var child: CreatureStateScript = spawn_creature(
		child_position,
		maxi(p_parent.generation, partner.generation if partner != null else 0) + 1,
		child_genome
	)
	if child != null:
		child.energy = 48.0
		child.thirst = 10.0
		child.hunger = 20.0
		child.tiredness = 18.0
		birth_count += 1
		creature_born.emit()
	return child

func _remove_dead() -> void:
	if _dead_count_pending == 0:
		return
	_living_snapshot.clear()
	var removed_dead: bool = false
	for creature in creatures:
		if creature.alive:
			_living_snapshot.append(creature)
		else:
			removed_dead = true
	_dead_count_pending = 0
	if not removed_dead:
		_living_snapshot.clear()
		return
	var previous_creatures: Array[CreatureStateScript] = creatures
	creatures = _living_snapshot
	_living_snapshot = previous_creatures
	_living_snapshot.clear()
	_creature_buckets_current = false
	_bucket_population_count = 0

func get_population() -> int:
	return creatures.size()

func get_population_averages() -> Dictionary:
	var population: int = creatures.size()
	if population == 0:
		return {
			"population": 0,
			"average_energy": 0.0,
			"average_thirst": 0.0,
			"average_hunger": 0.0,
			"average_tiredness": 0.0,
			"average_mood": 0.0,
			"average_anxiety": 0.0,
		}

	var energy: float = 0.0
	var thirst: float = 0.0
	var hunger: float = 0.0
	var tiredness: float = 0.0
	var mood: float = 0.0
	var anxiety: float = 0.0
	for creature in creatures:
		energy += creature.energy
		thirst += creature.thirst
		hunger += creature.hunger
		tiredness += creature.tiredness
		mood += creature.mood
		anxiety += creature.anxiety

	var divisor: float = float(population)
	return {
		"population": population,
		"average_energy": energy / divisor,
		"average_thirst": thirst / divisor,
		"average_hunger": hunger / divisor,
		"average_tiredness": tiredness / divisor,
		"average_mood": mood / divisor,
		"average_anxiety": anxiety / divisor,
	}

func get_life_stage(p_creature: CreatureStateScript) -> String:
	if p_creature == null:
		return "Unknown"
	var lifespan_fraction: float = p_creature.age / maxf(p_creature.genome.lifespan, 1.0)
	if lifespan_fraction < 0.15:
		return "Young"
	if lifespan_fraction < 0.75:
		return "Adult"
	return "Old"

func get_average_energy() -> float:
	if creatures.is_empty():
		return 0.0
	var total: float = 0.0
	for creature in creatures:
		total += creature.energy
	return total / float(creatures.size())

func get_average_thirst() -> float:
	if creatures.is_empty():
		return 0.0
	var total: float = 0.0
	for creature in creatures:
		total += creature.thirst
	return total / float(creatures.size())

func get_average_hunger() -> float:
	if creatures.is_empty():
		return 0.0
	var total: float = 0.0
	for creature in creatures:
		total += creature.hunger
	return total / float(creatures.size())

func get_average_tiredness() -> float:
	if creatures.is_empty():
		return 0.0
	var total: float = 0.0
	for creature in creatures:
		total += creature.tiredness
	return total / float(creatures.size())

func get_average_mood() -> float:
	if creatures.is_empty():
		return 0.0
	var total: float = 0.0
	for creature in creatures:
		total += creature.mood
	return total / float(creatures.size())

func get_average_anxiety() -> float:
	if creatures.is_empty():
		return 0.0
	var total: float = 0.0
	for creature in creatures:
		total += creature.anxiety
	return total / float(creatures.size())
