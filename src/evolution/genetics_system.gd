class_name GeneticsSystem
extends RefCounted

const GenomeScript = preload("res://src/evolution/genome.gd")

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
