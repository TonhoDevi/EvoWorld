class_name SaveState
extends RefCounted

const SaveConfigScript = preload("res://src/config/save_config.gd")
const SaveMigratorScript = preload("res://src/save/save_migrator.gd")
const SaveValidatorScript = preload("res://src/save/save_validator.gd")
const WorldSaveStateScript = preload("res://src/save/world_save_state.gd")
const CreatureSaveStateScript = preload("res://src/save/creature_save_state.gd")
const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const FixedStepClockScript = preload("res://src/core/fixed_step_clock.gd")
const DayCycleScript = preload("res://src/environment/day_cycle.gd")
const SimulationMetricsScript = preload("res://src/metrics/simulation_metrics.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")

var last_error: String = ""

func capture(p_core: Variant) -> Dictionary:
	last_error = ""
	if p_core == null:
		last_error = "simulation_core_is_null"
		return {}

	var world_data: Dictionary = {}
	if p_core.world != null:
		world_data = WorldSaveStateScript.capture(p_core.world)

	var creature_data: Dictionary = {}
	if p_core.creatures != null:
		creature_data = CreatureSaveStateScript.capture_system(p_core.creatures)

	var clock_data: Dictionary = _capture_clock(p_core.clock)
	var day_data: Dictionary = _capture_day_cycle(p_core.day_cycle)
	var metrics_data: Dictionary = _capture_metrics(p_core.metrics)

	var rng_state: Dictionary = {
		"world": world_data.get("rng", {"seed": "0", "state": "0"}),
		"creatures": creature_data.get("rng", {"seed": "0", "state": "0"}),
		"genetics": creature_data.get("genetics", {}).get("rng", {"seed": "0", "state": "0"}),
		"day_cycle": day_data.get("rng", {"seed": "0", "state": "0"}),
	}

	return {
		"format": SaveConfigScript.SAVE_FORMAT,
		"version": SaveConfigScript.CURRENT_VERSION,
		"seed": str(p_core.seed),
		"life_form": LifeFormScript.key(p_core.life_form),
		"step_count": int(p_core.step_count),
		"creature_batch_index": clampi(int(p_core.creature_batch_index), 0, 5),
		"world": world_data,
		"creatures": creature_data,
		"clock": clock_data,
		"day_cycle": day_data,
		"rng_state": rng_state,
		"metrics": metrics_data,
	}

func capture_state(p_core: Variant) -> Dictionary:
	return capture(p_core)

func restore(p_core: Variant, p_data: Dictionary) -> bool:
	last_error = ""
	if p_core == null:
		last_error = "simulation_core_is_null"
		return false
	if p_data.is_empty():
		last_error = "save_data_is_empty"
		return false

	var candidate: Dictionary = p_data
	var detected: int = SaveConfigScript.detected_version(candidate)
	if detected > SaveConfigScript.CURRENT_VERSION:
		last_error = "save_from_newer_version"
		return false
	if detected < SaveConfigScript.CURRENT_VERSION:
		var migrator: SaveMigrator = SaveMigratorScript.new()
		candidate = migrator.migrate(candidate, SaveConfigScript.CURRENT_VERSION)
		if candidate.is_empty():
			last_error = migrator.get_last_error()
			return false

	var validator: SaveValidator = SaveValidatorScript.new()
	if not validator.validate(candidate):
		last_error = validator.get_last_error()
		return false

	p_core.seed = _parse_int64_text(str(candidate.get("seed", "0")), p_core.seed)
	p_core.life_form = LifeFormScript.normalize(candidate.get("life_form", "mammal"))
	p_core.step_count = maxi(_variant_int(candidate.get("step_count", 0), 0), 0)
	p_core.creature_batch_index = clampi(
		_variant_int(candidate.get("creature_batch_index", 0), 0),
		0,
		5
	)

	var world_data: Dictionary = candidate["world"]
	if p_core.world == null:
		p_core.world = WorldGridScript.new(
			_variant_int(world_data["width"], 48),
			_variant_int(world_data["height"], 48),
			p_core.seed,
			str(world_data["preset"])
		)
	if not WorldSaveStateScript.restore(p_core.world, world_data):
		last_error = "failed_to_restore_world"
		return false

	var creature_data: Dictionary = candidate["creatures"]
	if p_core.creatures == null:
		p_core.creatures = CreatureSystemScript.new(
			p_core.seed,
			0,
			_variant_int(creature_data["max_population"], 180)
		)
	if not CreatureSaveStateScript.restore_system(
		p_core.creatures,
		creature_data,
		p_core.world
	):
		last_error = "failed_to_restore_creatures"
		return false
	p_core.creatures.simulation_step = p_core.step_count + int(p_core.creature_batch_index != 0)

	if p_core.clock == null:
		p_core.clock = FixedStepClockScript.new()
	_restore_clock(p_core.clock, candidate["clock"])

	if p_core.day_cycle == null:
		p_core.day_cycle = DayCycleScript.new(p_core.seed)
	_restore_day_cycle(p_core.day_cycle, candidate["day_cycle"])

	if p_core.metrics == null:
		p_core.metrics = SimulationMetricsScript.new()
	_restore_metrics(p_core.metrics, candidate.get("metrics", {}))
	return true

func apply_state(p_core: Variant, p_data: Dictionary) -> bool:
	return restore(p_core, p_data)

func create_core(p_data: Dictionary) -> Variant:
	last_error = ""
	if p_data.is_empty():
		last_error = "save_data_is_empty"
		return null

	var candidate: Dictionary = p_data
	var detected: int = SaveConfigScript.detected_version(candidate)
	if detected > SaveConfigScript.CURRENT_VERSION:
		last_error = "save_from_newer_version"
		return null
	if detected < SaveConfigScript.CURRENT_VERSION:
		var migrator: SaveMigrator = SaveMigratorScript.new()
		candidate = migrator.migrate(candidate, SaveConfigScript.CURRENT_VERSION)
		if candidate.is_empty():
			last_error = migrator.get_last_error()
			return null

	var validator: SaveValidator = SaveValidatorScript.new()
	if not validator.validate(candidate):
		last_error = validator.get_last_error()
		return null

	var world_data: Dictionary = candidate["world"]
	var creature_data: Dictionary = candidate["creatures"]
	var seed: int = _parse_int64_text(str(candidate.get("seed", "0")), 0)
	var width: int = _variant_int(world_data["width"], 48)
	var height: int = _variant_int(world_data["height"], 48)
	var creature_count: int = (creature_data["creatures"] as Array).size()
	var max_population: int = _variant_int(creature_data["max_population"], 180)
	var preset: String = str(world_data["preset"])
	var day_duration: float = float(candidate["day_cycle"]["duration_seconds"])
	var life_form: int = LifeFormScript.normalize(candidate.get("life_form", "mammal"))

	var core: SimulationCoreScript = SimulationCoreScript.new(
		seed,
		width,
		height,
		creature_count,
		max_population,
		preset,
		day_duration,
		life_form
	)
	if not restore(core, candidate):
		return null
	return core

func get_last_error() -> String:
	return last_error

func _capture_clock(p_clock: Variant) -> Dictionary:
	if p_clock == null:
		return {
			"step_size": 0.1,
			"accumulator": 0.0,
			"time_scale": 1.0,
			"running": true,
			"max_steps_per_frame": 120,
		}
	return {
		"step_size": float(p_clock.step_size),
		"accumulator": float(p_clock.accumulator),
		"time_scale": float(p_clock.time_scale),
		"running": bool(p_clock.running),
		"max_steps_per_frame": int(p_clock.max_steps_per_frame),
	}

func _capture_day_cycle(p_cycle: Variant) -> Dictionary:
	if p_cycle == null:
		return {}
	return {
		"phase": float(p_cycle.phase),
		"duration_seconds": float(p_cycle.duration_seconds),
		"elapsed_seconds": float(p_cycle.elapsed_seconds),
		"weather": int(p_cycle.weather),
		"weather_timer": float(p_cycle.weather_timer),
		"temperature_offset": float(p_cycle.temperature_offset),
		"rng": _capture_rng(p_cycle._rng, "0"),
	}

func _capture_metrics(p_metrics: Variant) -> Dictionary:
	if p_metrics == null:
		return {"history": []}
	var history: Array = []
	for entry in p_metrics.history:
		history.append(entry.duplicate(true))
	return {
		"history": history,
		"max_history_entries": maxi(_variant_int(p_metrics.get("max_history_entries"), 3600), 1),
	}

func _restore_clock(p_clock: Variant, p_data: Dictionary) -> void:
	p_clock.step_size = float(p_data.get("step_size", 0.1))
	p_clock.accumulator = float(p_data.get("accumulator", 0.0))
	p_clock.time_scale = float(p_data.get("time_scale", 1.0))
	p_clock.running = bool(p_data.get("running", true))
	p_clock.max_steps_per_frame = _variant_int(p_data.get("max_steps_per_frame", 120), 120)

func _restore_day_cycle(p_cycle: Variant, p_data: Dictionary) -> void:
	p_cycle.phase = float(p_data.get("phase", 0.25))
	p_cycle.duration_seconds = float(p_data.get("duration_seconds", 180.0))
	p_cycle.elapsed_seconds = float(p_data.get("elapsed_seconds", 45.0))
	p_cycle.weather = _variant_int(p_data.get("weather", 0), 0)
	p_cycle.weather_timer = float(p_data.get("weather_timer", 60.0))
	p_cycle.temperature_offset = float(p_data.get("temperature_offset", 0.0))
	var rng_data: Dictionary = p_data.get("rng", {})
	_restore_rng(p_cycle._rng, rng_data)

func _restore_metrics(p_metrics: Variant, p_data: Dictionary) -> void:
	p_metrics.history.clear()
	p_metrics.max_history_entries = maxi(
		_variant_int(p_data.get("max_history_entries", 3600), 3600),
		1
	)
	var history: Array = p_data.get("history", [])
	for entry in history:
		if typeof(entry) == TYPE_DICTIONARY:
			p_metrics.history.append(entry.duplicate(true))
			var excess: int = p_metrics.history.size() - p_metrics.max_history_entries
			if excess > 0:
				p_metrics.history = p_metrics.history.slice(excess, p_metrics.history.size())

func _variant_int(p_value: Variant, p_default: int) -> int:
	match typeof(p_value):
		TYPE_INT:
			return int(p_value)
		TYPE_FLOAT:
			if p_value == p_value and p_value != INF and p_value != -INF:
				return int(p_value)
		TYPE_STRING:
			var text: String = str(p_value)
			if text.is_valid_int():
				return int(text)
	return p_default

func _capture_rng(p_rng: Variant, p_default_seed: String = "0") -> Dictionary:
	var seed_text: String = p_default_seed
	var state_text: String = "0"
	if p_rng != null:
		var seed_value: Variant = p_rng.get("seed")
		if seed_value != null:
			seed_text = str(seed_value)
		var state_value: Variant = p_rng.get("state")
		if state_value != null:
			state_text = str(state_value)
	return {
		"seed": seed_text,
		"state": state_text,
	}

func _restore_rng(p_rng: Variant, p_data: Dictionary) -> void:
	if p_rng == null:
		return
	p_rng.set("seed", _variant_int(p_data.get("seed", 0), 0))
	p_rng.set("state", _variant_int(p_data.get("state", 0), 0))

func _parse_int64_text(p_text: String, p_default: int) -> int:
	if p_text.is_valid_int():
		return int(p_text)
	return p_default
