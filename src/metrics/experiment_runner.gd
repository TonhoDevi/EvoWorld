class_name ExperimentRunner
extends RefCounted

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const DEFAULT_STEP_SECONDS: float = 0.1

func run_seed(
	p_seed: int,
	p_steps: int,
	p_mutation_enabled: bool = true,
	p_initial_population: int = 45,
	p_world_width: int = 48,
	p_world_height: int = 48,
	p_preset: String = "temperate",
	p_max_population: int = 180,
	p_day_duration: float = 180.0
) -> Dictionary:
	var core: SimulationCoreScript = SimulationCoreScript.new(
		p_seed,
		p_world_width,
		p_world_height,
		p_initial_population,
		p_max_population,
		p_preset,
		p_day_duration
	)
	core.creatures.set_mutation_enabled(p_mutation_enabled)

	var initial_snapshot: Dictionary = core.get_population_snapshot()
	var initial_max_generation: int = 0
	for creature in core.creatures.creatures:
		initial_max_generation = maxi(initial_max_generation, creature.generation)

	var memory_static_before: int = _read_memory_monitor(Performance.MEMORY_STATIC)
	var started_usec: int = Time.get_ticks_usec()
	var executed_steps: int = 0

	for i in range(maxi(p_steps, 0)):
		executed_steps += core.advance(SimulationCoreScript.MACRO_STEP_SIZE)

	var elapsed_usec: int = Time.get_ticks_usec() - started_usec
	var elapsed_seconds: float = float(elapsed_usec) / 1000.0 / 1000.0
	var wall_time_ms: float = float(elapsed_usec) / 1000.0
	var steps_per_second: float = (
		float(executed_steps) / elapsed_seconds
		if elapsed_seconds > 0.0
		else 0.0
	)
	var memory_static_after: int = _read_memory_monitor(Performance.MEMORY_STATIC)

	var snapshot: Dictionary = core.get_population_snapshot()
	var efficiency: float = 0.0
	if core.step_count > 0:
		efficiency = float(snapshot.get("food_obtained", 0.0)) / float(core.step_count)

	var max_generation: int = 0
	var living_descendant_count: int = 0
	var descendant_age_sum: float = 0.0
	var descendant_energy_sum: float = 0.0
	var descendant_food_sum: float = 0.0
	for creature in core.creatures.creatures:
		max_generation = maxi(max_generation, creature.generation)
		if creature.generation > 0:
			living_descendant_count += 1
			descendant_age_sum += creature.age
			descendant_energy_sum += creature.energy
			descendant_food_sum += creature.food_obtained

	snapshot["seed"] = p_seed
	snapshot["mutation_enabled"] = p_mutation_enabled
	snapshot["lineages"] = core.get_lineage_snapshot()
	snapshot["max_generation"] = max_generation
	snapshot["food_per_step"] = efficiency
	snapshot["executed_steps"] = executed_steps
	snapshot["step_seconds"] = DEFAULT_STEP_SECONDS
	snapshot["world_width"] = p_world_width
	snapshot["world_height"] = p_world_height
	snapshot["preset"] = p_preset
	snapshot["initial_population"] = p_initial_population
	snapshot["max_population"] = p_max_population
	snapshot["day_duration"] = p_day_duration
	snapshot["initial_max_generation"] = initial_max_generation
	snapshot["initial_average_energy"] = float(initial_snapshot.get("average_energy", 0.0))
	snapshot["initial_average_thirst"] = float(initial_snapshot.get("average_thirst", 0.0))
	snapshot["initial_average_hunger"] = float(initial_snapshot.get("average_hunger", 0.0))
	snapshot["initial_average_tiredness"] = float(initial_snapshot.get("average_tiredness", 0.0))
	snapshot["living_descendant_count"] = living_descendant_count
	snapshot["average_descendant_age"] = (
		descendant_age_sum / float(living_descendant_count)
		if living_descendant_count > 0
		else 0.0
	)
	snapshot["average_descendant_energy"] = (
		descendant_energy_sum / float(living_descendant_count)
		if living_descendant_count > 0
		else 0.0
	)
	snapshot["descendant_food_obtained"] = descendant_food_sum
	snapshot["descendant_food_per_step"] = (
		descendant_food_sum / float(executed_steps)
		if executed_steps > 0
		else 0.0
	)
	snapshot["wall_time_ms"] = wall_time_ms
	snapshot["sim_steps_per_second"] = steps_per_second
	snapshot["memory_static_before_bytes"] = memory_static_before
	snapshot["memory_static_after_bytes"] = memory_static_after
	snapshot["memory_static_delta_bytes"] = memory_static_after - memory_static_before
	return snapshot

func compare_seeds(
	p_seeds: Array[int],
	p_steps: int,
	p_initial_population: int = 45,
	p_world_width: int = 48,
	p_world_height: int = 48,
	p_preset: String = "temperate",
	p_max_population: int = 180,
	p_day_duration: float = 180.0
) -> Dictionary:
	var evolved: Array[Dictionary] = []
	var baseline: Array[Dictionary] = []

	for seed in p_seeds:
		evolved.append(run_seed(
			seed,
			p_steps,
			true,
			p_initial_population,
			p_world_width,
			p_world_height,
			p_preset,
			p_max_population,
			p_day_duration
		))
		baseline.append(run_seed(
			seed,
			p_steps,
			false,
			p_initial_population,
			p_world_width,
			p_world_height,
			p_preset,
			p_max_population,
			p_day_duration
		))

	return {
		"seeds": p_seeds,
		"steps": p_steps,
		"evolved": evolved,
		"baseline": baseline,
	}

func run_cohort(
	p_seeds: Array[int],
	p_steps: int,
	p_initial_population: int = 20,
	p_world_width: int = 48,
	p_world_height: int = 48,
	p_preset: String = "temperate",
	p_max_population: int = 180,
	p_day_duration: float = 180.0
) -> Dictionary:
	var comparison: Dictionary = compare_seeds(
		p_seeds,
		p_steps,
		p_initial_population,
		p_world_width,
		p_world_height,
		p_preset,
		p_max_population,
		p_day_duration
	)

	var evolved: Array[Dictionary] = []
	for record_variant in comparison.get("evolved", []):
		var record: Dictionary = record_variant as Dictionary
		record["cohort"] = "evolved_mutation"
		evolved.append(record)

	var baseline: Array[Dictionary] = []
	for record_variant in comparison.get("baseline", []):
		var record: Dictionary = record_variant as Dictionary
		record["cohort"] = "baseline_no_mutation"
		baseline.append(record)

	var summary: Dictionary = _build_summary(p_seeds, evolved, baseline)
	return {
		"format": "evoworld-evolution-assay",
		"format_version": 1,
		"seeds": p_seeds,
		"steps": maxi(p_steps, 0),
		"step_seconds": DEFAULT_STEP_SECONDS,
		"initial_population": p_initial_population,
		"world_width": p_world_width,
		"world_height": p_world_height,
		"preset": p_preset,
		"max_population": p_max_population,
		"day_duration": p_day_duration,
		"evolved": evolved,
		"baseline": baseline,
		"summary": summary,
	}

func export_json(p_report: Dictionary) -> String:
	return JSON.stringify(p_report, "\t", true)

func export_csv(p_report: Dictionary) -> String:
	var headers: Array[String] = [
		"seed",
		"cohort",
		"mutation_enabled",
		"world_width",
		"world_height",
		"preset",
		"initial_population",
		"max_population",
		"day_duration",
		"steps",
		"executed_steps",
		"step_seconds",
		"population",
		"births",
		"deaths",
		"food_obtained",
		"food_per_step",
		"average_energy",
		"average_thirst",
		"average_hunger",
		"average_tiredness",
		"average_mood",
		"average_anxiety",
		"max_generation",
		"living_descendant_count",
		"average_descendant_age",
		"average_descendant_energy",
		"descendant_food_obtained",
		"descendant_food_per_step",
		"wall_time_ms",
		"sim_steps_per_second",
		"memory_static_delta_bytes",
	]

	var lines: Array[String] = [_csv_row(headers)]
	var records: Array[Dictionary] = []
	for record_variant in p_report.get("evolved", []):
		records.append(record_variant as Dictionary)
	for record_variant in p_report.get("baseline", []):
		records.append(record_variant as Dictionary)

	for record in records:
		var values: Array[String] = []
		for header in headers:
			var value: String = ""
			if header == "steps":
				value = str(int(p_report.get("steps", 0)))
			elif header == "seed" or header == "executed_steps" or header == "population" or header == "births" or header == "deaths" or header == "max_generation" or header == "living_descendant_count":
				value = str(int(record.get(header, 0)))
			elif header == "world_width" or header == "world_height" or header == "initial_population" or header == "max_population":
				value = str(int(record.get(header, p_report.get(header, 0))))
			elif header == "mutation_enabled":
				value = "true" if bool(record.get("mutation_enabled", false)) else "false"
			elif header == "preset" or header == "cohort":
				value = str(record.get(header, p_report.get(header, "")))
			elif header == "day_duration" or header == "step_seconds" or header == "food_obtained" or header == "food_per_step" or header == "average_energy" or header == "average_thirst" or header == "average_hunger" or header == "average_tiredness" or header == "average_mood" or header == "average_anxiety" or header == "average_descendant_age" or header == "average_descendant_energy" or header == "descendant_food_obtained" or header == "descendant_food_per_step" or header == "wall_time_ms" or header == "sim_steps_per_second":
				value = _format_float(float(record.get(header, p_report.get(header, 0.0))))
			elif header == "memory_static_delta_bytes":
				value = str(int(record.get(header, 0)))
			else:
				value = str(record.get(header, ""))
			values.append(_csv_escape(value))
		lines.append(_csv_row(values))
	return "\n".join(lines) + "\n"

func write_report(
	p_report: Dictionary,
	p_output_directory: String = "user://evoworld_evolution_assay"
) -> Dictionary:
	var absolute_directory: String = ProjectSettings.globalize_path(p_output_directory)
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(absolute_directory)
	if directory_error != OK:
		push_error("Could not create assay output directory: " + absolute_directory)
		return {
			"success": false,
			"json_path": "",
			"csv_path": "",
			"error": str(directory_error),
		}

	var seeds_variant: Variant = p_report.get("seeds", [])
	var seed_count: int = 0
	if seeds_variant is Array:
		seed_count = (seeds_variant as Array).size()
	var steps: int = int(p_report.get("steps", 0))
	var population: int = int(p_report.get("initial_population", 0))
	var base_name: String = "evolution_assay_%dseeds_%dsteps_%dpop" % [
		seed_count,
		steps,
		population,
	]

	var json_path: String = absolute_directory + "/" + base_name + ".json"
	var csv_path: String = absolute_directory + "/" + base_name + ".csv"

	var json_file: FileAccess = FileAccess.open(json_path, FileAccess.WRITE)
	if json_file == null:
		push_error("Could not open JSON assay export: " + json_path)
		return {
			"success": false,
			"json_path": "",
			"csv_path": "",
			"error": "file_open_failed",
		}
	json_file.store_string(export_json(p_report))
	json_file.close()

	var csv_file: FileAccess = FileAccess.open(csv_path, FileAccess.WRITE)
	if csv_file == null:
		push_error("Could not open CSV assay export: " + csv_path)
		return {
			"success": false,
			"json_path": json_path,
			"csv_path": "",
			"error": "file_open_failed",
		}
	csv_file.store_string(export_csv(p_report))
	csv_file.close()

	return {
		"success": true,
		"json_path": json_path,
		"csv_path": csv_path,
		"json_uri": p_output_directory + "/" + base_name + ".json",
		"csv_uri": p_output_directory + "/" + base_name + ".csv",
	}

func _build_summary(
	p_seeds: Array[int],
	p_evolved: Array[Dictionary],
	p_baseline: Array[Dictionary]
) -> Dictionary:
	var metrics: Array[String] = [
		"population",
		"births",
		"deaths",
		"food_obtained",
		"food_per_step",
		"average_energy",
		"average_thirst",
		"average_hunger",
		"average_tiredness",
		"average_mood",
		"average_anxiety",
		"max_generation",
		"living_descendant_count",
		"average_descendant_age",
		"average_descendant_energy",
		"descendant_food_obtained",
		"descendant_food_per_step",
		"wall_time_ms",
		"sim_steps_per_second",
	]

	var evolved_means: Dictionary = {}
	var baseline_means: Dictionary = {}
	for metric in metrics:
		evolved_means[metric] = _mean(p_evolved, metric)
		baseline_means[metric] = _mean(p_baseline, metric)

	var paired_food_deltas: Array[float] = []
	var paired_descendant_deltas: Array[float] = []
	var evolved_better_food_count: int = 0
	var baseline_better_food_count: int = 0
	var equal_food_count: int = 0
	var record_count: int = mini(p_evolved.size(), p_baseline.size())

	for i in range(record_count):
		var evolved_food: float = float(p_evolved[i].get("food_per_step", 0.0))
		var baseline_food: float = float(p_baseline[i].get("food_per_step", 0.0))
		var delta_food: float = evolved_food - baseline_food
		paired_food_deltas.append(delta_food)
		if delta_food > 0.000001:
			evolved_better_food_count += 1
		elif delta_food < -0.000001:
			baseline_better_food_count += 1
		else:
			equal_food_count += 1

		var evolved_descendants: float = float(p_evolved[i].get("living_descendant_count", 0))
		var baseline_descendants: float = float(p_baseline[i].get("living_descendant_count", 0))
		paired_descendant_deltas.append(evolved_descendants - baseline_descendants)

	var paired_food_delta_mean: float = _mean_float_array(paired_food_deltas)
	var paired_descendant_delta_mean: float = _mean_float_array(paired_descendant_deltas)
	var evolutionary_generation_observed: bool = (
		float(evolved_means["max_generation"]) > 0.0
		and float(baseline_means["max_generation"]) > 0.0
	)
	var descendant_cohorts_observed: bool = (
		float(evolved_means["living_descendant_count"]) > 0.0
		and float(baseline_means["living_descendant_count"]) > 0.0
	)

	var food_direction: String = "equal"
	if paired_food_delta_mean > 0.000001:
		food_direction = "evolved_higher"
	elif paired_food_delta_mean < -0.000001:
		food_direction = "baseline_higher"

	var claim_status: String = "no_evolutionary_improvement_established"
	if (
		evolutionary_generation_observed
		and descendant_cohorts_observed
		and evolved_better_food_count > baseline_better_food_count
		and paired_food_delta_mean > 0.000001
	):
		claim_status = "measured_positive_direction_only"

	return {
		"seed_count": p_seeds.size(),
		"cohort_count": record_count,
		"evolved_means": evolved_means,
		"baseline_means": baseline_means,
		"paired_food_delta_mean": paired_food_delta_mean,
		"paired_descendant_delta_mean": paired_descendant_delta_mean,
		"evolved_better_food_count": evolved_better_food_count,
		"baseline_better_food_count": baseline_better_food_count,
		"equal_food_count": equal_food_count,
		"food_direction": food_direction,
		"evolutionary_generation_observed": evolutionary_generation_observed,
		"descendant_cohorts_observed": descendant_cohorts_observed,
		"claim_status": claim_status,
		"claim_note": "Descriptive measured comparison only; not a causal, significance-tested or generalizable evolution claim.",
	}

func _mean(p_records: Array[Dictionary], p_key: String) -> float:
	if p_records.is_empty():
		return 0.0
	var total: float = 0.0
	for record in p_records:
		total += float(record.get(p_key, 0.0))
	return total / float(p_records.size())

func _mean_float_array(p_values: Array[float]) -> float:
	if p_values.is_empty():
		return 0.0
	var total: float = 0.0
	for value in p_values:
		total += value
	return total / float(p_values.size())

func _read_memory_monitor(p_monitor: int) -> int:
	var value: Variant = Performance.get_monitor(p_monitor)
	if value == null:
		return -1
	return int(value)

func _format_float(p_value: float) -> String:
	return "%.6f" % p_value

func _csv_row(p_values: Array[String]) -> String:
	return ",".join(p_values)

func _csv_escape(p_value: String) -> String:
	if p_value.find(",") >= 0 or p_value.find("\"") >= 0 or p_value.find("\n") >= 0:
		return "\"" + p_value.replace("\"", "\"\"") + "\""
	return p_value
