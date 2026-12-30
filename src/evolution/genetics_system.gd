class_name GeneticsSystem
extends RefCounted

const GenomeScript = preload("res://src/evolution/genome.gd")
const PhenotypeScript = preload("res://src/evolution/phenotype/phenotype.gd")

const _PHENOTYPE_CROSSOVER_SALT: int = 0x6D2B79F5
const _SWIMMING_CROSSOVER_SALT: int = 0x73C5A1E9

var mutation_rate: float = 0.10
var mutation_strength: float = 0.20
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init(p_seed: int = 1, p_mutation_rate: float = 0.10, p_mutation_strength: float = 0.20) -> void:
	_rng.seed = p_seed
	mutation_rate = clampf(p_mutation_rate, 0.0, 1.0)
	mutation_strength = maxf(p_mutation_strength, 0.0)

func create_random_genome() -> GenomeScript:
	return GenomeScript.new(_rng, true)

func inherit(parent_genome: GenomeScript, p_mutate: bool = true) -> GenomeScript:
	if parent_genome == null:
		return create_random_genome()

	var child_genome: GenomeScript = parent_genome.clone()
	if p_mutate:
		child_genome.mutate(_rng, mutation_rate, mutation_strength)
	return child_genome

func cross(a: GenomeScript, b: GenomeScript, p_mutate: bool = true) -> GenomeScript:
	if a == null:
		return inherit(b, p_mutate)
	if b == null:
		return inherit(a, p_mutate)

	var child_genome: GenomeScript = a.clone()
	child_genome.input_weights = a.input_weights.duplicate()
	child_genome.input_biases = a.input_biases.duplicate()
	child_genome.output_weights = a.output_weights.duplicate()
	child_genome.output_biases = a.output_biases.duplicate()

	for i in range(child_genome.input_weights.size()):
		if _rng.randf() < 0.5:
			child_genome.input_weights[i] = b.input_weights[i]
	for i in range(child_genome.input_biases.size()):
		if _rng.randf() < 0.5:
			child_genome.input_biases[i] = b.input_biases[i]
	for i in range(child_genome.output_weights.size()):
		if _rng.randf() < 0.5:
			child_genome.output_weights[i] = b.output_weights[i]
	for i in range(child_genome.output_biases.size()):
		if _rng.randf() < 0.5:
			child_genome.output_biases[i] = b.output_biases[i]

	for trait_index in range(2):
		var use_b: bool = _rng.randf() < 0.5
		match trait_index:
			0:
				if use_b:
					child_genome.speed = b.speed
				else:
					child_genome.speed = a.speed
			1:
				if use_b:
					child_genome.metabolism = b.metabolism
				else:
					child_genome.metabolism = a.metabolism

	child_genome.perception = a.perception if _rng.randf() < 0.5 else b.perception
	child_genome.sex = float(_rng.randi_range(0, 1))
	child_genome.lifespan = lerpf(a.lifespan, b.lifespan, _rng.randf())
	child_genome.disease_resistance = lerpf(a.disease_resistance, b.disease_resistance, _rng.randf())
	child_genome.rest_efficiency = lerpf(a.rest_efficiency, b.rest_efficiency, _rng.randf())

	var swimming_rng: RandomNumberGenerator = PhenotypeScript.fork_rng(
		_rng,
		_SWIMMING_CROSSOVER_SALT
	)
	child_genome.swimming_capacity = lerpf(
		a.get_swimming_capacity(),
		b.get_swimming_capacity(),
		swimming_rng.randf()
	)
	child_genome.phenotype = PhenotypeScript.crossover(
		a.get_phenotype(),
		b.get_phenotype(),
		PhenotypeScript.fork_rng(_rng, _PHENOTYPE_CROSSOVER_SALT)
	)

	if p_mutate:
		child_genome.mutate(_rng, mutation_rate, mutation_strength)
	return child_genome
