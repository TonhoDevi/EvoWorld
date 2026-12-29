class_name NeuralController
extends RefCounted

const GenomeScript = preload("res://src/evolution/genome.gd")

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
