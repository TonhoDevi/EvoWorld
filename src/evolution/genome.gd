class_name Genome
extends RefCounted

const PhenotypeScript = preload("res://src/evolution/phenotype/phenotype.gd")

const INPUT_COUNT: int = 16
const HIDDEN_COUNT: int = 6
const OUTPUT_COUNT: int = 4
const SWIMMING_CAPACITY_MIN: float = 0.0
const SWIMMING_CAPACITY_MAX: float = 1.0
const _PHENOTYPE_RANDOMIZATION_SALT: int = 0x5A17C93D
const _PHENOTYPE_MUTATION_SALT: int = 0x35D4A7B1
const _SWIMMING_RANDOMIZATION_SALT: int = 0x49A6C31F
const _SWIMMING_MUTATION_SALT: int = 0x1D8E6B57
const _SWIMMING_MUTATION_DELTA_SCALE: float = 0.25
const _SWIMMING_MUTATION_DELTA_MAX: float = 0.10

var input_weights: PackedFloat32Array = PackedFloat32Array()
var input_biases: PackedFloat32Array = PackedFloat32Array()
var output_weights: PackedFloat32Array = PackedFloat32Array()
var output_biases: PackedFloat32Array = PackedFloat32Array()
var speed: float = 1.0
var metabolism: float = 0.9
var perception: float = 1.0
var sex: float = 1.0
var lifespan: float = 70.0
var disease_resistance: float = 1.0
var rest_efficiency: float = 1.0
var swimming_capacity: float = SWIMMING_CAPACITY_MIN:
	set(value):
		swimming_capacity = _bounded_swimming_capacity(value)
var phenotype: PhenotypeScript = PhenotypeScript.new()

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
		phenotype.randomize(
			PhenotypeScript.fork_rng(p_rng, _PHENOTYPE_RANDOMIZATION_SALT)
		)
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
	sex = float(p_rng.randi_range(0, 1))
	lifespan = p_rng.randf_range(55.0, 90.0)
	disease_resistance = p_rng.randf_range(0.7, 1.35)
	rest_efficiency = p_rng.randf_range(0.75, 1.25)
	_randomize_swimming_capacity(p_rng)

func clone() -> Genome:
	var copy: Genome = Genome.new(null, false)
	copy.input_weights = input_weights.duplicate()
	copy.input_biases = input_biases.duplicate()
	copy.output_weights = output_weights.duplicate()
	copy.output_biases = output_biases.duplicate()
	copy.speed = speed
	copy.metabolism = metabolism
	copy.perception = perception
	copy.sex = sex
	copy.lifespan = lifespan
	copy.disease_resistance = disease_resistance
	copy.rest_efficiency = rest_efficiency
	copy.swimming_capacity = swimming_capacity
	copy.phenotype = get_phenotype().clone()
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
	if p_rng.randf() < mutation_rate:
		lifespan = clampf(lifespan + p_rng.randf_range(-4.0, 4.0), 45.0, 110.0)
	if p_rng.randf() < mutation_rate:
		disease_resistance = clampf(disease_resistance + p_rng.randf_range(-0.10, 0.10), 0.45, 1.75)
	if p_rng.randf() < mutation_rate:
		rest_efficiency = clampf(rest_efficiency + p_rng.randf_range(-0.08, 0.08), 0.55, 1.45)

	get_phenotype().mutate(
		PhenotypeScript.fork_rng(p_rng, _PHENOTYPE_MUTATION_SALT),
		mutation_rate,
		strength
	)
	_mutate_swimming_capacity(p_rng, mutation_rate, strength)

func get_swimming_capacity() -> float:
	return swimming_capacity

func capture_swimming_data() -> Dictionary:
	return {"swimming_capacity": swimming_capacity}

func apply_swimming_data(p_data: Dictionary) -> void:
	var value: Variant = p_data.get(
		"swimming_capacity",
		SWIMMING_CAPACITY_MIN
	)
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		value = SWIMMING_CAPACITY_MIN
	swimming_capacity = float(value)

func get_phenotype() -> PhenotypeScript:
	if phenotype == null:
		phenotype = PhenotypeScript.new()
	return phenotype

func capture_phenotype() -> Dictionary:
	return get_phenotype().to_data()

func apply_phenotype(p_data: Dictionary) -> void:
	phenotype = PhenotypeScript.from_data(p_data)

func _randomize_swimming_capacity(p_rng: RandomNumberGenerator) -> void:
	var swimming_rng: RandomNumberGenerator = PhenotypeScript.fork_rng(
		p_rng,
		_SWIMMING_RANDOMIZATION_SALT
	)
	swimming_capacity = swimming_rng.randf_range(
		SWIMMING_CAPACITY_MIN,
		SWIMMING_CAPACITY_MAX
	)

func _mutate_swimming_capacity(
	p_rng: RandomNumberGenerator,
	p_mutation_rate: float,
	p_strength: float
) -> void:
	var swimming_rng: RandomNumberGenerator = PhenotypeScript.fork_rng(
		p_rng,
		_SWIMMING_MUTATION_SALT
	)
	var safe_rate: float = (
		p_mutation_rate if is_finite(p_mutation_rate) else 0.0
	)
	var rate: float = clampf(safe_rate, 0.0, 1.0)
	if swimming_rng.randf() >= rate:
		return

	var safe_strength: float = p_strength if is_finite(p_strength) else 0.0
	var amplitude: float = minf(
		maxf(safe_strength, 0.0) * _SWIMMING_MUTATION_DELTA_SCALE,
		_SWIMMING_MUTATION_DELTA_MAX
	)
	if amplitude <= 0.0:
		return
	swimming_capacity += swimming_rng.randf_range(-amplitude, amplitude)

static func _bounded_swimming_capacity(p_value: float) -> float:
	if not is_finite(p_value):
		return SWIMMING_CAPACITY_MIN
	return clampf(
		p_value,
		SWIMMING_CAPACITY_MIN,
		SWIMMING_CAPACITY_MAX
	)
