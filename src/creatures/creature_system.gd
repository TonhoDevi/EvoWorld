class_name CreatureSystem
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const GeneticsSystemScript = preload("res://src/evolution/genetics_system.gd")
const LineageSystemScript = preload("res://src/evolution/lineage/lineage_system.gd")
const SensorSystemScript = preload("res://src/evolution/sensor_system.gd")
const NeuralControllerScript = preload("res://src/evolution/neural_controller.gd")
const BehaviorControllerScript = preload("res://src/creatures/behavior/creature_behavior_controller.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")
const TerritorySystemScript = preload("res://src/ecology/territory/territory_system.gd")
const NavigationFieldSystemScript = preload("res://src/navigation/navigation_field_system.gd")
const NavigationGridScript = preload("res://src/navigation/navigation_grid.gd")
const InstinctProfileScript = preload("res://src/creatures/behavior/instincts/instinct_profile.gd")
const InstinctCatalogScript = preload("res://src/creatures/behavior/instincts/instinct_catalog.gd")
const InstinctModifiersScript = preload("res://src/creatures/behavior/instincts/instinct_modifiers.gd")

var creatures: Array[CreatureStateScript] = []
var lineages: LineageSystemScript = LineageSystemScript.new()
var simulation_step: int = 0
var next_id: int = 1
var max_population: int = 180
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _genetics: GeneticsSystemScript = null
var _sensor_system: SensorSystemScript = null
var _neural_controller: NeuralControllerScript = null
var _behavior_controller: BehaviorControllerScript = null
var _navigation_fields: NavigationFieldSystemScript = null
var _last_reproduction_partner: CreatureStateScript = null
var ecology: InstinctProfileScript = InstinctCatalogScript.neutral()
var territory_system: TerritorySystemScript = null
var territory: TerritorySystemScript:
	get:
		return territory_system
var _mutation_enabled: bool = true
var birth_count: int = 0
var death_count: int = 0
var food_obtained_total: float = 0.0
var water_obtained_total: float = 0.0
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
var _last_safe_movement_position: Vector2 = Vector2.ZERO
var _last_safe_movement_direction: Vector2 = Vector2.ZERO
var _last_safe_movement_energy_factor: float = 1.0
var _last_safe_movement_blocked_reason: StringName = &"none"
const CREATURE_BUCKET_SIZE: float = 4.0
const NEURAL_UPDATE_STRIDE: int = 6
const TERRITORY_UPDATE_INTERVAL: float = 0.1
const TERRITORY_MAX_UPDATES_PER_BATCH: int = 64
const DEFAULT_WORLD_WIDTH: float = 48.0
const DEFAULT_WORLD_HEIGHT: float = 48.0
const MOVEMENT_ENERGY_COST_PER_GRID_UNIT: float = 0.012
const MATING_RATE_PER_SECOND: float = 0.42
const LOCAL_SEPARATION_RADIUS: float = 0.72
const LOCAL_SEPARATION_WEIGHT: float = 0.42
const SHORE_RING: Array[Vector2i] = [
	Vector2i.UP, Vector2i(1, -1), Vector2i.RIGHT, Vector2i(1, 1),
	Vector2i.DOWN, Vector2i(-1, 1), Vector2i.LEFT, Vector2i(-1, -1),
]

signal creature_born
signal creature_died

func _init(p_seed: int = 1, p_initial_population: int = 45, p_max_population: int = 180) -> void:
	_rng.seed = p_seed
	max_population = clampi(
		p_max_population,
		1,
		TerritorySystemScript.HARD_MAX_OWNERS
	)
	next_id = 1
	_genetics = GeneticsSystemScript.new(p_seed, 0.10, 0.20)
	_sensor_system = SensorSystemScript.new()
	_neural_controller = NeuralControllerScript.new()
	_navigation_fields = NavigationFieldSystemScript.new()
	_navigation_fields.set_base_capacity_band_only(true)
	_sensor_system.set_navigation_grid(
		_navigation_fields.get_navigation_grid()
	)
	territory_system = TerritorySystemScript.new(
		Rect2(0.0, 0.0, DEFAULT_WORLD_WIDTH, DEFAULT_WORLD_HEIGHT),
		TerritorySystemScript.DEFAULT_BUCKET_SIZE,
		max_population,
		TERRITORY_UPDATE_INTERVAL,
		TERRITORY_MAX_UPDATES_PER_BATCH,
		TerritorySystemScript.DEFAULT_MAX_FAMILIARITY_RECORDS,
		TerritorySystemScript.DEFAULT_FAMILIARITY_CELL_SIZE,
		TerritorySystemScript.DEFAULT_MAX_CLAIM_RADIUS
	)
	_behavior_controller = BehaviorControllerScript.new(
		_sensor_system,
		_creature_buckets,
		territory_system,
		_navigation_fields
	)
	for i in range(clampi(p_initial_population, 0, max_population)):
		_spawn_initial_creature()
	if p_initial_population == 2 and creatures.size() == 2:
		_place_founder_pair(null)

func set_mutation_enabled(p_enabled: bool) -> void:
	_mutation_enabled = p_enabled

func set_life_form(p_life_form: Variant) -> void:
	ecology = InstinctCatalogScript.for_kind(p_life_form)
	_sensor_system.perception_scale = ecology.perception_range
	_behavior_controller.set_ecology(ecology)

func set_profiling_enabled(p_enabled: bool) -> void:
	profiling_enabled = p_enabled
	last_step_profile.clear()

func invalidate_sensor_index() -> void:
	_sensor_system.invalidate()

func invalidate_navigation_index() -> void:
	_navigation_fields.invalidate()
	_sensor_system.invalidate()

func get_sensor_cache_profile() -> Dictionary:
	return _sensor_system.get_cache_profile()

func get_navigation_cache_profile() -> Dictionary:
	return _navigation_fields.get_cache_profile()

func get_navigation_fields() -> NavigationFieldSystemScript:
	return _navigation_fields

func configure_for_world(p_world: WorldGrid) -> bool:
	if p_world == null:
		return false
	if _navigation_fields.world != p_world:
		_navigation_fields.set_world(p_world)
		_sensor_system.set_navigation_grid(
			_navigation_fields.get_navigation_grid()
		)
		_behavior_controller.set_navigation_fields(_navigation_fields)
	return true

func build_decision_trace(p_creature: CreatureStateScript) -> Dictionary:
	if (
		p_creature == null
		or _navigation_fields == null
		or _navigation_fields.world == null
	):
		return {}
	return _behavior_controller.build_decision_trace(
		p_creature,
		_navigation_fields.world,
		creatures.size() < max_population
	)

func get_behavior_shared_object_ids() -> Array[int]:
	return _behavior_controller.get_shared_object_ids()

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
	creature.birth_step = simulation_step
	creature.wander_angle = _rng.randf_range(-PI, PI)
	creature.energy = _rng.randf_range(70.0, creature.get_energy_capacity())
	creature.thirst = _rng.randf_range(0.0, 25.0)
	creature.hunger = _rng.randf_range(5.0, 20.0)
	creature.tiredness = _rng.randf_range(5.0, 25.0)
	creature.mood = _rng.randf_range(0.65, 0.90)
	creature.anxiety = _rng.randf_range(0.05, 0.20)
	creature.body_temperature = 22.0
	creature.health = _rng.randf_range(0.85, 1.0)
	creature.shelter = 0.0
	creatures.append(creature)
	territory_system.register_owner(creature.id)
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
	_configure_territory_for_world(p_world, true)
	next_id = 1
	simulation_step = 0
	birth_count = 0
	death_count = 0
	food_obtained_total = 0.0
	water_obtained_total = 0.0
	_last_reproduction_partner = null
	_creature_buckets_current = false
	_bucket_population_count = 0
	_dead_count_pending = -1
	for i in range(clampi(p_count, 0, max_population)):
		var position: Vector2 = _find_spawn_position(p_world)
		spawn_creature(position, 0, null)
	configure_for_world(p_world)
	if p_count == 2 and creatures.size() == 2:
		_place_founder_pair(p_world)
	lineages.reset(creatures, p_world)

func _place_founder_pair(p_world: WorldGrid) -> void:
	creatures[1].genome.sex = 1.0 - creatures[0].genome.sex
	if p_world == null:
		creatures[1].position = creatures[0].position + Vector2.RIGHT
		return
	var grid: NavigationGridScript = _navigation_fields.get_navigation_grid()
	var center: Vector2i = Vector2i(p_world.width / 2, p_world.height / 2)
	var best_score: float = -INF
	var spring: Vector2i = NavigationGridScript.INVALID_CELL
	var sites: Array[Vector2i] = []
	# Consecutive shoreline cells share water access and a cardinal land step.
	for create_spring: bool in [false, true]:
		for index in range(p_world.terrain.size()):
			if create_spring:
				if p_world.get_walkability(index) <= 0.0:
					continue
			elif p_world.get_terrain(index) != WorldGrid.TerrainType.FRESH_WATER:
				continue
			var source := Vector2i(index % p_world.width, index / p_world.width)
			for i in range(SHORE_RING.size()):
				var a: Vector2i = source + SHORE_RING[i - 1]
				var b: Vector2i = source + SHORE_RING[i]
				if not p_world.is_walkable_at(a.x, a.y) or not p_world.is_walkable_at(b.x, b.y):
					continue
				if minf(p_world.get_capacity_at(a.x, a.y), p_world.get_capacity_at(b.x, b.y)) <= 0.3:
					continue
				if not grid.is_step_traversable(a, b):
					continue
				var stock: float = minf(
					p_world.get_food(p_world.index_at(a.x, a.y)),
					p_world.get_food(p_world.index_at(b.x, b.y))
				)
				var score: float = minf(stock, 1.0) - 0.01 * source.distance_to(center)
				if stock > 0.3:
					score += 1.0
				if score > best_score:
					best_score = score
					spring = source
					sites = [a, b]
		if not sites.is_empty():
			if create_spring:
				p_world.set_water_at(spring.x, spring.y, 100.0)
			for i in range(2):
				var cell: Vector2i = sites[i]
				creatures[i].position = Vector2(cell) + Vector2(0.5, 0.5)
				if p_world.get_food(p_world.index_at(cell.x, cell.y)) <= 0.3:
					p_world.add_food_at(cell.x, cell.y, 1.0)
			return

func get_territory_system() -> TerritorySystemScript:
	return territory_system

func capture_territory_state() -> Dictionary:
	return territory_system.capture_state()

func restore_territory_state(
	p_world: WorldGrid,
	p_data: Dictionary
) -> bool:
	if (
		p_world == null
		or territory_system == null
		or not territory_system.restore_state(p_data)
	):
		return false
	var expected_rect := Rect2(
		0.0,
		0.0,
		float(p_world.width),
		float(p_world.height)
	)
	if (
		territory_system.world_rect != expected_rect
		or territory_system.max_owners
		!= mini(max_population, TerritorySystemScript.HARD_MAX_OWNERS)
	):
		return false
	for creature in creatures:
		if creature.alive:
			territory_system.register_owner(creature.id)
		else:
			territory_system.remove_owner(creature.id)
	return true

func configure_territory_for_world(p_world: WorldGrid, p_reset: bool = false) -> bool:
	return _configure_territory_for_world(p_world, p_reset)

func _configure_territory_for_world(
	p_world: WorldGrid,
	p_reset: bool
) -> bool:
	if p_world == null:
		return false
	var expected_rect := Rect2(
		0.0,
		0.0,
		float(p_world.width),
		float(p_world.height)
	)
	var expected_owners: int = mini(
		maxi(max_population, 1),
		TerritorySystemScript.HARD_MAX_OWNERS
	)
	var configuration_changed: bool = (
		territory_system == null
		or territory_system.world_rect != expected_rect
		or territory_system.max_owners != expected_owners
	)
	if territory_system == null:
		territory_system = TerritorySystemScript.new(
			expected_rect,
			TerritorySystemScript.DEFAULT_BUCKET_SIZE,
			expected_owners,
			TERRITORY_UPDATE_INTERVAL,
			TERRITORY_MAX_UPDATES_PER_BATCH,
			TerritorySystemScript.DEFAULT_MAX_FAMILIARITY_RECORDS,
			TerritorySystemScript.DEFAULT_FAMILIARITY_CELL_SIZE,
			TerritorySystemScript.DEFAULT_MAX_CLAIM_RADIUS
		)
		_behavior_controller._territory_system = territory_system
	elif configuration_changed:
		territory_system.configure(
			expected_rect,
			TerritorySystemScript.DEFAULT_BUCKET_SIZE,
			expected_owners,
			TERRITORY_UPDATE_INTERVAL,
			TERRITORY_MAX_UPDATES_PER_BATCH,
			TerritorySystemScript.DEFAULT_MAX_FAMILIARITY_RECORDS,
			TerritorySystemScript.DEFAULT_FAMILIARITY_CELL_SIZE,
			TerritorySystemScript.DEFAULT_MAX_CLAIM_RADIUS
		)
	elif p_reset:
		territory_system.clear()

	if configuration_changed or p_reset:
		for creature in creatures:
			if creature.alive:
				territory_system.register_owner(creature.id)
	return territory_system.is_valid()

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
	configure_for_world(p_world)

	_configure_territory_for_world(p_world, false)
	var step_started_usec: int = Time.get_ticks_usec() if profiling_enabled else 0
	var resource_index_usec: int = 0
	var bucket_rebuild_usec: int = 0
	var physiology_usec: int = 0
	var disease_usec: int = 0
	var observation_usec: int = 0
	var neural_usec: int = 0
	var target_query_usec: int = 0
	var movement_reproduction_usec: int = 0
	var behavior_direction_usec: int = 0
	var steering_movement_usec: int = 0
	var separation_usec: int = 0
	var safe_movement_usec: int = 0
	var resource_action_usec: int = 0
	var effective_delta: float = maxf(delta, 0.0)
	var checkpoint: int = 0
	var spatial_index_rebuilt: bool = false
	_profile_partner_queries = 0
	_profile_partner_candidate_visits = 0
	_profile_reproduction_queries = 0
	_profile_reproduction_candidate_visits = 0
	_behavior_controller.begin_step_profile(profiling_enabled)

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
	for creature_index in range(p_batch_index, creatures.size(), p_batch_count):
		if creatures[creature_index].alive:
			_step_snapshot.append(creatures[creature_index])

	for creature in _step_snapshot:
		if not creature.alive:
			continue

		if profiling_enabled:
			checkpoint = Time.get_ticks_usec()

		creature.memory.advance_simulation(effective_delta)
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

		creature.hunger = minf(creature.hunger + 0.32 * creature.genome.metabolism * ecology.basal_metabolism * effective_delta, 100.0)
		creature.thirst = minf(creature.thirst + 0.72 * ecology.water_consumption * effective_delta, 100.0)
		if profiling_enabled:
			physiology_usec += Time.get_ticks_usec() - checkpoint
			checkpoint = Time.get_ticks_usec()
		_behavior_controller.prepare_creature(
			creature,
			p_world,
			creatures.size() < max_population,
			effective_delta
		)
		creature.resting = _behavior_controller.is_resting_now(creature, p_world)
		if profiling_enabled:
			target_query_usec += Time.get_ticks_usec() - checkpoint
			checkpoint = Time.get_ticks_usec()
		var tiredness_delta: float = (
			0.18 * ecology.fatigue_rate
			if not creature.resting
			else -0.42 * creature.genome.rest_efficiency * ecology.rest_recovery
		) * effective_delta
		var tiredness_before_rest: float = creature.tiredness
		creature.tiredness = clampf(creature.tiredness + tiredness_delta, 0.0, 100.0)
		if (
			creature.resting
			and creature.tiredness < tiredness_before_rest
		):
			var restored_rest: float = (
				tiredness_before_rest - creature.tiredness
			)
			var maximum_rest: float = maxf(
				0.42 * creature.genome.rest_efficiency * ecology.rest_recovery * effective_delta,
				0.000001
			)
			_record_successful_action(
				creature,
				MemoryTypesScript.MemoryKind.SHELTER,
				creature.position,
				restored_rest / maximum_rest
			)

		var temperature_stress: float = ecology.thermal_stress(creature.body_temperature)

		var disease_load: float = creature.disease_remaining / 60.0
		# Mild needs should settle, not accumulate permanent maximum distress.
		var stress: float = (
			creature.hunger * 0.0008 + creature.thirst * 0.0007 + creature.tiredness * 0.0005
			+ temperature_stress * 0.004 + disease_load * 0.012
			- 0.004 * creature.shelter - (0.003 if creature.resting else 0.0)
		)
		creature.anxiety = clampf(creature.anxiety + (stress - 0.16 * creature.anxiety) * effective_delta, 0.0, 1.0)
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
			(0.018 + creature.hunger * 0.00005) * ecology.basal_metabolism
			+ temperature_stress * 0.006
			+ disease_load * 0.006
		) * creature.genome.metabolism * effective_delta * (
			1.0 + 0.35 * (creature.genome.get_phenotype().body_size - 1.0)
		)
		creature.energy = maxf(creature.energy - energy_cost, 0.0)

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
	for creature in _neural_snapshot:
		var peak_activity: float = 0.0
		for hidden_value in creature.hidden_state:
			peak_activity = maxf(peak_activity, absf(hidden_value))
		creature.brain_activity = lerpf(
			creature.brain_activity,
			peak_activity,
			0.25
		)

	for creature in _step_snapshot:
		if not creature.alive:
			continue

		if profiling_enabled:
			checkpoint = Time.get_ticks_usec()
		var direction: Vector2 = _behavior_controller.get_movement_direction(
			creature,
			p_world
		)
		if profiling_enabled:
			behavior_direction_usec += Time.get_ticks_usec() - checkpoint
			checkpoint = Time.get_ticks_usec()
		if profiling_enabled:
			checkpoint = Time.get_ticks_usec()

		var safe_margin: int = p_world.ocean_margin + 3
		var center: Vector2 = Vector2(
			float(p_world.width) * 0.5,
			float(p_world.height) * 0.5
		)
		var near_left_or_right: bool = creature.position.x < float(safe_margin) or creature.position.x > float(p_world.width - safe_margin)
		var near_top_or_bottom: bool = creature.position.y < float(safe_margin) or creature.position.y > float(p_world.height - safe_margin)
		var uses_navigation_path: bool = bool(
			creature.navigation_trace.get("uses_path", false)
		)
		if (
			not uses_navigation_path
			and
			(near_left_or_right or near_top_or_bottom)
			and direction.length_squared() > 0.0001
		):
			var interior_direction: Vector2 = (center - creature.position).normalized()
			direction = direction.lerp(interior_direction, 0.75).normalized()

		var apply_separation: bool = (
			(creature.id + creature.neural_update_counter) % 3 == 0
		)
		if apply_separation:
			direction = _apply_local_separation(creature, direction)
		if profiling_enabled:
			separation_usec += Time.get_ticks_usec() - checkpoint
			checkpoint = Time.get_ticks_usec()
		creature.last_movement = direction
		var previous_position: Vector2 = creature.position
		var movement_distance: float = 0.0
		var size_delta: float = creature.genome.get_phenotype().body_size - 1.0
		var pace: float = InstinctModifiersScript.movement_pace(ecology, creature.current_action)
		var movement_succeeded: bool = _resolve_safe_movement(
			creature,
			p_world,
			direction,
			1.15 * creature.genome.speed * pace * effective_delta * (1.0 - 0.25 * size_delta)
		)
		if profiling_enabled:
			safe_movement_usec += Time.get_ticks_usec() - checkpoint
			checkpoint = Time.get_ticks_usec()
		if movement_succeeded:
			creature.position = _last_safe_movement_position
			creature.last_movement = _last_safe_movement_direction
			_move_creature_bucket(creature, previous_position)
			movement_distance = creature.position.distance_to(previous_position)
			var movement_cost: float = minf(
				creature.energy,
				MOVEMENT_ENERGY_COST_PER_GRID_UNIT
				* movement_distance
				* _last_safe_movement_energy_factor
				* creature.genome.metabolism
				* ecology.movement_cost
				* (1.0 + 0.60 * size_delta)
			)
			creature.energy -= movement_cost
			creature.movement_energy += movement_cost
			creature.distance_travelled += movement_distance
		else:
			creature.wander_angle = (
				creature.wander_angle + PI
				if creature.last_movement.length_squared() > 0.0001
				else creature.wander_angle
			)
		_behavior_controller.note_movement_result(
			creature,
			p_world,
			movement_distance,
			_last_safe_movement_blocked_reason,
			effective_delta
		)
		if profiling_enabled:
			steering_movement_usec += Time.get_ticks_usec() - checkpoint
			checkpoint = Time.get_ticks_usec()

		_behavior_controller.update_after_movement(creature, p_world)

		if (
			creature.current_action == BehaviorTypesScript.ActionId.CONSUME
			and creature.current_goal == BehaviorTypesScript.GoalId.SEEK_WATER
		):
			var drinking_cell: Vector2i = Vector2i(
				floori(creature.position.x),
				floori(creature.position.y)
			)
			if (
				_navigation_fields
				.get_navigation_grid()
				.is_drinkable_access(
					drinking_cell.x,
					drinking_cell.y,
					creature.genome.get_swimming_capacity()
				)
			):
				var thirst_before_drink: float = creature.thirst
				creature.thirst = maxf(
					creature.thirst - 12.0 * effective_delta,
					0.0
				)
				var hydrated: float = thirst_before_drink - creature.thirst
				if hydrated > 0.0:
					creature.water_obtained += hydrated
					water_obtained_total += hydrated
					_record_successful_action(
						creature,
						MemoryTypesScript.MemoryKind.WATER,
						creature.position,
						hydrated / maxf(12.0 * effective_delta, 0.000001)
					)
			else:
				_behavior_controller.complete_failed_action(creature)

		if (
			creature.current_action == BehaviorTypesScript.ActionId.CONSUME
			and creature.current_goal == BehaviorTypesScript.GoalId.SEEK_FOOD
		):
			var consumed: float = p_world.consume_food_at_position(
				creature.position,
				0.48 * effective_delta
			)
			if consumed > 0.0:
				var capacity: float = creature.get_energy_capacity()
				if creature.energy < capacity:
					creature.energy = minf(creature.energy + consumed * 8.0, capacity)
				creature.hunger = maxf(creature.hunger - consumed * 12.0, 0.0)
				creature.food_obtained += consumed
				food_obtained_total += consumed
				_record_successful_action(
					creature,
					MemoryTypesScript.MemoryKind.FOOD,
					creature.position,
					consumed / maxf(0.48 * effective_delta, 0.000001)
				)
			else:
				_behavior_controller.complete_failed_action(creature)

		if creature.current_action == BehaviorTypesScript.ActionId.MATE:
			var mating_partner_id: int = creature.behavior_target_creature_id
			var child: CreatureStateScript = try_reproduce(
				creature,
				p_world,
				effective_delta,
				false,
				mating_partner_id
			)
			if child != null:
				var mating_partner: CreatureStateScript = (
					_last_reproduction_partner
				)
				if (
					mating_partner != null
					and mating_partner.current_action
					== BehaviorTypesScript.ActionId.MATE
					and mating_partner.behavior_target_creature_id
					== creature.id
				):
					_behavior_controller.complete_action(
						mating_partner,
						p_world,
						creatures.size() < max_population
					)
				_behavior_controller.complete_action(
					creature,
					p_world,
					creatures.size() < max_population
				)
		if profiling_enabled:
			resource_action_usec += Time.get_ticks_usec() - checkpoint

		if (
			creature.energy <= 0.0
			or creature.thirst >= 100.0
			or creature.hunger >= 100.0
			or creature.age >= creature.genome.lifespan
			or creature.health <= 0.0
		):
			_behavior_controller.mark_dead(creature)
			creature.alive = false
			territory_system.remove_owner(creature.id)
			death_count += 1
			_dead_count_pending = maxi(_dead_count_pending, 0) + 1
			lineages.record_death(creature, p_world, simulation_step)
			creature_died.emit()
		if profiling_enabled:
			movement_reproduction_usec += Time.get_ticks_usec() - checkpoint

	var macro_step_completed: bool = (
		p_batch_count == 1 or p_batch_index == p_batch_count - 1
	)
	if macro_step_completed:
		_remove_dead()
		territory_system.advance(
			effective_delta,
			TERRITORY_MAX_UPDATES_PER_BATCH
		)
	if profiling_enabled:
		_profile_partner_queries = _behavior_controller.get_partner_queries()
		_profile_partner_candidate_visits = (
			_behavior_controller.get_partner_candidate_visits()
		)
		var total_usec: int = Time.get_ticks_usec() - step_started_usec
		last_step_profile = {
			"resource_index_ms": float(resource_index_usec) / 1000.0,
			"bucket_rebuild_ms": float(bucket_rebuild_usec) / 1000.0,
			"physiology_ms": float(physiology_usec) / 1000.0,
			"disease_ms": float(disease_usec) / 1000.0,
			"observation_ms": float(observation_usec) / 1000.0,
			"neural_ms": float(neural_usec) / 1000.0,
			"target_query_ms": float(target_query_usec) / 1000.0,
			"behavior_direction_ms": float(behavior_direction_usec) / 1000.0,
			"steering_movement_ms": float(steering_movement_usec) / 1000.0,
			"separation_ms": float(separation_usec) / 1000.0,
			"safe_movement_ms": float(safe_movement_usec) / 1000.0,
			"resource_action_ms": float(resource_action_usec) / 1000.0,
			"movement_reproduction_ms": float(movement_reproduction_usec) / 1000.0,
			"total_ms": float(total_usec) / 1000.0,
			"processed_creatures": _step_snapshot.size(),
			"brain_updates": _neural_snapshot.size(),
			"spatial_index_rebuilt": spatial_index_rebuilt,
			"behavior_evaluations": _behavior_controller.get_goal_evaluations(),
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

func relocate(world: WorldGrid, member_id: int, cell: Vector2i) -> bool:
	if world == null or not world.is_walkable_at(cell.x, cell.y):
		return false
	for member in creatures:
		if member.id == member_id and member.alive:
			var previous: Vector2 = member.position
			member.position = Vector2(cell) + Vector2(0.5, 0.5)
			if _creature_buckets_current:
				_move_creature_bucket(member, previous)
			member.behavior_reevaluation_remaining = 0.0
			member.navigation_trace.clear()
			member.last_movement = Vector2.ZERO
			return true
	return false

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

func _resolve_safe_movement(
	p_creature: CreatureStateScript,
	p_world: WorldGrid,
	p_direction: Vector2,
	p_distance: float
) -> bool:
	_last_safe_movement_position = p_creature.position
	_last_safe_movement_direction = p_direction
	_last_safe_movement_energy_factor = 1.0
	_last_safe_movement_blocked_reason = &"none"
	if (
		p_creature.resting
		or p_distance <= 0.0
	):
		return false

	var navigation_grid: NavigationGridScript = (
		_navigation_fields.get_navigation_grid()
	)
	var capacity: float = p_creature.genome.get_swimming_capacity()
	var direction: Vector2 = (
		p_direction.normalized()
		if p_direction.length_squared() > 0.000001
		else Vector2.ZERO
	)
	var current_cell: Vector2i = Vector2i(
		floori(p_creature.position.x),
		floori(p_creature.position.y)
	)
	var current_sample: Vector3 = navigation_grid.get_movement_sample(
		current_cell.x,
		current_cell.y,
		capacity
	)
	if current_sample.x <= 0.0:
		var best_escape: Vector2i = NavigationFieldSystemScript.INVALID_CELL
		var best_escape_alignment: float = -INF
		var best_escape_sample: Vector3 = Vector3.ZERO
		for offset: Vector2i in NavigationGridScript.NEIGHBOR_OFFSETS:
			var candidate_cell: Vector2i = current_cell + offset
			if not navigation_grid.is_escape_step_traversable(
				current_cell,
				candidate_cell,
				capacity
			):
				continue
			var escape_direction: Vector2 = Vector2(
				float(candidate_cell.x) + 0.5 - p_creature.position.x,
				float(candidate_cell.y) + 0.5 - p_creature.position.y
			).normalized()
			var alignment: float = direction.dot(escape_direction)
			if alignment <= best_escape_alignment + 0.000001:
				continue
			best_escape_alignment = alignment
			best_escape = candidate_cell
			best_escape_sample = navigation_grid.get_movement_sample(
				candidate_cell.x,
				candidate_cell.y,
				capacity
			)
		if best_escape != NavigationFieldSystemScript.INVALID_CELL:
			var escape_direction: Vector2 = Vector2(
				float(best_escape.x) + 0.5 - p_creature.position.x,
				float(best_escape.y) + 0.5 - p_creature.position.y
			).normalized()
			_last_safe_movement_position = (
				p_creature.position
				+ escape_direction
				* p_distance
				* best_escape_sample.x
			)
			_last_safe_movement_direction = escape_direction
			_last_safe_movement_energy_factor = best_escape_sample.y
			_last_safe_movement_blocked_reason = &"none"
			return true

	if direction.length_squared() <= 0.000001:
		return false

	var initial_target: Vector2 = p_creature.position + direction * p_distance
	if _safe_step_toward(
		p_creature.position,
		initial_target,
		direction,
		navigation_grid,
		capacity,
		p_distance
	):
		return true

	var best_score: float = -INF
	var best_direction: Vector2 = Vector2.ZERO
	for offset: Vector2i in NavigationGridScript.NEIGHBOR_OFFSETS:
		var next_cell: Vector2i = current_cell + offset
		var candidate_direction: Vector2 = Vector2(
			float(next_cell.x) + 0.5 - p_creature.position.x,
			float(next_cell.y) + 0.5 - p_creature.position.y
		).normalized()
		var score: float = direction.dot(candidate_direction)
		if score <= best_score + 0.000001:
			continue
		if not navigation_grid.is_step_traversable(
			current_cell,
			next_cell,
			capacity
		):
			continue
		best_score = score
		best_direction = candidate_direction

	if best_direction.length_squared() > 0.000001:
		var alternate_target: Vector2 = (
			p_creature.position + best_direction * p_distance
		)
		if _safe_step_toward(
			p_creature.position,
			alternate_target,
			best_direction,
			navigation_grid,
			capacity,
			p_distance
		):
			return true

	return false

func _safe_step_toward(
	p_from: Vector2,
	p_target: Vector2,
	p_direction: Vector2,
	p_navigation_grid: NavigationGridScript,
	p_swimming_capacity: float,
	p_distance: float
) -> bool:
	var from_cell: Vector2i = Vector2i(floori(p_from.x), floori(p_from.y))
	var target_cell: Vector2i = Vector2i(
		floori(p_target.x),
		floori(p_target.y)
	)
	var world: WorldGrid = (
		p_navigation_grid.world
		if p_navigation_grid != null
		else null
	)
	if (
		world == null
		or not world.in_bounds(target_cell.x, target_cell.y)
	):
		_last_safe_movement_blocked_reason = &"out_of_bounds"
		return false

	var target_sample: Vector3 = p_navigation_grid.get_movement_sample(
		target_cell.x,
		target_cell.y,
		p_swimming_capacity
	)
	var traversable: bool = (
		target_sample.x > 0.0
		and (
			target_cell == from_cell
			or p_navigation_grid.is_step_traversable(
				from_cell,
				target_cell,
				p_swimming_capacity
			)
		)
	)
	if not traversable:
		_last_safe_movement_blocked_reason = (
			p_navigation_grid.blocked_reason_name(
				int(target_sample.z)
			)
			if target_sample.x <= 0.0
			else &"corner_cut_blocked"
		)
		return false

	var speed_factor: float = target_sample.x
	var energy_cost_factor: float = target_sample.y
	var adjusted_target: Vector2 = (
		p_from
		+ p_direction.normalized() * p_distance * speed_factor
	)
	var adjusted_cell: Vector2i = Vector2i(
		floori(adjusted_target.x),
		floori(adjusted_target.y)
	)
	if not world.in_bounds(adjusted_cell.x, adjusted_cell.y):
		_last_safe_movement_blocked_reason = &"out_of_bounds"
		return false
	var adjusted_traversable: bool = adjusted_cell == target_cell
	if not adjusted_traversable:
		var adjusted_sample: Vector3 = p_navigation_grid.get_movement_sample(
			adjusted_cell.x,
			adjusted_cell.y,
			p_swimming_capacity
		)
		adjusted_traversable = (
			adjusted_sample.x > 0.0
			and (
				adjusted_cell == from_cell
				or p_navigation_grid.is_step_traversable(
					from_cell,
					adjusted_cell,
					p_swimming_capacity
				)
			)
		)
		energy_cost_factor = adjusted_sample.y
		if not adjusted_traversable:
			_last_safe_movement_blocked_reason = (
				p_navigation_grid.blocked_reason_name(
					int(adjusted_sample.z)
				)
				if adjusted_sample.x <= 0.0
				else &"corner_cut_blocked"
			)
			return false
	_last_safe_movement_position = adjusted_target
	_last_safe_movement_direction = p_direction.normalized()
	_last_safe_movement_blocked_reason = &"none"
	_last_safe_movement_energy_factor = energy_cost_factor
	return true

func _apply_local_separation(
	p_creature: CreatureStateScript,
	p_direction: Vector2
) -> Vector2:
	if (
		p_direction.length_squared() <= 0.000001
		or _bucket_count <= 1
		or not _creature_buckets_current
	):
		return p_direction
	var direction: Vector2 = p_direction.normalized()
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
	var repulsion: Vector2 = Vector2.ZERO
	var local_x: float = p_creature.position.x - float(
		bucket_x * CREATURE_BUCKET_SIZE
	)
	var local_y: float = p_creature.position.y - float(
		bucket_y * CREATURE_BUCKET_SIZE
	)
	var minimum_bucket_x: int = bucket_x
	var maximum_bucket_x: int = bucket_x
	var minimum_bucket_y: int = bucket_y
	var maximum_bucket_y: int = bucket_y
	if local_x <= LOCAL_SEPARATION_RADIUS:
		minimum_bucket_x = maxi(bucket_x - 1, 0)
	if local_x >= CREATURE_BUCKET_SIZE - LOCAL_SEPARATION_RADIUS:
		maximum_bucket_x = mini(bucket_x + 1, _bucket_columns - 1)
	if local_y <= LOCAL_SEPARATION_RADIUS:
		minimum_bucket_y = maxi(bucket_y - 1, 0)
	if local_y >= CREATURE_BUCKET_SIZE - LOCAL_SEPARATION_RADIUS:
		maximum_bucket_y = mini(bucket_y + 1, _bucket_rows - 1)
	for neighbor_y in range(
		minimum_bucket_y,
		maximum_bucket_y + 1
	):
		for neighbor_x in range(
			minimum_bucket_x,
			maximum_bucket_x + 1
		):
			var bucket: Array = _creature_buckets[
				neighbor_y * _bucket_columns + neighbor_x
			]
			for other_value: Variant in bucket:
				var other: CreatureStateScript = (
					other_value as CreatureStateScript
				)
				if other == null or other == p_creature or not other.alive:
					continue
				var away: Vector2 = p_creature.position - other.position
				var distance: float = away.length()
				if (
					distance <= 0.000001
					or distance >= LOCAL_SEPARATION_RADIUS
				):
					continue
				var proximity: float = (
					1.0 - distance / LOCAL_SEPARATION_RADIUS
				)
				repulsion += away.normalized() * proximity * proximity
	var combined: Vector2 = direction + (
		repulsion.normalized() * LOCAL_SEPARATION_WEIGHT
		if repulsion.length_squared() > 0.000001
		else Vector2.ZERO
	)
	if combined.length_squared() <= 0.000001:
		return repulsion.normalized()
	return combined.normalized()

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

func _find_partner_for_reproduction(
	p_parent: CreatureStateScript,
	p_partner_id: int = -1
) -> CreatureStateScript:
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
				if p_partner_id >= 0 and candidate.id != p_partner_id:
					continue
				if candidate.genome.sex == p_parent.genome.sex:
					continue
				if candidate.reproduction_cooldown > 0.0:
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
	forced: bool = false,
	p_partner_id: int = -1
) -> CreatureStateScript:
	_last_reproduction_partner = null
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
	var bucket: int = p_parent.spatial_bucket_index
	if bucket < 0 or bucket >= _bucket_count or not _creature_buckets[bucket].has(p_parent):
		return null

	var partner: CreatureStateScript = null
	if not forced:
		partner = _find_partner_for_reproduction(p_parent, p_partner_id)
		if partner == null:
			return null
		lineages.record_encounter(p_parent, partner)
		var chance: float = minf(1.0, MATING_RATE_PER_SECOND * maxf(delta, 0.0) * lineages.compatibility(p_parent, partner))
		if _rng.randf() >= chance:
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
		_last_reproduction_partner = partner
		child.energy = 48.0
		child.thirst = 10.0
		child.hunger = 20.0
		child.tiredness = 18.0
		child.parent_a_id = p_parent.id
		child.parent_b_id = partner.id if partner != null else -1
		p_parent.offspring_count += 1
		if partner != null:
			partner.offspring_count += 1
		birth_count += 1
		lineages.record_birth(child, p_parent, partner, p_world, simulation_step)
		_record_successful_action(
			p_parent,
			MemoryTypesScript.MemoryKind.MATE,
			p_parent.position,
			1.0
		)
		if partner != null:
			_record_successful_action(
				partner,
				MemoryTypesScript.MemoryKind.MATE,
				partner.position,
				1.0
			)
		creature_born.emit()
	return child

func _record_successful_action(
	p_creature: CreatureStateScript,
	p_kind: int,
	p_position: Vector2,
	p_evidence: float
) -> bool:
	if p_creature == null or not p_creature.alive:
		return false
	var memory_recorded: bool = _behavior_controller.record_action_success(
		p_creature,
		p_kind,
		p_position,
		p_evidence
	)
	var territory_recorded: bool = territory_system.queue_successful_visit(
		p_creature.id,
		p_position,
		clampf(
			p_evidence if is_finite(p_evidence) else 0.0,
			0.01,
			1.0
		)
	)
	return memory_recorded and territory_recorded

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
			territory_system.remove_owner(creature.id)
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
