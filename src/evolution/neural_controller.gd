class_name NeuralController
extends RefCounted

const GenomeScript = preload("res://src/evolution/genome.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const RECURRENCE: float = 0.28

func evaluate_batch(p_creatures: Array[CreatureStateScript]) -> void:
	for creature in p_creatures:
		if creature == null or not creature.alive:
			continue
		creature.neural_decision = evaluate_full(
			creature.genome,
			creature.observations,
			creature.hidden_state
		)

func evaluate_full(p_genome: GenomeScript, p_observations: PackedFloat32Array, p_hidden: PackedFloat32Array) -> Vector4:
	if p_genome == null:
		return Vector4.ZERO

	if p_hidden.size() != p_genome.HIDDEN_COUNT:
		p_hidden.resize(p_genome.HIDDEN_COUNT)
		p_hidden.fill(0.0)

	var input_weights: PackedFloat32Array = p_genome.input_weights
	var input_biases: PackedFloat32Array = p_genome.input_biases
	var sum_0: float = input_biases[0]
	var sum_1: float = input_biases[1]
	var sum_2: float = input_biases[2]
	var sum_3: float = input_biases[3]
	var sum_4: float = input_biases[4]
	var sum_5: float = input_biases[5]
	for input_index in range(mini(p_observations.size(), p_genome.INPUT_COUNT)):
		var weight_index: int = input_index * p_genome.HIDDEN_COUNT
		var observation: float = p_observations[input_index]
		sum_0 += observation * input_weights[weight_index]
		sum_1 += observation * input_weights[weight_index + 1]
		sum_2 += observation * input_weights[weight_index + 2]
		sum_3 += observation * input_weights[weight_index + 3]
		sum_4 += observation * input_weights[weight_index + 4]
		sum_5 += observation * input_weights[weight_index + 5]
	p_hidden[0] = tanh(sum_0 + RECURRENCE * p_hidden[0])
	p_hidden[1] = tanh(sum_1 + RECURRENCE * p_hidden[1])
	p_hidden[2] = tanh(sum_2 + RECURRENCE * p_hidden[2])
	p_hidden[3] = tanh(sum_3 + RECURRENCE * p_hidden[3])
	p_hidden[4] = tanh(sum_4 + RECURRENCE * p_hidden[4])
	p_hidden[5] = tanh(sum_5 + RECURRENCE * p_hidden[5])

	var output_weights: PackedFloat32Array = p_genome.output_weights
	var output_biases: PackedFloat32Array = p_genome.output_biases
	var output_0: float = output_biases[0]
	var output_1: float = output_biases[1]
	var output_2: float = output_biases[2]
	var output_3: float = output_biases[3]
	for hidden_index in range(p_genome.HIDDEN_COUNT):
		var hidden_value: float = p_hidden[hidden_index]
		var output_weight_index: int = hidden_index * p_genome.OUTPUT_COUNT
		output_0 += hidden_value * output_weights[output_weight_index]
		output_1 += hidden_value * output_weights[output_weight_index + 1]
		output_2 += hidden_value * output_weights[output_weight_index + 2]
		output_3 += hidden_value * output_weights[output_weight_index + 3]

	return Vector4(
		tanh(output_0),
		tanh(output_1),
		1.0 / (1.0 + exp(-output_2)),
		1.0 / (1.0 + exp(-output_3))
	)

func evaluate(p_genome: GenomeScript, p_observations: PackedFloat32Array) -> Vector2:
	if p_genome == null:
		return Vector2.ZERO

	var hidden: PackedFloat32Array = PackedFloat32Array()
	hidden.resize(p_genome.HIDDEN_COUNT)

	for hidden_index in range(p_genome.HIDDEN_COUNT):
		var sum: float = p_genome.input_biases[hidden_index]
		for input_index in range(mini(p_observations.size(), p_genome.INPUT_COUNT)):
			var weight_index: int = input_index * p_genome.HIDDEN_COUNT + hidden_index
			sum += p_observations[input_index] * p_genome.input_weights[weight_index]
		hidden[hidden_index] = tanh(sum)

	var output: Vector2 = Vector2(
		p_genome.output_biases[0],
		p_genome.output_biases[1]
	)

	for hidden_index in range(p_genome.HIDDEN_COUNT):
		output.x += hidden[hidden_index] * p_genome.output_weights[hidden_index * 2]
		output.y += hidden[hidden_index] * p_genome.output_weights[hidden_index * 2 + 1]

	output.x = tanh(output.x)
	output.y = tanh(output.y)
	return output.limit_length(1.0)
