extends SceneTree

const ExperimentRunnerScript = preload("res://src/metrics/experiment_runner.gd")
const TEST_SEEDS: Array[int] = [4242, 777, 2026]
const TEST_STEPS: int = 120
const TEST_INITIAL_POPULATION: int = 20
const TEST_WORLD_WIDTH: int = 48
const TEST_WORLD_HEIGHT: int = 48
const TEST_PRESET: String = "temperate"
const TEST_MAX_POPULATION: int = 180
const TEST_DAY_DURATION: float = 180.0
const TEST_OUTPUT_DIRECTORY: String = "user://evoworld_experiment_test"

var _failures: int = 0

func _initialize() -> void:
	_run()

func _run() -> void:
	var runner: ExperimentRunnerScript = ExperimentRunnerScript.new()
	print("EvoWorld experiment runner")

	var seed: int = 2026
	var evolved_one: Dictionary = runner.run_seed(
		seed,
		TEST_STEPS,
		true,
		TEST_INITIAL_POPULATION,
		TEST_WORLD_WIDTH,
		TEST_WORLD_HEIGHT,
		TEST_PRESET,
		TEST_MAX_POPULATION,
		TEST_DAY_DURATION
	)
	var evolved_two: Dictionary = runner.run_seed(
		seed,
		TEST_STEPS,
		true,
		TEST_INITIAL_POPULATION,
		TEST_WORLD_WIDTH,
		TEST_WORLD_HEIGHT,
		TEST_PRESET,
		TEST_MAX_POPULATION,
		TEST_DAY_DURATION
	)
	var baseline: Dictionary = runner.run_seed(
		seed,
		TEST_STEPS,
		false,
		TEST_INITIAL_POPULATION,
		TEST_WORLD_WIDTH,
		TEST_WORLD_HEIGHT,
		TEST_PRESET,
		TEST_MAX_POPULATION,
		TEST_DAY_DURATION
	)

	_check_simulation_field(evolved_one, evolved_two, "population")
	_check_simulation_field(evolved_one, evolved_two, "births")
	_check_simulation_field(evolved_one, evolved_two, "deaths")
	_check_simulation_field(evolved_one, evolved_two, "food_obtained")
	_check_simulation_field(evolved_one, evolved_two, "average_energy")
	_check_simulation_field(evolved_one, evolved_two, "max_generation")
	_check_simulation_field(evolved_one, evolved_two, "living_descendant_count")

	_check(bool(evolved_one.get("mutation_enabled", false)), "evolved cohort enables mutation")
	_check(not bool(baseline.get("mutation_enabled", true)), "baseline cohort disables mutation")
	_check(
		int(evolved_one.get("world_width", 0)) == TEST_WORLD_WIDTH
		and int(baseline.get("world_width", 0)) == TEST_WORLD_WIDTH,
		"evolved and baseline use the same world width"
	)
	_check(
		int(evolved_one.get("world_height", 0)) == TEST_WORLD_HEIGHT
		and int(baseline.get("world_height", 0)) == TEST_WORLD_HEIGHT,
		"evolved and baseline use the same world height"
	)
	_check(
		str(evolved_one.get("preset", "")) == TEST_PRESET
		and str(baseline.get("preset", "")) == TEST_PRESET,
		"evolved and baseline use the same preset"
	)
	_check(
		int(evolved_one.get("initial_population", 0)) == TEST_INITIAL_POPULATION
		and int(baseline.get("initial_population", 0)) == TEST_INITIAL_POPULATION,
		"evolved and baseline use the same initial population"
	)
	_check(
		int(evolved_one.get("step_count", -1)) == TEST_STEPS
		and int(baseline.get("step_count", -1)) == TEST_STEPS,
		"evolved and baseline run the same number of steps"
	)

	var report: Dictionary = runner.run_cohort(
		TEST_SEEDS,
		TEST_STEPS,
		TEST_INITIAL_POPULATION,
		TEST_WORLD_WIDTH,
		TEST_WORLD_HEIGHT,
		TEST_PRESET,
		TEST_MAX_POPULATION,
		TEST_DAY_DURATION
	)

	var evolved_records: Array[Dictionary] = report["evolved"]
	var baseline_records: Array[Dictionary] = report["baseline"]
	_check(evolved_records.size() == TEST_SEEDS.size(), "cohort contains one evolved record per seed")
	_check(baseline_records.size() == TEST_SEEDS.size(), "cohort contains one baseline record per seed")
	_check(str(report.get("format", "")) == "evoworld-evolution-assay", "report has the assay format")
	_check(int(report.get("steps", 0)) == TEST_STEPS, "report records the requested steps")
	var summary_variant: Variant = report.get("summary", {})
	if summary_variant is Dictionary:
		var summary: Dictionary = summary_variant as Dictionary
		_check(
			str(summary.get("claim_note", "")).find("not a causal") >= 0,
			"report includes an honest non-causal claim note"
		)
	else:
		_check(false, "report includes an honest non-causal claim note")

	for i in range(TEST_SEEDS.size()):
		_check(int(evolved_records[i].get("seed", -1)) == TEST_SEEDS[i], "evolved seed is paired correctly")
		_check(int(baseline_records[i].get("seed", -1)) == TEST_SEEDS[i], "baseline seed is paired correctly")
		_check(
			int(evolved_records[i].get("initial_population", -1)) == int(baseline_records[i].get("initial_population", -2)),
			"paired seed has equivalent initial population"
		)
		_check(
			str(evolved_records[i].get("preset", "")) == str(baseline_records[i].get("preset", "")),
			"paired seed uses an equivalent preset"
		)

	var export_result: Dictionary = runner.write_report(report, TEST_OUTPUT_DIRECTORY)
	_check(bool(export_result.get("success", false)), "assay exports JSON and CSV")
	if bool(export_result.get("success", false)):
		var json_path: String = str(export_result["json_path"])
		var csv_path: String = str(export_result["csv_path"])
		_check(FileAccess.file_exists(json_path), "JSON export exists")
		_check(FileAccess.file_exists(csv_path), "CSV export exists")

		if FileAccess.file_exists(json_path):
			var json_file: FileAccess = FileAccess.open(json_path, FileAccess.READ)
			if json_file != null:
				var json_text: String = json_file.get_as_text()
				json_file.close()
				var parsed: Variant = JSON.parse_string(json_text)
				_check(parsed is Dictionary, "JSON export parses")
				if parsed is Dictionary:
					var parsed_report: Dictionary = parsed as Dictionary
					_check(
						int(parsed_report.get("steps", 0)) == TEST_STEPS,
						"JSON export contains the requested experiment steps"
					)

		if FileAccess.file_exists(csv_path):
			var csv_file: FileAccess = FileAccess.open(csv_path, FileAccess.READ)
			if csv_file != null:
				var csv_text: String = csv_file.get_as_text()
				csv_file.close()
				_check(csv_text.find("seed,cohort,mutation_enabled") == 0, "CSV export contains the assay header")
				_check(csv_text.find("evolved_mutation") >= 0, "CSV export contains evolved cohort rows")
				_check(csv_text.find("baseline_no_mutation") >= 0, "CSV export contains baseline cohort rows")

	print("Tests: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)

func _check_simulation_field(p_first: Dictionary, p_second: Dictionary, p_field: String) -> void:
	var first: float = float(p_first.get(p_field, 0.0))
	var second: float = float(p_second.get(p_field, 0.0))
	_check(absf(first - second) < 0.000001, "seeded evolved run is deterministic for " + p_field)

func _check(p_condition: bool, p_name: String) -> void:
	if p_condition:
		print("PASS: " + p_name)
	else:
		push_error("FAIL: " + p_name)
		_failures += 1
