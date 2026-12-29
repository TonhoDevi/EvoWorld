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
	creatures.append(creature)
	next_id += 1
	return creature

func spawn_initial_population(p_world: WorldGrid, p_count: int) -> void:
	if p_world == null:
		return

	creatures.clear()
	next_id = 1
	for i in range(maxi(p_count, 0)):
		var position: Vector2 = _find_spawn_position(p_world)
		spawn_creature(position, 0, null)

func _find_spawn_position(p_world: WorldGrid) -> Vector2:
	for attempt in range(100):
		var position: Vector2 = Vector2(
			_rng.randf_range(1.0, float(p_world.width - 2)),
			_rng.randf_range(1.0, float(p_world.height - 2))
		)
		if not p_world.is_water_at_position(position):
			return position
	return Vector2(float(p_world.width) * 0.5, float(p_world.height) * 0.5)

func step(p_world: WorldGrid, delta: float) -> void:
	if p_world == null:
		return

	var effective_delta: float = maxf(delta, 0.0)
	var snapshot: Array[CreatureStateScript] = creatures.duplicate()

	for creature_index in range(snapshot.size()):
		var creature: CreatureStateScript = snapshot[creature_index]
		if not creature.alive:
			continue

		creature.age += effective_delta
		creature.reproduction_cooldown = maxf(creature.reproduction_cooldown - effective_delta, 0.0)

		var energy_cost: float = 0.018 * creature.genome.metabolism * effective_delta
		var thirst_gain: float = 0.9 * effective_delta
		creature.energy = maxf(creature.energy - energy_cost, 0.0)
		creature.thirst = minf(creature.thirst + thirst_gain, 100.0)

		if p_world.is_water_at_position(creature.position):
			creature.thirst = maxf(creature.thirst - 12.0 * effective_delta, 0.0)

		var observations: PackedFloat32Array = _sensor_system.build_observations(creature, p_world)
		var direction: Vector2 = _neural_controller.evaluate(creature.genome, observations)
		if direction.length_squared() > 0.0001:
			direction = direction.normalized()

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
		var target: Vector2 = creature.position + direction * speed * effective_delta

		var target_x: int = floori(target.x)
		var target_y: int = floori(target.y)
		if p_world.in_bounds(target_x, target_y) and not p_world.is_water_at_position(target):
			creature.position = target
		else:
			creature.wander_angle = creature.wander_angle + PI

		var consumed: float = p_world.consume_food_at_position(creature.position, 0.48 * effective_delta)
		if consumed > 0.0:
			creature.energy = minf(creature.energy + consumed * 8.0, 100.0)
			creature.food_obtained += consumed
			food_obtained_total += consumed

		try_reproduce(creature, p_world, effective_delta, false)

		if creature.energy <= 0.0 or creature.thirst >= 100.0 or creature.age >= 70.0:
			creature.alive = false
			death_count += 1
			creature_died.emit()

	_remove_dead()

func try_reproduce(
	p_parent: CreatureStateScript,
	p_world: WorldGrid,
	delta: float,
	forced: bool = false
) -> CreatureStateScript:
	if p_parent == null or not p_parent.alive or p_world == null:
		return null
	if creatures.size() >= max_population:
		return null
	if p_parent.reproduction_cooldown > 0.0:
		return null
	if p_parent.age < 8.0 or p_parent.energy < 75.0 or p_parent.thirst >= 45.0:
		return null

	var chance: float = 0.035 * maxf(delta, 0.0)
	if not forced and _rng.randf() >= chance:
		return null

	var child_position: Vector2 = Vector2.ZERO
	for attempt in range(12):
		var angle: float = _rng.randf_range(-PI, PI)
		var distance: float = _rng.randf_range(0.8, 1.8)
		var candidate: Vector2 = p_parent.position + Vector2.from_angle(angle) * distance
		var candidate_x: int = floori(candidate.x)
		var candidate_y: int = floori(candidate.y)
		if p_world.in_bounds(candidate_x, candidate_y) and not p_world.is_water_at_position(candidate):
			child_position = candidate
			break

	if child_position == Vector2.ZERO:
		return null

	p_parent.energy = maxf(p_parent.energy - 24.0, 0.0)
	p_parent.reproduction_cooldown = 10.0

	var child_genome: GenomeScript = _genetics.inherit(p_parent.genome, _mutation_enabled)
	var child: CreatureStateScript = spawn_creature(
		child_position,
		p_parent.generation + 1,
		child_genome
	)
	if child != null:
		child.energy = 48.0
		child.thirst = 10.0
		birth_count += 1
		creature_born.emit()
	return child

func _remove_dead() -> void:
	var living: Array[CreatureStateScript] = []
	for creature in creatures:
		if creature.alive:
			living.append(creature)
	creatures = living

func get_population() -> int:
	return creatures.size()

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
