class_name Genome
extends RefCounted

const INPUT_COUNT: int = 8
const HIDDEN_COUNT: int = 6
const OUTPUT_COUNT: int = 2

var input_weights: PackedFloat32Array = PackedFloat32Array()
var input_biases: PackedFloat32Array = PackedFloat32Array()
var output_weights: PackedFloat32Array = PackedFloat32Array()
var output_biases: PackedFloat32Array = PackedFloat32Array()
var speed: float = 1.0
var metabolism: float = 0.9
var perception: float = 1.0

func _init(p_rng: RandomNumberGenerator = null, randomize: bool = true) -> void:
	input_weights.resize(INPUT_COUNT * HIDDEN_COUNT)
	input_biases.resize(HIDDEN_COUNT)
	output_weights.resize(HIDDEN_COUNT * OUTPUT_COUNT)
	output_biases.resize(OUTPUT_COUNT)

	if randomize:
		if p_rng == null:
			p_rng = RandomNumberGenerator.new()
			p_rng.randomize()
		_randomize(p_rng)
	else:
		_fill_with_zeros()

func _fill_with_zeros() -> void:
	for i in range(input_weights.size()):
		input_weights[i] = 0.0
	for i in range(input_biases.size()):
		input_biases[i] = 0.0
	for i in range(output_weights.size()):
		output_weights[i] = 0.0
	for i in range(output_biases.size()):
		output_biases[i] = 0.0

func _randomize(p_rng: RandomNumberGenerator) -> void:
	for i in range(input_weights.size()):
		input_weights[i] = p_rng.randf_range(-0.8, 0.8)
	for i in range(input_biases.size()):
		input_biases[i] = p_rng.randf_range(-0.3, 0.3)
	for i in range(output_weights.size()):
		output_weights[i] = p_rng.randf_range(-0.8, 0.8)
	for i in range(output_biases.size()):
		output_biases[i] = p_rng.randf_range(-0.3, 0.3)

	speed = p_rng.randf_range(0.8, 1.25)
	metabolism = p_rng.randf_range(0.75, 1.15)
	perception = p_rng.randf_range(0.8, 1.25)

func clone() -> Genome:
	var copy: Genome = Genome.new(null, false)
	copy.input_weights = input_weights.duplicate()
	copy.input_biases = input_biases.duplicate()
	copy.output_weights = output_weights.duplicate()
	copy.output_biases = output_biases.duplicate()
	copy.speed = speed
	copy.metabolism = metabolism
	copy.perception = perception
	return copy

func mutate(p_rng: RandomNumberGenerator, mutation_rate: float = 0.08, strength: float = 0.22) -> void:
	var arrays: Array[PackedFloat32Array] = [
		input_weights,
		input_biases,
		output_weights,
		output_biases,
	]

	for array_index in range(arrays.size()):
		for i in range(arrays[array_index].size()):
			if p_rng.randf() < mutation_rate:
				arrays[array_index][i] += p_rng.randf_range(-strength, strength)

	if p_rng.randf() < mutation_rate:
		speed = clampf(speed + p_rng.randf_range(-0.08, 0.08), 0.65, 1.5)
	if p_rng.randf() < mutation_rate:
		metabolism = clampf(metabolism + p_rng.randf_range(-0.08, 0.08), 0.55, 1.35)
	if p_rng.randf() < mutation_rate:
		perception = clampf(perception + p_rng.randf_range(-0.08, 0.08), 0.65, 1.5)
