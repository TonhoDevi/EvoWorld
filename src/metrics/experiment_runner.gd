class_name ExperimentRunner
extends RefCounted

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")

func run_seed(
	p_seed: int,
	p_steps: int,
	p_mutation_enabled: bool = true,
	p_initial_population: int = 45
) -> Dictionary:
	var core: SimulationCoreScript = SimulationCoreScript.new(
		p_seed,
		48,
		48,
		p_initial_population,
		180
	)
	core.creatures.set_mutation_enabled(p_mutation_enabled)

	for i in range(maxi(p_steps, 0)):
		core.advance(0.1)

	var snapshot: Dictionary = core.get_population_snapshot()
	var efficiency: float = 0.0
	if core.step_count > 0:
		efficiency = float(snapshot.get("food_obtained", 0.0)) / float(core.step_count)

	var max_generation: int = 0
	for creature in core.creatures.creatures:
		max_generation = maxi(max_generation, creature.generation)

	snapshot["seed"] = p_seed
	snapshot["mutation_enabled"] = p_mutation_enabled
	snapshot["max_generation"] = max_generation
	snapshot["food_per_step"] = efficiency
	return snapshot

func compare_seeds(p_seeds: Array[int], p_steps: int) -> Dictionary:
	var evolved: Array[Dictionary] = []
	var baseline: Array[Dictionary] = []

	for seed in p_seeds:
		evolved.append(run_seed(seed, p_steps, true))
		baseline.append(run_seed(seed, p_steps, false))

	return {
		"seeds": p_seeds,
		"steps": p_steps,
		"evolved": evolved,
		"baseline": baseline,
	}
