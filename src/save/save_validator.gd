class_name SaveValidator
extends RefCounted

const SaveConfigScript = preload("res://src/config/save_config.gd")
const SaveMigratorScript = preload("res://src/save/save_migrator.gd")

var last_error: String = ""

func validate(p_data: Dictionary) -> bool:
	last_error = ""
	if p_data.is_empty():
		last_error = "save_data_is_empty"
		return false
	if not _validate_plain_data(p_data):
		last_error = "save_contains_non_plain_data"
		return false
	if not _is_evoworld_save(p_data):
		last_error = "save_is_not_evoworld_format"
		return false

	var candidate: Dictionary = p_data
	var detected: int = _detected_version(candidate)
	if detected < 0:
		last_error = "invalid_save_version"
		return false
	if detected > SaveConfigScript.CURRENT_VERSION:
		last_error = "save_from_newer_version"
		return false
	if detected < SaveConfigScript.CURRENT_VERSION:
		var migrator: SaveMigrator = SaveMigratorScript.new()
		candidate = migrator.migrate(candidate, SaveConfigScript.CURRENT_VERSION)
		if candidate.is_empty():
			last_error = migrator.get_last_error()
			return false

	if not candidate.has("format") or str(candidate["format"]) != SaveConfigScript.SAVE_FORMAT:
		last_error = "invalid_save_format"
		return false
	if not candidate.has("version") or not _is_integer(candidate["version"]):
		last_error = "invalid_save_version"
		return false
	if _variant_int(candidate["version"], -1) != SaveConfigScript.CURRENT_VERSION:
		last_error = "save_version_not_current"
		return false

	if not candidate.has("seed"):
		last_error = "missing_seed"
		return false
	if not _validate_seed(candidate["seed"]):
		last_error = "invalid_seed"
		return false
	if not candidate.has("step_count") or not _is_integer(candidate["step_count"]):
		last_error = "invalid_step_count"
		return false
	if _variant_int(candidate["step_count"], -1) < 0:
		last_error = "invalid_step_count"
		return false

	if not candidate.has("world") or typeof(candidate["world"]) != TYPE_DICTIONARY:
		last_error = "missing_world_state"
		return false
	if not _validate_world(candidate["world"]):
		return false

	if not candidate.has("creatures") or typeof(candidate["creatures"]) != TYPE_DICTIONARY:
		last_error = "missing_creature_state"
		return false
	if not _validate_creatures(candidate["creatures"], candidate["world"]):
		return false

	if not candidate.has("clock") or typeof(candidate["clock"]) != TYPE_DICTIONARY:
		last_error = "missing_clock_state"
		return false
	if not _validate_clock(candidate["clock"]):
		return false

	if not candidate.has("day_cycle") or typeof(candidate["day_cycle"]) != TYPE_DICTIONARY:
		last_error = "missing_day_cycle_state"
		return false
	if not _validate_day_cycle(candidate["day_cycle"]):
		return false

	if candidate.has("rng_state"):
		if typeof(candidate["rng_state"]) != TYPE_DICTIONARY:
			last_error = "invalid_top_rng_state"
			return false
	if candidate.has("metrics"):
		if typeof(candidate["metrics"]) != TYPE_DICTIONARY:
			last_error = "invalid_metrics_state"
			return false
		if candidate["metrics"].has("history") and typeof(candidate["metrics"]["history"]) != TYPE_ARRAY:
			last_error = "invalid_metrics_history"
			return false

	return true

func is_valid(p_data: Dictionary) -> bool:
	return validate(p_data)

func validate_save(p_data: Dictionary) -> bool:
	return validate(p_data)

func get_last_error() -> String:
	return last_error

func _is_evoworld_save(p_data: Dictionary) -> bool:
	if p_data.has("format") and str(p_data["format"]).begins_with("evoworld"):
		return true
	return p_data.has("world") or p_data.has("creatures") or p_data.has("rng_state")

func _detected_version(p_data: Dictionary) -> int:
	if p_data.has("version"):
		return _variant_int(p_data["version"], -1)
	if p_data.has("format_version"):
		return _variant_int(p_data["format_version"], -1)
	return 0

func _validate_plain_data(p_value: Variant) -> bool:
	match typeof(p_value):
		TYPE_NIL:
			return false
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return typeof(p_value) != TYPE_FLOAT or _is_finite_float(float(p_value))
		TYPE_ARRAY:
			for item in p_value:
				if not _validate_plain_data(item):
					return false
			return true
		TYPE_DICTIONARY:
			for key in p_value:
				if typeof(key) != TYPE_STRING:
					return false
				if not _validate_plain_data(p_value[key]):
					return false
			return true
	return false

func _validate_world(p_world: Dictionary) -> bool:
	for key in ["width", "height", "preset", "terrain", "water", "food", "capacity", "rainfall", "ambient_temperature", "ocean_margin", "bloom_timer", "rng"]:
		if not p_world.has(key):
			last_error = "world_missing_" + str(key)
			return false

	if not _is_integer(p_world["width"]) or not _is_integer(p_world["height"]):
		last_error = "invalid_world_dimensions"
		return false
	var width: int = _variant_int(p_world["width"], 0)
	var height: int = _variant_int(p_world["height"], 0)
	if width < 1 or height < 1 or width * height > 1_000_000:
		last_error = "invalid_world_dimensions"
		return false
	if typeof(p_world["preset"]) != TYPE_STRING:
		last_error = "invalid_world_preset"
		return false

	var size: int = width * height
	if not _validate_int_array(p_world["terrain"], size, 0, 6):
		last_error = "invalid_world_terrain"
		return false
	if not _validate_float_array(p_world["water"], size, 0.0, 100.0):
		last_error = "invalid_world_water"
		return false
	if not _validate_float_array(p_world["food"], size, 0.0, 10.0):
		last_error = "invalid_world_food"
		return false
	if not _validate_float_array(p_world["capacity"], size, 0.0, 10.0):
		last_error = "invalid_world_capacity"
		return false
	if not _validate_float_value(p_world["rainfall"], 0.0, 10.0):
		last_error = "invalid_world_rainfall"
		return false
	if not _validate_float_value(p_world["ambient_temperature"], -100.0, 100.0):
		last_error = "invalid_world_temperature"
		return false
	if not _is_integer(p_world["ocean_margin"]) or _variant_int(p_world["ocean_margin"], -1) < 0 or _variant_int(p_world["ocean_margin"], 999) > 32:
		last_error = "invalid_ocean_margin"
		return false
	if not _validate_float_value(p_world["bloom_timer"], 0.0, 1_000_000.0):
		last_error = "invalid_world_bloom_timer"
		return false
	if typeof(p_world["rng"]) != TYPE_DICTIONARY:
		last_error = "invalid_world_rng"
		return false
	if not _validate_rng(p_world["rng"]):
		last_error = "invalid_world_rng"
		return false
	return true

func _validate_creatures(p_system: Dictionary, p_world: Dictionary) -> bool:
	for key in ["next_id", "max_population", "rng", "genetics", "mutation_enabled", "birth_count", "death_count", "food_obtained_total", "creatures"]:
		if not p_system.has(key):
			last_error = "creatures_missing_" + str(key)
			return false

	if not _is_integer(p_system["next_id"]) or _variant_int(p_system["next_id"], 0) < 1:
		last_error = "invalid_next_creature_id"
		return false
	if not _is_integer(p_system["max_population"]) or _variant_int(p_system["max_population"], 0) < 1:
		last_error = "invalid_population_limit"
		return false
	if typeof(p_system["mutation_enabled"]) != TYPE_BOOL:
		last_error = "invalid_mutation_enabled"
		return false
	if not _is_integer(p_system["birth_count"]) or _variant_int(p_system["birth_count"], -1) < 0:
		last_error = "invalid_birth_count"
		return false
	if not _is_integer(p_system["death_count"]) or _variant_int(p_system["death_count"], -1) < 0:
		last_error = "invalid_death_count"
		return false
	if not _validate_float_value(p_system["food_obtained_total"], 0.0, 1_000_000_000.0):
		last_error = "invalid_food_obtained_total"
		return false
	if typeof(p_system["rng"]) != TYPE_DICTIONARY or not _validate_rng(p_system["rng"]):
		last_error = "invalid_creature_rng"
		return false
	if typeof(p_system["genetics"]) != TYPE_DICTIONARY:
		last_error = "invalid_genetics_state"
		return false
	var genetics: Dictionary = p_system["genetics"]
	if not genetics.has("mutation_rate") or not genetics.has("mutation_strength") or not genetics.has("rng"):
		last_error = "invalid_genetics_state"
		return false
	if not _validate_float_value(genetics["mutation_rate"], 0.0, 1.0):
		last_error = "invalid_mutation_rate"
		return false
	if not _validate_float_value(genetics["mutation_strength"], 0.0, 10_000.0):
		last_error = "invalid_mutation_strength"
		return false
	if typeof(genetics["rng"]) != TYPE_DICTIONARY or not _validate_rng(genetics["rng"]):
		last_error = "invalid_genetics_rng"
		return false

	if typeof(p_system["creatures"]) != TYPE_ARRAY:
		last_error = "invalid_creature_array"
		return false
	var creatures: Array = p_system["creatures"]
	var max_population: int = _variant_int(p_system["max_population"], 0)
	if creatures.size() > max_population:
		last_error = "creature_population_exceeds_limit"
		return false

	var width: int = _variant_int(p_world["width"], 48)
	var height: int = _variant_int(p_world["height"], 48)
	for creature in creatures:
		if typeof(creature) != TYPE_DICTIONARY:
			last_error = "invalid_creature_entry"
			return false
		if not _validate_creature(creature, width, height):
			return false
	return true

func _validate_creature(p_creature: Dictionary, p_width: int, p_height: int) -> bool:
	var required: Array[String] = [
		"id", "position", "energy", "thirst", "age", "hunger", "tiredness",
		"mood", "anxiety", "body_temperature", "shelter", "disease_remaining",
		"immunity_remaining", "health", "resting", "hidden_state", "brain_activity",
		"pregnant", "gestation_remaining", "partner_id", "generation", "genome",
		"reproduction_cooldown", "wander_angle", "last_movement", "food_obtained", "alive",
	]
	for key in required:
		if not p_creature.has(key):
			last_error = "creature_missing_" + str(key)
			return false

	if not _is_integer(p_creature["id"]) or _variant_int(p_creature["id"], 0) < 0:
		last_error = "invalid_creature_id"
		return false
	if typeof(p_creature["position"]) != TYPE_ARRAY or p_creature["position"].size() != 2:
		last_error = "invalid_creature_position"
		return false
	var creature_x: float = _variant_float(p_creature["position"][0], -INF)
	var creature_y: float = _variant_float(p_creature["position"][1], -INF)
	if creature_x == -INF or creature_y == -INF or creature_x < 0.0 or creature_x >= float(p_width) or creature_y < 0.0 or creature_y >= float(p_height):
		last_error = "invalid_creature_position"
		return false

	if not _validate_float_value(p_creature["energy"], 0.0, 100.0):
		last_error = "invalid_creature_energy"
		return false
	if not _validate_float_value(p_creature["thirst"], 0.0, 100.0):
		last_error = "invalid_creature_thirst"
		return false
	if not _validate_float_value(p_creature["age"], 0.0, 1_000_000.0):
		last_error = "invalid_creature_age"
		return false
	if not _validate_float_value(p_creature["hunger"], 0.0, 100.0):
		last_error = "invalid_creature_hunger"
		return false
	if not _validate_float_value(p_creature["tiredness"], 0.0, 100.0):
		last_error = "invalid_creature_tiredness"
		return false
	if not _validate_float_value(p_creature["mood"], 0.0, 1.0):
		last_error = "invalid_creature_mood"
		return false
	if not _validate_float_value(p_creature["anxiety"], 0.0, 1.0):
		last_error = "invalid_creature_anxiety"
		return false
	if not _validate_float_value(p_creature["body_temperature"], -100.0, 100.0):
		last_error = "invalid_creature_temperature"
		return false
	if not _validate_float_value(p_creature["shelter"], 0.0, 1.0):
		last_error = "invalid_creature_shelter"
		return false
	if not _validate_float_value(p_creature["disease_remaining"], 0.0, 1_000_000.0):
		last_error = "invalid_disease_remaining"
		return false
	if not _validate_float_value(p_creature["immunity_remaining"], 0.0, 1_000_000.0):
		last_error = "invalid_immunity_remaining"
		return false
	if not _validate_float_value(p_creature["health"], 0.0, 1.0):
		last_error = "invalid_creature_health"
		return false
	if typeof(p_creature["resting"]) != TYPE_BOOL or typeof(p_creature["pregnant"]) != TYPE_BOOL or typeof(p_creature["alive"]) != TYPE_BOOL:
		last_error = "invalid_creature_boolean"
		return false
	if not _validate_float_array(p_creature["hidden_state"], 6, -10_000.0, 10_000.0):
		last_error = "invalid_hidden_state"
		return false
	if not _validate_float_value(p_creature["brain_activity"], 0.0, 1.0):
		last_error = "invalid_brain_activity"
		return false
	if not _validate_float_value(p_creature["gestation_remaining"], 0.0, 1_000_000.0):
		last_error = "invalid_gestation_remaining"
		return false
	if not _is_integer(p_creature["partner_id"]) or not _is_integer(p_creature["generation"]):
		last_error = "invalid_creature_partner_or_generation"
		return false
	if _variant_int(p_creature["generation"], -1) < 0:
		last_error = "invalid_creature_generation"
		return false
	if not _validate_float_value(p_creature["reproduction_cooldown"], 0.0, 1_000_000.0):
		last_error = "invalid_reproduction_cooldown"
		return false
	if not _validate_float_value(p_creature["wander_angle"], -1_000_000.0, 1_000_000.0):
		last_error = "invalid_wander_angle"
		return false
	if typeof(p_creature["last_movement"]) != TYPE_ARRAY or p_creature["last_movement"].size() != 2:
		last_error = "invalid_last_movement"
		return false
	if not _validate_float_value(p_creature["last_movement"][0], -1_000_000.0, 1_000_000.0):
		last_error = "invalid_last_movement"
		return false
	if not _validate_float_value(p_creature["last_movement"][1], -1_000_000.0, 1_000_000.0):
		last_error = "invalid_last_movement"
		return false
	if not _validate_float_value(p_creature["food_obtained"], 0.0, 1_000_000_000.0):
		last_error = "invalid_food_obtained"
		return false

	if typeof(p_creature["genome"]) != TYPE_DICTIONARY:
		last_error = "invalid_creature_genome"
		return false
	return _validate_genome(p_creature["genome"])

func _validate_genome(p_genome: Dictionary) -> bool:
	var required: Array[String] = [
		"input_weights", "input_biases", "output_weights", "output_biases",
		"speed", "metabolism", "perception", "sex", "lifespan",
		"disease_resistance", "rest_efficiency",
	]
	for key in required:
		if not p_genome.has(key):
			last_error = "genome_missing_" + str(key)
			return false
	if not _validate_float_array(p_genome["input_weights"], 96, -10_000.0, 10_000.0):
		last_error = "invalid_genome_input_weights"
		return false
	if not _validate_float_array(p_genome["input_biases"], 6, -10_000.0, 10_000.0):
		last_error = "invalid_genome_input_biases"
		return false
	if not _validate_float_array(p_genome["output_weights"], 24, -10_000.0, 10_000.0):
		last_error = "invalid_genome_output_weights"
		return false
	if not _validate_float_array(p_genome["output_biases"], 4, -10_000.0, 10_000.0):
		last_error = "invalid_genome_output_biases"
		return false
	if not _validate_float_value(p_genome["speed"], 0.65, 1.5):
		last_error = "invalid_genome_speed"
		return false
	if not _validate_float_value(p_genome["metabolism"], 0.55, 1.35):
		last_error = "invalid_genome_metabolism"
		return false
	if not _validate_float_value(p_genome["perception"], 0.65, 1.5):
		last_error = "invalid_genome_perception"
		return false
	if not _validate_float_value(p_genome["sex"], 0.0, 1.0):
		last_error = "invalid_genome_sex"
		return false
	if not _validate_float_value(p_genome["lifespan"], 45.0, 110.0):
		last_error = "invalid_genome_lifespan"
		return false
	if not _validate_float_value(p_genome["disease_resistance"], 0.45, 1.75):
		last_error = "invalid_genome_disease_resistance"
		return false
	if not _validate_float_value(p_genome["rest_efficiency"], 0.55, 1.45):
		last_error = "invalid_genome_rest_efficiency"
		return false
	return true

func _validate_clock(p_clock: Dictionary) -> bool:
	var required: Array[String] = ["step_size", "accumulator", "time_scale", "running", "max_steps_per_frame"]
	for key in required:
		if not p_clock.has(key):
			last_error = "clock_missing_" + str(key)
			return false
	if not _validate_float_value(p_clock["step_size"], 0.001, 100.0):
		last_error = "invalid_clock_step_size"
		return false
	if not _validate_float_value(p_clock["accumulator"], 0.0, 100.0):
		last_error = "invalid_clock_accumulator"
		return false
	if not _validate_float_value(p_clock["time_scale"], 0.25, 4.0):
		last_error = "invalid_clock_time_scale"
		return false
	if typeof(p_clock["running"]) != TYPE_BOOL:
		last_error = "invalid_clock_running"
		return false
	if not _is_integer(p_clock["max_steps_per_frame"]) or _variant_int(p_clock["max_steps_per_frame"], 0) < 1:
		last_error = "invalid_clock_max_steps"
		return false
	return true

func _validate_day_cycle(p_cycle: Dictionary) -> bool:
	var required: Array[String] = ["phase", "duration_seconds", "elapsed_seconds", "weather", "weather_timer", "temperature_offset", "rng"]
	for key in required:
		if not p_cycle.has(key):
			last_error = "day_cycle_missing_" + str(key)
			return false
	if not _validate_float_value(p_cycle["phase"], 0.0, 1.0):
		last_error = "invalid_day_phase"
		return false
	if not _validate_float_value(p_cycle["duration_seconds"], 30.0, 3600.0):
		last_error = "invalid_day_duration"
		return false
	if not _validate_float_value(p_cycle["elapsed_seconds"], 0.0, 3600.0):
		last_error = "invalid_day_elapsed"
		return false
	if not _is_integer(p_cycle["weather"]) or _variant_int(p_cycle["weather"], -1) < 0 or _variant_int(p_cycle["weather"], 4) > 3:
		last_error = "invalid_weather"
		return false
	if not _validate_float_value(p_cycle["weather_timer"], 0.0, 1_000_000.0):
		last_error = "invalid_weather_timer"
		return false
	if not _validate_float_value(p_cycle["temperature_offset"], -100.0, 100.0):
		last_error = "invalid_temperature_offset"
		return false
	if typeof(p_cycle["rng"]) != TYPE_DICTIONARY or not _validate_rng(p_cycle["rng"]):
		last_error = "invalid_day_cycle_rng"
		return false
	return true

func _validate_rng(p_rng: Dictionary) -> bool:
	if not p_rng.has("seed") or not p_rng.has("state"):
		return false
	return _validate_seed(p_rng["seed"]) and _validate_seed(p_rng["state"])

func _validate_seed(p_value: Variant) -> bool:
	match typeof(p_value):
		TYPE_INT:
			return true
		TYPE_FLOAT:
			return p_value == floorf(p_value) and _is_finite_float(float(p_value))
		TYPE_STRING:
			return str(p_value).is_valid_int()
	return false

func _validate_int_array(p_value: Variant, p_size: int, p_min: int, p_max: int) -> bool:
	if typeof(p_value) != TYPE_ARRAY or p_value.size() != p_size:
		return false
	for value in p_value:
		if not _is_integer(value):
			return false
		var integer: int = _variant_int(value, p_min - 1)
		if integer < p_min or integer > p_max:
			return false
	return true

func _validate_float_array(p_value: Variant, p_size: int, p_min: float, p_max: float) -> bool:
	if typeof(p_value) != TYPE_ARRAY or p_value.size() != p_size:
		return false
	for value in p_value:
		if not _validate_float_value(value, p_min, p_max):
			return false
	return true

func _validate_float_value(p_value: Variant, p_min: float, p_max: float) -> bool:
	match typeof(p_value):
		TYPE_INT:
			var integer: float = float(p_value)
			return integer >= p_min and integer <= p_max
		TYPE_FLOAT:
			var value: float = float(p_value)
			return _is_finite_float(value) and value >= p_min and value <= p_max
	return false

func _is_integer(p_value: Variant) -> bool:
	match typeof(p_value):
		TYPE_INT:
			return true
		TYPE_FLOAT:
			var value: float = float(p_value)
			return _is_finite_float(value) and value == floorf(value)
	return false

func _is_finite_float(p_value: float) -> bool:
	return p_value == p_value and p_value != INF and p_value != -INF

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

func _variant_float(p_value: Variant, p_default: float) -> float:
	match typeof(p_value):
		TYPE_INT:
			return float(p_value)
		TYPE_FLOAT:
			if p_value == p_value and p_value != INF and p_value != -INF:
				return float(p_value)
	return p_default
