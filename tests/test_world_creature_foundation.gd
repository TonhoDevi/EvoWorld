extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const SensorSystemScript = preload("res://src/evolution/sensor_system.gd")
const NeuralControllerScript = preload("res://src/evolution/neural_controller.gd")
const FixedStepClockScript = preload("res://src/core/fixed_step_clock.gd")

var _failures: int = 0
var _passed: int = 0

func _initialize() -> void:
	_run()

func _run() -> void:
	_test_world_determinism_and_resources()
	_test_fixed_step_and_population()
	_test_creature_lifecycle_limits()
	_test_normalized_sensors_and_neural_output()
	print(
		"World creature foundation: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)

func _test_world_determinism_and_resources() -> void:
	var world_one: WorldGridScript = WorldGridScript.new(32, 32, 4242, "temperate")
	var world_two: WorldGridScript = WorldGridScript.new(32, 32, 4242, "temperate")

	_check(
		_packed_bytes_equal(world_one.terrain, world_two.terrain),
		"same seed produces identical terrain"
	)
	_check(
		_packed_float_equal(world_one.height_field, world_two.height_field),
		"same seed produces identical height"
	)
	_check(
		world_one.is_ocean_at_position(Vector2(0.5, 16.0)),
		"world border remains ocean"
	)
	_check(
		world_one.get_resource_capacity_at_position(Vector2(16.5, 16.5)) >= 0.0,
		"resource capacity is bounded"
	)

	world_one.remove_water_at(16, 16)
	world_one.add_food_at(16, 16, 3.0)
	var consumed: float = world_one.consume_food_at_position(Vector2(16.2, 16.2), 1.0)
	_check(absf(consumed - 1.0) < 0.001, "food consumption uses requested amount")

	world_one.step(1.0)
	var finite_food: bool = true
	for amount: float in world_one.food:
		if not is_finite(amount) or amount < 0.0:
			finite_food = false
			break
	_check(finite_food, "world resource fields remain finite")

func _test_fixed_step_and_population() -> void:
	var clock: FixedStepClockScript = FixedStepClockScript.new()
	clock.set_time_scale(4.0)
	_check(clock.advance(0.25) == 10, "fixed clock advances 4x in fixed steps")
	clock.set_running(false)
	_check(clock.advance(1.0) == 0, "paused clock produces no steps")

	var world: WorldGridScript = WorldGridScript.new(32, 32, 4242, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(4242, 20, 25)
	creatures.spawn_initial_population(world, 20)
	_check(creatures.get_population() == 20, "initial creature population is created")
	for i in range(10):
		creatures.step(world, 0.1)
	_check(creatures.get_population() <= 25, "creature population stays under cap")

	for creature: CreatureStateScript in creatures.creatures:
		if creature.alive:
			_check(world.in_bounds(floori(creature.position.x), floori(creature.position.y)), "creature stays inside grid")

func _test_creature_lifecycle_limits() -> void:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 8181, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(8181, 2, 25)
	creatures.spawn_initial_population(world, 2)
	var creature: CreatureStateScript = creatures.creatures[0]

	creature.age = creature.genome.lifespan * 0.90
	_check(creatures.get_life_stage(creature) == "Old", "old creature reaches old life stage")

	creature.energy = 0.001
	world.remove_water_at(floori(creature.position.x), floori(creature.position.y))
	world.add_food_at(floori(creature.position.x), floori(creature.position.y), 0.0)
	creatures.step(world, 0.1)
	_check(not creature.alive or creature.energy >= 0.0, "creature energy never becomes negative")

func _test_normalized_sensors_and_neural_output() -> void:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 777, "temperate")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var genome: GenomeScript = GenomeScript.new(rng, true)
	var creature: CreatureStateScript = CreatureStateScript.new(
		1,
		Vector2(12.0, 12.0),
		genome,
		0
	)
	creature.hunger = 45.0
	creature.thirst = 60.0
	creature.tiredness = 70.0

	var observations: PackedFloat32Array = SensorSystemScript.new().build_observations(creature, world)
	_check(observations.size() == genome.INPUT_COUNT, "sensor vector matches neural input count")

	var normalized: bool = true
	for value: float in observations:
		if value < -1.0 or value > 1.0:
			normalized = false
			break
	_check(normalized, "all sensor values stay normalized")

	var hidden: PackedFloat32Array = PackedFloat32Array()
	hidden.resize(genome.HIDDEN_COUNT)
	hidden.fill(0.0)
	var first_hidden: PackedFloat32Array = hidden.duplicate()
	var first: Vector4 = NeuralControllerScript.new().evaluate_full(genome, observations, first_hidden)
	var second_hidden: PackedFloat32Array = hidden.duplicate()
	var second: Vector4 = NeuralControllerScript.new().evaluate_full(genome, observations, second_hidden)
	_check(first == second, "neural decisions are deterministic for equal observations")
	_check(
		first.x >= -1.0 and first.x <= 1.0
		and first.y >= -1.0 and first.y <= 1.0
		and first.z >= 0.0 and first.z <= 1.0
		and first.w >= 0.0 and first.w <= 1.0,
		"neural outputs remain in valid ranges"
	)

func _packed_bytes_equal(p_a: PackedByteArray, p_b: PackedByteArray) -> bool:
	if p_a.size() != p_b.size():
		return false
	for i in range(p_a.size()):
		if p_a[i] != p_b[i]:
			return false
	return true

func _packed_float_equal(p_a: PackedFloat32Array, p_b: PackedFloat32Array) -> bool:
	if p_a.size() != p_b.size():
		return false
	for i in range(p_a.size()):
		if p_a[i] != p_b[i]:
			return false
	return true
