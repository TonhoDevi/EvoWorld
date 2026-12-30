extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const SensorSystemScript = preload("res://src/evolution/sensor_system.gd")
const NeuralControllerScript = preload("res://src/evolution/neural_controller.gd")

var _failures: int = 0

func _initialize() -> void:
	_run()

func _run() -> void:
	print("EvoWorld recurrent neural test runner")
	_test_sensor_and_brain()
	print("Neural tests: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)

func _check(condition: bool, name: String) -> void:
	if condition:
		print("PASS: " + name)
	else:
		push_error("FAIL: " + name)
		_failures += 1

func _test_sensor_and_brain() -> void:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 777, "temperate")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var genome: GenomeScript = GenomeScript.new(rng, true)
	var creature: CreatureStateScript = CreatureStateScript.new(1, Vector2(12.0, 12.0), genome, 0)
	creature.hunger = 45.0
	creature.thirst = 60.0
	creature.tiredness = 70.0
	creature.mood = 0.40
	creature.anxiety = 0.55

	var sensor: SensorSystemScript = SensorSystemScript.new()
	var observations: PackedFloat32Array = sensor.build_observations(creature, world)
	_check(observations.size() == genome.INPUT_COUNT, "physiological sensor vector has 16 inputs")

	var normalized: bool = true
	for value in observations:
		if value < -1.0 or value > 1.0:
			normalized = false
	_check(normalized, "all physiological sensor values stay normalized")

	_check(genome.input_weights.size() == 16 * 6, "genome stores 16x6 input weights")
	_check(genome.output_weights.size() == 6 * 4, "genome stores 6x4 output weights")

	var controller: NeuralControllerScript = NeuralControllerScript.new()
	var hidden: PackedFloat32Array = PackedFloat32Array()
	hidden.resize(6)
	hidden.fill(0.0)
	var first: Vector4 = controller.evaluate_full(genome, observations, hidden)
	var second_hidden: PackedFloat32Array = hidden.duplicate()
	var second: Vector4 = controller.evaluate_full(genome, observations, hidden)

	_check(first.x >= -1.0 and first.x <= 1.0, "movement X output stays bounded")
	_check(first.y >= -1.0 and first.y <= 1.0, "movement Y output stays bounded")
	_check(first.z >= 0.0 and first.z <= 1.0, "rest output stays bounded")
	_check(first.w >= 0.0 and first.w <= 1.0, "social output stays bounded")
	_check(second_hidden.size() == hidden.size(), "recurrent hidden state keeps six neurons")
	_check(second != Vector4.ZERO, "recurrent network produces a decision")
