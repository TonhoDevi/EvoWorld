extends SceneTree

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")

var _population: int = 1000
var _steps: int = 60

func _initialize() -> void:
	_parse_arguments()
	print(
		"EVOWORLD_COMPONENT_PROFILE population=%d steps=%d"
		% [_population, _steps]
	)

	var core: SimulationCoreScript = SimulationCoreScript.new(
		4242,
		48,
		48,
		_population,
		_population,
		"temperate",
		180.0
	)

	var day_us: int = 0
	var world_us: int = 0
	var creatures_us: int = 0
	var metrics_us: int = 0
	var day_samples: Array[float] = []
	var world_samples: Array[float] = []
	var creature_samples: Array[float] = []
	var metrics_samples: Array[float] = []
	var creature_profile: Dictionary = {
		"resource_index_ms": 0.0,
		"bucket_rebuild_ms": 0.0,
		"physiology_ms": 0.0,
		"disease_ms": 0.0,
		"observation_ms": 0.0,
		"neural_ms": 0.0,
		"target_query_ms": 0.0,
		"movement_reproduction_ms": 0.0,
		"total_ms": 0.0,
		"brain_updates": 0,
		"partner_queries": 0,
		"partner_candidate_visits": 0,
		"reproduction_queries": 0,
		"reproduction_candidate_visits": 0,
	}
	var creature_profile_max: Dictionary = creature_profile.duplicate()
	core.creatures.set_profiling_enabled(true)

	for i in range(_steps):
		var started: int = Time.get_ticks_usec()
		core.day_cycle.step(core.clock.step_size)
		var day_elapsed: int = Time.get_ticks_usec() - started
		day_us += day_elapsed
		day_samples.append(float(day_elapsed) / 1000.0)

		started = Time.get_ticks_usec()
		core.world.rainfall = core.day_cycle.get_rainfall()
		core.world.ambient_temperature = core.day_cycle.get_temperature()
		core.world.step(core.clock.step_size)
		var world_elapsed: int = Time.get_ticks_usec() - started
		world_us += world_elapsed
		world_samples.append(float(world_elapsed) / 1000.0)

		started = Time.get_ticks_usec()
		core.creatures.step(core.world, core.clock.step_size)
		var creatures_elapsed: int = Time.get_ticks_usec() - started
		creatures_us += creatures_elapsed
		creature_samples.append(float(creatures_elapsed) / 1000.0)
		for key: String in creature_profile:
			creature_profile[key] = (
				float(creature_profile[key])
				+ float(core.creatures.last_step_profile.get(key, 0.0))
			)
			creature_profile_max[key] = maxf(
				float(creature_profile_max[key]),
				float(core.creatures.last_step_profile.get(key, 0.0))
			)

		started = Time.get_ticks_usec()
		core.step_count += 1
		if core.step_count % 10 == 0:
			core.metrics.record(core.step_count, core.get_population_snapshot())
		var metrics_elapsed: int = Time.get_ticks_usec() - started
		metrics_us += metrics_elapsed
		metrics_samples.append(float(metrics_elapsed) / 1000.0)

	print(
		(
			"COMPONENT_PROFILE day_ms=%.3f world_ms=%.3f creatures_ms=%.3f "
			+ "metrics_ms=%.3f total_ms=%.3f"
		)
		% [
			float(day_us) / 1000.0,
			float(world_us) / 1000.0,
			float(creatures_us) / 1000.0,
			float(metrics_us) / 1000.0,
			float(day_us + world_us + creatures_us + metrics_us) / 1000.0,
		]
	)
	for key: String in creature_profile:
		creature_profile[key] = float(creature_profile[key]) / float(_steps)
	print(
		(
			"CREATURE_PROFILE_PER_STEP resource_index_ms=%.3f bucket_rebuild_ms=%.3f "
			+ "physiology_ms=%.3f disease_ms=%.3f observation_ms=%.3f neural_ms=%.3f "
			+ "target_query_ms=%.3f movement_reproduction_ms=%.3f total_ms=%.3f"
		)
		% [
			creature_profile["resource_index_ms"],
			creature_profile["bucket_rebuild_ms"],
			creature_profile["physiology_ms"],
			creature_profile["disease_ms"],
			creature_profile["observation_ms"],
			creature_profile["neural_ms"],
			creature_profile["target_query_ms"],
			creature_profile["movement_reproduction_ms"],
			creature_profile["total_ms"],
		]
	)
	print(
		"COMPONENT_PROFILE_PER_STEP day_ms=%.3f world_ms=%.3f creatures_ms=%.3f metrics_ms=%.3f"
		% [
			float(day_us) / 1000.0 / float(_steps),
			float(world_us) / 1000.0 / float(_steps),
			float(creatures_us) / 1000.0 / float(_steps),
			float(metrics_us) / 1000.0 / float(_steps),
		]
	)
	print(
		(
			"COMPONENT_PROFILE_TAIL day_p95_ms=%.3f day_max_ms=%.3f "
			+ "world_p95_ms=%.3f world_max_ms=%.3f "
			+ "creatures_p95_ms=%.3f creatures_max_ms=%.3f "
			+ "metrics_p95_ms=%.3f metrics_max_ms=%.3f"
		)
		% [
			_percentile(day_samples, 0.95),
			_max_value(day_samples),
			_percentile(world_samples, 0.95),
			_max_value(world_samples),
			_percentile(creature_samples, 0.95),
			_max_value(creature_samples),
			_percentile(metrics_samples, 0.95),
			_max_value(metrics_samples),
		]
	)
	print(
		(
			"CREATURE_PROFILE_PEAK resource_index_max_ms=%.3f "
			+ "observation_max_ms=%.3f neural_max_ms=%.3f "
			+ "target_query_max_ms=%.3f movement_reproduction_max_ms=%.3f "
			+ "brain_updates_avg=%.3f brain_updates_max=%d "
			+ "partner_queries=%d partner_candidate_visits=%d "
			+ "reproduction_queries=%d reproduction_candidate_visits=%d"
		)
		% [
			float(creature_profile_max["resource_index_ms"]),
			float(creature_profile_max["observation_ms"]),
			float(creature_profile_max["neural_ms"]),
			float(creature_profile_max["target_query_ms"]),
			float(creature_profile_max["movement_reproduction_ms"]),
			float(creature_profile["brain_updates"]),
			int(creature_profile_max["brain_updates"]),
			int(creature_profile["partner_queries"]),
			int(creature_profile["partner_candidate_visits"]),
			int(creature_profile["reproduction_queries"]),
			int(creature_profile["reproduction_candidate_visits"]),
		]
	)
	var sensor_profile: Dictionary = core.creatures.get_sensor_cache_profile()
	print(
		(
			"SENSOR_CACHE_PROFILE calls=%d unchanged=%d deferred=%d rebuilds=%d "
			+ "targets=%d/%d/%d"
		)
		% [
			int(sensor_profile.get("refresh_calls", 0)),
			int(sensor_profile.get("unchanged_refreshes", 0)),
			int(sensor_profile.get("deferred_refreshes", 0)),
			int(sensor_profile.get("rebuild_count", 0)),
			int(sensor_profile.get("food_targets", 0)),
			int(sensor_profile.get("water_targets", 0)),
			int(sensor_profile.get("shelter_targets", 0)),
		]
	)
	print(
		"WORLD_DIFFUSION_PROFILE food_cells=%d scratch_cells=%d same_size=%s"
		% [
			core.world.food.size(),
			core.world._tmp_food.size(),
			"yes" if core.world.food.size() == core.world._tmp_food.size() else "no",
		]
	)

	var batch_core: SimulationCoreScript = SimulationCoreScript.new(
		4242,
		48,
		48,
		_population,
		_population,
		"temperate",
		180.0
	)
	var batch_times: Array[float] = []
	batch_times.resize(batch_core.CREATURE_BATCH_COUNT)
	batch_times.fill(0.0)
	var batch_samples: Array[Array] = []
	var batch_brain_totals: Array[int] = []
	var batch_rebuilds: Array[int] = []
	var batch_sample_count: int = 18
	for batch_index in range(batch_core.CREATURE_BATCH_COUNT):
		batch_samples.append([])
		batch_brain_totals.append(0)
		batch_rebuilds.append(0)
	for _warmup_index in range(3):
		batch_core.world.step(batch_core.MACRO_STEP_SIZE)
		batch_core.creatures.set_profiling_enabled(false)
		for batch_index in range(batch_core.CREATURE_BATCH_COUNT):
			batch_core.creatures.step_batch(
				batch_core.world,
				batch_core.MACRO_STEP_SIZE,
				batch_index,
				batch_core.CREATURE_BATCH_COUNT
			)
	for _macro_index in range(batch_sample_count):
		batch_core.world.step(batch_core.MACRO_STEP_SIZE)
		batch_core.creatures.set_profiling_enabled(true)
		for batch_index in range(batch_core.CREATURE_BATCH_COUNT):
			var started: int = Time.get_ticks_usec()
			batch_core.creatures.step_batch(
				batch_core.world,
				batch_core.MACRO_STEP_SIZE,
				batch_index,
				batch_core.CREATURE_BATCH_COUNT
			)
			var elapsed_ms: float = float(Time.get_ticks_usec() - started) / 1000.0
			batch_times[batch_index] = batch_times[batch_index] + elapsed_ms
			batch_samples[batch_index].append(elapsed_ms)
			batch_brain_totals[batch_index] += int(
				batch_core.creatures.last_step_profile.get("brain_updates", 0)
			)
			if bool(batch_core.creatures.last_step_profile.get("spatial_index_rebuilt", false)):
				batch_rebuilds[batch_index] += 1
	print(
		"CREATURE_BATCH_PROFILE batch0_ms=%.3f batch1_ms=%.3f batch2_ms=%.3f batch3_ms=%.3f batch4_ms=%.3f batch5_ms=%.3f"
		% [
		batch_times[0] / float(batch_sample_count),
		batch_times[1] / float(batch_sample_count),
		batch_times[2] / float(batch_sample_count),
		batch_times[3] / float(batch_sample_count),
		batch_times[4] / float(batch_sample_count),
		batch_times[5] / float(batch_sample_count),
		]
	)
	print(
		(
			"CREATURE_BATCH_TAIL p95_ms=%.3f/%.3f/%.3f/%.3f/%.3f/%.3f "
			+ "max_ms=%.3f/%.3f/%.3f/%.3f/%.3f/%.3f"
		)
		% [
			_percentile(batch_samples[0], 0.95),
			_percentile(batch_samples[1], 0.95),
			_percentile(batch_samples[2], 0.95),
			_percentile(batch_samples[3], 0.95),
			_percentile(batch_samples[4], 0.95),
			_percentile(batch_samples[5], 0.95),
			_max_value(batch_samples[0]),
			_max_value(batch_samples[1]),
			_max_value(batch_samples[2]),
			_max_value(batch_samples[3]),
			_max_value(batch_samples[4]),
			_max_value(batch_samples[5]),
		]
	)
	print(
		(
			"CREATURE_BATCH_WORK brain_updates=%d/%d/%d/%d/%d/%d "
			+ "spatial_rebuilds=%d/%d/%d/%d/%d/%d"
		)
		% [
			batch_brain_totals[0] / batch_sample_count,
			batch_brain_totals[1] / batch_sample_count,
			batch_brain_totals[2] / batch_sample_count,
			batch_brain_totals[3] / batch_sample_count,
			batch_brain_totals[4] / batch_sample_count,
			batch_brain_totals[5] / batch_sample_count,
			batch_rebuilds[0],
			batch_rebuilds[1],
			batch_rebuilds[2],
			batch_rebuilds[3],
			batch_rebuilds[4],
			batch_rebuilds[5],
		]
	)
	quit(0)

func _percentile(p_samples: Array, p_ratio: float) -> float:
	if p_samples.is_empty():
		return 0.0
	var sorted: Array = p_samples.duplicate()
	sorted.sort()
	var index: int = clampi(
		ceili(float(sorted.size()) * p_ratio) - 1,
		0,
		sorted.size() - 1
	)
	return float(sorted[index])

func _max_value(p_samples: Array) -> float:
	var maximum: float = 0.0
	for value: Variant in p_samples:
		maximum = maxf(maximum, float(value))
	return maximum

func _parse_arguments() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	for i in range(args.size()):
		match args[i]:
			"--population":
				if i + 1 < args.size():
					_population = clampi(args[i + 1].to_int(), 1, 1000)
			"--steps":
				if i + 1 < args.size():
					_steps = clampi(args[i + 1].to_int(), 1, 1000)
