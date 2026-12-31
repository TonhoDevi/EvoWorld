extends SceneTree

const ExperimentRunnerScript = preload("res://src/metrics/experiment_runner.gd")
const DEFAULT_SEEDS: Array[int] = [4242, 777, 2026, 1337, 8191]
const DEFAULT_STEPS: int = 600
const DEFAULT_INITIAL_POPULATION: int = 20
const DEFAULT_WORLD_WIDTH: int = 48
const DEFAULT_WORLD_HEIGHT: int = 48
const DEFAULT_PRESET: String = "temperate"
const DEFAULT_MAX_POPULATION: int = 180
const DEFAULT_DAY_DURATION: float = 180.0
const DEFAULT_OUTPUT_DIRECTORY: String = "user://evoworld_evolution_assay"

var _seeds: Array[int] = DEFAULT_SEEDS.duplicate()
var _steps: int = DEFAULT_STEPS
var _initial_population: int = DEFAULT_INITIAL_POPULATION
var _output_directory: String = DEFAULT_OUTPUT_DIRECTORY

func _initialize() -> void:
	_run()

func _run() -> void:
	if not _parse_arguments():
		return

	var runner: ExperimentRunnerScript = ExperimentRunnerScript.new()
	var capacity: int = maxi(DEFAULT_MAX_POPULATION, _initial_population)
	var report: Dictionary = runner.run_cohort(
		_seeds,
		_steps,
		_initial_population,
		DEFAULT_WORLD_WIDTH,
		DEFAULT_WORLD_HEIGHT,
		DEFAULT_PRESET,
		capacity,
		DEFAULT_DAY_DURATION
	)

	print(
		"EVOWORLD_EVOLUTION_ASSAY seeds=%d steps=%d initial_population=%d world=%dx%d preset=%s max_population=%d"
		% [
			_seeds.size(),
			_steps,
			_initial_population,
			DEFAULT_WORLD_WIDTH,
			DEFAULT_WORLD_HEIGHT,
			DEFAULT_PRESET,
			capacity,
		]
	)

	var evolved_records: Array[Dictionary] = report["evolved"]
	var baseline_records: Array[Dictionary] = report["baseline"]
	for i in range(mini(evolved_records.size(), baseline_records.size())):
		var evolved: Dictionary = evolved_records[i]
		var baseline: Dictionary = baseline_records[i]
		var seed_line: String = (
			"EVOWORLD_ASSAY_SEED seed=%d evolved_population=%d evolved_births=%d evolved_deaths=%d evolved_food=%.6f evolved_food_per_step=%.6f evolved_max_generation=%d evolved_descendants=%d "
			+ "baseline_population=%d baseline_births=%d baseline_deaths=%d baseline_food=%.6f baseline_food_per_step=%.6f baseline_max_generation=%d baseline_descendants=%d"
		) % [
			int(evolved.get("seed", 0)),
			evolved.get("population", 0),
			evolved.get("births", 0),
			evolved.get("deaths", 0),
			float(evolved.get("food_obtained", 0.0)),
			float(evolved.get("food_per_step", 0.0)),
			evolved.get("max_generation", 0),
			evolved.get("living_descendant_count", 0),
			baseline.get("population", 0),
			baseline.get("births", 0),
			baseline.get("deaths", 0),
			float(baseline.get("food_obtained", 0.0)),
			float(baseline.get("food_per_step", 0.0)),
			baseline.get("max_generation", 0),
			baseline.get("living_descendant_count", 0),
		]
		print(seed_line)
		for record: Dictionary in [evolved, baseline]:
			var discoveries: Dictionary = record.lineages
			var first_step: int = -1
			var confirmed: int = 0
			for row: Dictionary in discoveries.branches:
				if row.parent_id != 0 and first_step < 0:
					first_step = int(row.step)
				if row.confirmed_step >= 0:
					confirmed += 1
			print("LINEAGES seed=%d mutation=%s candidates=%d first_step=%d confirmed=%d" % [
				record.seed, record.mutation_enabled, discoveries.branches.size() - 1, first_step, confirmed,
			])

	var summary: Dictionary = report["summary"]
	var evolved_means: Dictionary = summary["evolved_means"]
	var baseline_means: Dictionary = summary["baseline_means"]
	var summary_line: String = (
		"EVOWORLD_ASSAY_SUMMARY evolved_mean_food_per_step=%.6f baseline_mean_food_per_step=%.6f paired_food_delta_mean=%.6f "
		+ "evolved_mean_births=%.6f baseline_mean_births=%.6f evolved_mean_descendants=%.6f baseline_mean_descendants=%.6f "
		+ "evolved_better_seeds=%d baseline_better_seeds=%d equal_seeds=%d food_direction=%s claim_status=%s"
	) % [
		float(evolved_means.get("food_per_step", 0.0)),
		float(baseline_means.get("food_per_step", 0.0)),
		float(summary.get("paired_food_delta_mean", 0.0)),
		float(evolved_means.get("births", 0.0)),
		float(baseline_means.get("births", 0.0)),
		float(evolved_means.get("living_descendant_count", 0.0)),
		float(baseline_means.get("living_descendant_count", 0.0)),
		int(summary.get("evolved_better_food_count", 0)),
		int(summary.get("baseline_better_food_count", 0)),
		int(summary.get("equal_food_count", 0)),
		str(summary.get("food_direction", "unknown")),
		str(summary.get("claim_status", "unknown")),
	]
	print(summary_line)
	print("EVOWORLD_ASSAY_HONESTY " + str(summary.get("claim_note", "")))

	var export_result: Dictionary = runner.write_report(report, _output_directory)
	if not bool(export_result.get("success", false)):
		push_error("EVOWORLD_ASSAY export failed: " + str(export_result.get("error", "unknown")))
		quit(1)
		return

	print("EVOWORLD_ASSAY_JSON " + str(export_result["json_path"]))
	print("EVOWORLD_ASSAY_CSV " + str(export_result["csv_path"]))
	quit(0)

func _parse_arguments() -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		var argument: String = str(args[i])
		if argument == "--help":
			print(
				"Usage: godot --headless --path . --script res://tools/run_evolution_assay.gd -- "
				+ "[--seeds 4242,777,2026,1337,8191] [--steps 600] [--population 20] [--output user://evoworld_evolution_assay]"
			)
			quit(0)
			return false
		elif argument.begins_with("--seeds="):
			_seeds = _parse_seeds(argument.trim_prefix("--seeds=").strip_edges())
		elif argument == "--seeds" and i + 1 < args.size():
			i += 1
			_seeds = _parse_seeds(str(args[i]).strip_edges())
		elif argument.begins_with("--steps="):
			_steps = maxi(int(argument.trim_prefix("--steps=").strip_edges()), 1)
		elif argument == "--steps" and i + 1 < args.size():
			i += 1
			_steps = maxi(int(str(args[i]).strip_edges()), 1)
		elif argument.begins_with("--population="):
			_initial_population = maxi(int(argument.trim_prefix("--population=").strip_edges()), 1)
		elif argument == "--population" and i + 1 < args.size():
			i += 1
			_initial_population = maxi(int(str(args[i]).strip_edges()), 1)
		elif argument.begins_with("--output="):
			_output_directory = argument.trim_prefix("--output=").strip_edges()
		elif argument == "--output" and i + 1 < args.size():
			i += 1
			_output_directory = str(args[i]).strip_edges()
		i += 1
	if _initial_population > 1000:
		push_error("Population exceeds the supported limit of 1000.")
		quit(2)
		return false
	return true

func _parse_seeds(p_text: String) -> Array[int]:
	var parsed: Array[int] = []
	for seed_variant in p_text.split(",", false):
		var seed_text: String = str(seed_variant).strip_edges()
		if seed_text.is_valid_int():
			parsed.append(int(seed_text))
	return parsed if not parsed.is_empty() else DEFAULT_SEEDS.duplicate()
