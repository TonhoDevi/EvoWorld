extends SceneTree

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")

const BENCHMARK_SEED: int = 4242
const WORLD_WIDTH: int = 48
const WORLD_HEIGHT: int = 48
const BASELINE_PATH: String = "res://tests/performance_baseline.json"
const DEFAULT_GATE_POPULATION: int = 1000
const DEFAULT_GATE_STEPS: int = 60
const DEFAULT_VARIATION_LIMIT: float = 1.75

func _initialize() -> void:
	var arguments: Dictionary = _parse_arguments()
	var population: int = int(arguments.get("population", -1))
	var steps: int = int(arguments.get("steps", 120))
	var population_set: bool = bool(arguments.get("population_set", false))
	var gate_requested: bool = bool(arguments.get("gate", false))
	var write_baseline: bool = bool(arguments.get("write_baseline", false))
	var profile_requested: bool = bool(arguments.get("profile", false))

	if gate_requested or write_baseline:
		if not population_set:
			population = DEFAULT_GATE_POPULATION
		if not bool(arguments.get("steps_set", false)):
			steps = DEFAULT_GATE_STEPS

	print(
		"EVOWORLD_PERFORMANCE_BENCHMARK seed=%d population=%d steps=%d world=%dx%d"
		% [
			BENCHMARK_SEED,
			population,
			steps,
			WORLD_WIDTH,
			WORLD_HEIGHT,
		]
	)

	var populations: Array[int] = []
	if population > 0:
		populations.append(population)
	else:
		populations = [60, 100, 180, 250, 500, 1000]

	var measured: Dictionary = {}
	for current_population: int in populations:
		measured = _run_population(
			current_population,
			steps,
			profile_requested
		)

	if write_baseline:
		if not _write_baseline(measured, population if population > 0 else 250, steps):
			quit(1)
			return
		print("BENCHMARK_BASELINE written=%s" % BASELINE_PATH)
	elif gate_requested:
		var baseline: Dictionary = _read_baseline()
		if not _baseline_is_valid(baseline):
			print("BENCHMARK_GATE FAIL reason=baseline_missing_or_invalid")
			quit(1)
			return
		elif not _baseline_matches(baseline, population, steps):
			print("BENCHMARK_GATE FAIL reason=baseline_configuration_mismatch")
			quit(1)
			return
		else:
			var gate_failed: bool = _gate_measured(measured, baseline)
			print(
				"BENCHMARK_GATE result=%s population=%d steps=%d"
				% ["FAIL" if gate_failed else "PASS", population, steps]
			)
			if gate_failed:
				quit(1)
				return

	print("EVOWORLD_PERFORMANCE_BENCHMARK_END")
	quit(0)

func _run_population(
	p_initial_population: int,
	p_steps: int,
	p_profile_enabled: bool = false
) -> Dictionary:
	var core: SimulationCoreScript = SimulationCoreScript.new(
		BENCHMARK_SEED,
		WORLD_WIDTH,
		WORLD_HEIGHT,
		p_initial_population,
		p_initial_population,
		"temperate",
		180.0
	)
	core.creatures.set_profiling_enabled(p_profile_enabled)

	var memory_static_before: int = _read_memory_monitor(Performance.MEMORY_STATIC)
	var started_usec: int = Time.get_ticks_usec()
	var executed_steps: int = 0
	var step_samples: Array[float] = []

	for step_index in range(p_steps):
		var step_started_usec: int = Time.get_ticks_usec()
		executed_steps += core.advance(SimulationCoreScript.MACRO_STEP_SIZE)
		step_samples.append(float(Time.get_ticks_usec() - step_started_usec) / 1000.0)

	var elapsed_usec: int = Time.get_ticks_usec() - started_usec
	var elapsed_seconds: float = float(elapsed_usec) / 1000.0 / 1000.0
	var wall_time_ms: float = float(elapsed_usec) / 1000.0
	var steps_per_second: float = (
		float(executed_steps) / elapsed_seconds
		if elapsed_seconds > 0.0
		else 0.0
	)

	var snapshot: Dictionary = core.get_population_snapshot()
	var memory_static_after: int = _read_memory_monitor(Performance.MEMORY_STATIC)
	var memory_static_max: int = _read_memory_monitor(Performance.MEMORY_STATIC_MAX)

	print(
		(
			"BENCHMARK seed=%d initial_population=%d wall_time_ms=%.3f steps=%d "
			+ "sim_steps_per_second=%.3f population=%d births=%d deaths=%d "
			+ "food_obtained=%.6f memory_static_bytes=%d memory_static_delta_bytes=%d "
			+ "memory_static_max_bytes=%d step_p95_ms=%.3f step_p99_ms=%.3f step_max_ms=%.3f"
		)
		% [
			BENCHMARK_SEED,
			p_initial_population,
			wall_time_ms,
			executed_steps,
			steps_per_second,
			int(snapshot.get("population", 0)),
			int(snapshot.get("births", 0)),
			int(snapshot.get("deaths", 0)),
			float(snapshot.get("food_obtained", 0.0)),
			memory_static_after,
			memory_static_after - memory_static_before,
			memory_static_max,
			_percentile(step_samples, 0.95),
			_percentile(step_samples, 0.99),
			_max_value(step_samples),
		]
	)
	if p_profile_enabled:
		print(
			"BENCHMARK_PROFILE "
			+ JSON.stringify(core.creatures.last_step_profile)
			+ " navigation="
			+ JSON.stringify(
				core.creatures.get_navigation_cache_profile()
			)
		)
	return {
		"wall_time_ms": wall_time_ms,
		"steps_per_second": steps_per_second,
		"memory_static_delta_bytes": memory_static_after - memory_static_before,
		"population": int(snapshot.get("population", 0)),
	}

func _parse_arguments() -> Dictionary:
	var result: Dictionary = {
		"population": -1,
		"steps": 120,
		"population_set": false,
		"steps_set": false,
		"gate": false,
		"write_baseline": false,
		"profile": false,
	}
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size()):
		match args[i]:
			"--population":
				if i + 1 < args.size():
					result["population"] = clampi(args[i + 1].to_int(), 1, 1000)
					result["population_set"] = true
			"--steps":
				if i + 1 < args.size():
					result["steps"] = clampi(args[i + 1].to_int(), 1, 10000)
					result["steps_set"] = true
			"--gate":
				result["gate"] = true
			"--write-baseline":
				result["write_baseline"] = true
			"--profile":
				result["profile"] = true
	return result

func _read_baseline() -> Dictionary:
	if not FileAccess.file_exists(BASELINE_PATH):
		return {}
	var text: String = FileAccess.get_file_as_string(BASELINE_PATH)
	if text.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary

func _baseline_is_valid(p_baseline: Dictionary) -> bool:
	if p_baseline.is_empty():
		return false
	if not p_baseline.has("wall_time_ms") or not p_baseline.has("steps_per_second"):
		return false
	var wall_time_ms: float = float(p_baseline.get("wall_time_ms", 0.0))
	var steps_per_second: float = float(p_baseline.get("steps_per_second", 0.0))
	return (
		is_finite(wall_time_ms)
		and wall_time_ms > 0.0
		and is_finite(steps_per_second)
		and steps_per_second > 0.0
	)

func _baseline_matches(p_baseline: Dictionary, p_population: int, p_steps: int) -> bool:
	return (
		int(p_baseline.get("seed", -1)) == BENCHMARK_SEED
		and int(p_baseline.get("world_width", -1)) == WORLD_WIDTH
		and int(p_baseline.get("world_height", -1)) == WORLD_HEIGHT
		and int(p_baseline.get("initial_population", -1)) == p_population
		and int(p_baseline.get("steps", -1)) == p_steps
	)

func _gate_measured(p_measured: Dictionary, p_baseline: Dictionary) -> bool:
	var measured_wall_time: float = float(p_measured.get("wall_time_ms", 0.0))
	var measured_throughput: float = float(p_measured.get("steps_per_second", 0.0))
	var baseline_wall_time: float = float(p_baseline.get("wall_time_ms", 0.0))
	var baseline_throughput: float = float(p_baseline.get("steps_per_second", 0.0))
	var limit: float = float(p_baseline.get("variation_limit", DEFAULT_VARIATION_LIMIT))
	limit = clampf(limit, 1.0, 10.0)

	var wall_time_limit: float = baseline_wall_time * limit
	var throughput_floor: float = baseline_throughput / limit
	var wall_time_failed: bool = measured_wall_time > wall_time_limit
	var throughput_failed: bool = measured_throughput < throughput_floor

	print(
		"BENCHMARK_GATE wall_time_ms=%.3f limit=%.3f throughput=%.3f floor=%.3f"
		% [measured_wall_time, wall_time_limit, measured_throughput, throughput_floor]
	)
	return wall_time_failed or throughput_failed

func _write_baseline(p_measured: Dictionary, p_population: int, p_steps: int) -> bool:
	var info: Dictionary = Engine.get_version_info()
	var data: Dictionary = {
		"version": 1,
		"godot": str(info.get("string", "unknown")),
		"machine": "local",
		"seed": BENCHMARK_SEED,
		"world_width": WORLD_WIDTH,
		"world_height": WORLD_HEIGHT,
		"initial_population": p_population,
		"steps": p_steps,
		"wall_time_ms": float(p_measured.get("wall_time_ms", 0.0)),
		"steps_per_second": float(p_measured.get("steps_per_second", 0.0)),
		"memory_static_delta_bytes": int(p_measured.get("memory_static_delta_bytes", 0)),
		"variation_limit": DEFAULT_VARIATION_LIMIT,
	}
	var file: FileAccess = FileAccess.open(BASELINE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("FAIL: could not write benchmark baseline")
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true

func _read_memory_monitor(p_monitor: int) -> int:
	var value: Variant = Performance.get_monitor(p_monitor)
	if value == null:
		return -1
	return int(value)

func _percentile(p_samples: Array[float], p_ratio: float) -> float:
	if p_samples.is_empty():
		return 0.0
	var sorted: Array[float] = p_samples.duplicate()
	sorted.sort()
	var index: int = clampi(
		ceili(float(sorted.size()) * p_ratio) - 1,
		0,
		sorted.size() - 1
	)
	return sorted[index]

func _max_value(p_samples: Array[float]) -> float:
	var maximum: float = 0.0
	for value: float in p_samples:
		maximum = maxf(maximum, value)
	return maximum
