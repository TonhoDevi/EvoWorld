class_name SaveValidator
extends RefCounted

const SaveConfigScript = preload("res://src/config/save_config.gd")
const SaveMigratorScript = preload("res://src/save/save_migrator.gd")
const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const LineageSystemScript = preload("res://src/evolution/lineage/lineage_system.gd")
const PhenotypeScript = preload("res://src/evolution/phenotype/phenotype.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")
const MemoryStoreScript = preload("res://src/creatures/memory/memory_store.gd")
const MemoryRecordScript = preload("res://src/creatures/memory/memory_record.gd")
const TerritorySystemScript = preload("res://src/ecology/territory/territory_system.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")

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
	var detected: int = SaveConfigScript.detected_version(candidate)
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
	if not candidate.has("life_form") or str(candidate["life_form"]) not in [
		"mammal",
		"reptile",
		"bird",
	]:
		last_error = "invalid_life_form"
		return false
	if (
		not candidate.has("creature_batch_index")
		or not _is_integer(candidate["creature_batch_index"])
		or _variant_int(candidate["creature_batch_index"], -1) < 0
		or _variant_int(candidate["creature_batch_index"], -1)
		>= SimulationCoreScript.CREATURE_BATCH_COUNT
	):
		last_error = "invalid_creature_batch_index"
		return false

	if not candidate.has("world") or typeof(candidate["world"]) != TYPE_DICTIONARY:
		last_error = "missing_world_state"
		return false
	if not _validate_world(candidate["world"]):
		return false

	if not candidate.has("creatures") or typeof(candidate["creatures"]) != TYPE_DICTIONARY:
		last_error = "missing_creature_state"
		return false
	var latest_step: int = int(candidate["step_count"])
	if int(candidate["creature_batch_index"]) > 0:
		latest_step += 1
	if not _validate_creatures(candidate["creatures"], candidate["world"], latest_step):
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
	for key in [
		"width",
		"height",
		"preset",
		"terrain",
		"previous_land_terrain",
		"water",
		"food",
		"capacity",
		"base_capacity",
		"rainfall",
		"ambient_temperature",
		"ocean_margin",
		"bloom_timer",
		"resource_revision",
		"height_field",
		"moisture",
		"temperature",
		"rng",
	]:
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
	if not _validate_previous_land_terrain(
		p_world["terrain"],
		p_world["previous_land_terrain"],
		size
	):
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
	if not _validate_float_array(p_world["base_capacity"], size, 0.0, 10.0):
		last_error = "invalid_world_base_capacity"
		return false
	if not _validate_float_array(p_world["height_field"], size, -1.0, 1.0):
		last_error = "invalid_world_height_field"
		return false
	if not _validate_float_array(p_world["moisture"], size, 0.0, 1.0):
		last_error = "invalid_world_moisture"
		return false
	if not _validate_float_array(p_world["temperature"], size, -100.0, 100.0):
		last_error = "invalid_world_climate_temperature"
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
	if (
		not _is_integer(p_world["resource_revision"])
		or _variant_int(p_world["resource_revision"], -1) < 0
	):
		last_error = "invalid_world_resource_revision"
		return false
	if typeof(p_world["rng"]) != TYPE_DICTIONARY:
		last_error = "invalid_world_rng"
		return false
	if not _validate_rng(p_world["rng"]):
		last_error = "invalid_world_rng"
		return false
	return true

func _validate_previous_land_terrain(
	p_terrain: Variant,
	p_previous: Variant,
	p_expected_size: int
) -> bool:
	if typeof(p_previous) != TYPE_ARRAY or p_previous.size() != p_expected_size:
		last_error = "invalid_previous_land_terrain"
		return false
	var terrain: Array = p_terrain
	var previous: Array = p_previous
	for i in range(p_expected_size):
		if not _is_integer(previous[i]):
			last_error = "invalid_previous_land_terrain"
			return false
		var value: int = _variant_int(previous[i], -99)
		var terrain_type: int = _variant_int(terrain[i], -99)
		var valid_land: bool = value in [1, 2, 3, 4]
		if terrain_type == 5:
			if not valid_land:
				last_error = "invalid_previous_land_terrain"
				return false
		elif value != -1:
			last_error = "invalid_previous_land_terrain"
			return false
	return true

func _validate_creatures(p_system: Dictionary, p_world: Dictionary, p_latest_step: int) -> bool:
	for key in ["next_id", "max_population", "rng", "genetics", "mutation_enabled", "birth_count", "death_count", "food_obtained_total", "sensor_cache", "territory", "lineages", "creatures"]:
		if not p_system.has(key):
			last_error = "creatures_missing_" + str(key)
			return false

	if not _is_integer(p_system["next_id"]) or _variant_int(p_system["next_id"], 0) < 1:
		last_error = "invalid_next_creature_id"
		return false
	if not _is_integer(p_system["max_population"]) or _variant_int(p_system["max_population"], 0) < 1:
		last_error = "invalid_population_limit"
		return false
	if (
		_variant_int(p_system["max_population"], 0)
		> TerritorySystemScript.HARD_MAX_OWNERS
	):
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
	if not _validate_sensor_cache(
		p_system["sensor_cache"],
		_variant_int(p_world["width"], 1),
		_variant_int(p_world["height"], 1)
	):
		return false

	if typeof(p_system["creatures"]) != TYPE_ARRAY:
		last_error = "invalid_creature_array"
		return false
	var creatures: Array = p_system["creatures"]
	var max_population: int = _variant_int(p_system["max_population"], 0)
	if creatures.size() > max_population:
		last_error = "creature_population_exceeds_limit"
		return false
	if (
		not p_system["lineages"] is Dictionary
		or not p_system["lineages"].has("schema_version")
		or not LineageSystemScript.validate_state(p_system["lineages"])
	):
		last_error = "invalid_lineage_state"
		return false
	var lineages: Dictionary = p_system["lineages"]

	var width: int = _variant_int(p_world["width"], 48)
	var height: int = _variant_int(p_world["height"], 48)
	var creature_alive_by_id: Dictionary = {}
	var maximum_creature_id: int = -1
	for creature: Variant in creatures:
		if typeof(creature) != TYPE_DICTIONARY:
			last_error = "invalid_creature_entry"
			return false
		var creature_data: Dictionary = creature
		if not _validate_creature(creature_data, width, height):
			return false
		if not _validate_life_state(creature_data, lineages, p_latest_step):
			return false
		var creature_id: int = _variant_int(creature_data["id"], -1)
		if creature_alive_by_id.has(creature_id):
			last_error = "duplicate_creature_id"
			return false
		creature_alive_by_id[creature_id] = bool(creature_data["alive"])
		maximum_creature_id = maxi(maximum_creature_id, creature_id)
	if _variant_int(p_system["next_id"], 0) <= maximum_creature_id:
		last_error = "invalid_next_creature_id"
		return false
	if not _validate_territory(
		p_system["territory"],
		p_world,
		max_population,
		creature_alive_by_id
	):
		return false
	return true

func _validate_life_state(p_creature: Dictionary, p_lineages: Dictionary, p_latest_step: int) -> bool:
	for key: String in [
		"parent_a_id", "parent_b_id", "founder_id", "lineage_id", "branch_id",
		"birth_step", "offspring_count",
	]:
		if not _is_integer(p_creature.get(key)):
			last_error = "invalid_creature_" + key
			return false
	var id: int = int(p_creature["id"])
	# IDs increase monotonically; a parent may already have died and left the array.
	var parent_a: int = int(p_creature["parent_a_id"])
	var parent_b: int = int(p_creature["parent_b_id"])
	if (
		parent_a < -1 or parent_a >= id or parent_b < -1 or parent_b >= id
		or (parent_b >= 0 and (parent_a < 0 or parent_a == parent_b))
		or p_creature["founder_id"] < 0 or p_creature["founder_id"] > id
		or p_creature["birth_step"] < 0 or p_creature["birth_step"] > p_latest_step
		or not p_creature.get("ancestry_incomplete") is bool
		or (p_creature["ancestry_incomplete"] and not p_lineages["ancestry_incomplete"])
	):
		last_error = "invalid_creature_ancestry"
		return false
	for key: String in ["lineage_id", "branch_id"]:
		if p_creature[key] < LineageSystemScript.ROOT or p_creature[key] > p_lineages["branches"].size():
			last_error = "invalid_creature_" + key
			return false
	if not _validate_float_value(p_creature.get("ancestral_distance"), 0.0, 1.0):
		last_error = "invalid_creature_ancestral_distance"
		return false
	for key: String in ["water_obtained", "movement_energy", "distance_travelled", "offspring_count"]:
		if not _validate_float_value(p_creature.get(key), 0.0, 1_000_000_000.0):
			last_error = "invalid_creature_" + key
			return false
	return true

func _validate_sensor_cache(
	p_data: Variant,
	p_world_width: int,
	p_world_height: int
) -> bool:
	if typeof(p_data) != TYPE_DICTIONARY:
		last_error = "invalid_sensor_cache"
		return false
	var data: Dictionary = p_data
	for key: String in [
		"schema",
		"ready",
		"world_width",
		"world_height",
		"refresh_step_count",
		"refresh_calls",
		"unchanged_refreshes",
		"deferred_refreshes",
		"rebuild_count",
		"food_targets",
		"water_targets",
		"shelter_targets",
	]:
		if not data.has(key):
			last_error = "sensor_cache_missing_" + key
			return false
	var schema: int = _variant_int(data.get("schema", -1), -1)
	if (
		not _is_integer(data["schema"])
		or schema < 1
		or schema > 2
		or typeof(data["ready"]) != TYPE_BOOL
	):
		last_error = "invalid_sensor_cache_header"
		return false
	if schema == 2 and not data.has("revision_lag"):
		last_error = "sensor_cache_missing_revision_lag"
		return false
	for key: String in [
		"world_width",
		"world_height",
		"refresh_step_count",
		"refresh_calls",
		"unchanged_refreshes",
		"deferred_refreshes",
		"rebuild_count",
	]:
		if not _is_integer(data[key]) or _variant_int(data[key], -1) < 0:
			last_error = "invalid_sensor_cache_counter"
			return false
	if (
		schema == 2
		and (
			not _is_integer(data["revision_lag"])
			or _variant_int(data["revision_lag"], -1) < 0
		)
	):
		last_error = "invalid_sensor_cache_revision_lag"
		return false

	var bucket_columns: int = maxi(
		ceili(float(maxi(p_world_width, 1)) / 4.0),
		1
	)
	var bucket_rows: int = maxi(
		ceili(float(maxi(p_world_height, 1)) / 4.0),
		1
	)
	var expected_buckets: int = bucket_columns * bucket_rows
	for key: String in ["food_targets", "water_targets", "shelter_targets"]:
		if typeof(data[key]) != TYPE_ARRAY:
			last_error = "invalid_sensor_cache_targets"
			return false
		var targets: Array = data[key]
		if bool(data["ready"]) and targets.size() != expected_buckets:
			last_error = "invalid_sensor_cache_target_count"
			return false
		for raw_target: Variant in targets:
			if typeof(raw_target) != TYPE_ARRAY:
				last_error = "invalid_sensor_cache_target"
				return false
			var target: Array = raw_target
			if target.is_empty():
				continue
			if target.size() != 2:
				last_error = "invalid_sensor_cache_target"
				return false
			var x: float = _variant_float(target[0], -1.0)
			var y: float = _variant_float(target[1], -1.0)
			if (
				x < 0.0
				or y < 0.0
				or x >= float(maxi(p_world_width, 1))
				or y >= float(maxi(p_world_height, 1))
			):
				last_error = "invalid_sensor_cache_target"
				return false
	return true

func _validate_creature(p_creature: Dictionary, p_width: int, p_height: int) -> bool:
	var required: Array[String] = [
		"id", "position", "energy", "thirst", "age", "hunger", "tiredness",
		"mood", "anxiety", "body_temperature", "shelter", "disease_remaining",
		"immunity_remaining", "health", "resting", "navigation_stuck_seconds",
		"navigation_repath_count", "behavior", "memory", "hidden_state", "brain_activity",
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
	if not _validate_float_value(
		p_creature["navigation_stuck_seconds"],
		0.0,
		60.0
	):
		last_error = "invalid_creature_navigation_stuck_time"
		return false
	if (
		not _is_integer(p_creature["navigation_repath_count"])
		or _variant_int(p_creature["navigation_repath_count"], -1) < 0
	):
		last_error = "invalid_creature_navigation_repath_count"
		return false
	if not _validate_memory(p_creature["memory"], p_width, p_height):
		return false
	if not _validate_behavior(
		p_creature["behavior"],
		p_creature["memory"],
		p_width,
		p_height
	):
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

func _validate_memory(
	p_data: Variant,
	p_world_width: int,
	p_world_height: int
) -> bool:
	if typeof(p_data) != TYPE_DICTIONARY:
		last_error = "invalid_creature_memory"
		return false
	var memory: Dictionary = p_data
	for key: String in [
		"schema",
		"version",
		"capacity",
		"simulation_time",
		"next_record_id",
		"records",
	]:
		if not memory.has(key):
			last_error = "memory_missing_" + key
			return false
	if (
		str(memory["schema"]) != MemoryStoreScript.SCHEMA
		or not _is_integer(memory["version"])
		or _variant_int(memory["version"], -1) != MemoryStoreScript.SCHEMA_VERSION
		or not _is_integer(memory["capacity"])
	):
		last_error = "invalid_creature_memory_header"
		return false
	var capacity: int = _variant_int(memory["capacity"], -1)
	if (
		capacity < MemoryStoreScript.MIN_CAPACITY
		or capacity > MemoryStoreScript.HARD_MAX_CAPACITY
		or not _validate_float_value(
			memory["simulation_time"],
			0.0,
			1_000_000_000.0
		)
		or not _is_integer(memory["next_record_id"])
	):
		last_error = "invalid_creature_memory_header"
		return false
	if typeof(memory["records"]) != TYPE_ARRAY:
		last_error = "invalid_creature_memory_records"
		return false
	var records: Array = memory["records"]
	if records.size() > capacity:
		last_error = "invalid_creature_memory_capacity"
		return false

	var occupied_slots: Dictionary = {}
	var record_ids: Dictionary = {}
	var maximum_record_id: int = 0
	var simulation_time: float = float(memory["simulation_time"])
	for raw_record: Variant in records:
		if typeof(raw_record) != TYPE_DICTIONARY:
			last_error = "invalid_creature_memory_record"
			return false
		var record: Dictionary = raw_record
		for key: String in [
			"slot",
			"record_id",
			"kind",
			"position",
			"has_creature_id",
			"creature_id",
			"confidence",
			"strength",
			"usefulness",
			"safety",
			"successes",
			"failures",
			"age",
			"last_updated_time",
		]:
			if not record.has(key):
				last_error = "memory_record_missing_" + key
				return false
		var slot: int = _variant_int(record["slot"], -1)
		var record_id: int = _variant_int(record["record_id"], 0)
		var kind: int = _variant_int(record["kind"], -1)
		if (
			not _is_integer(record["slot"])
			or slot < 0
			or slot >= capacity
			or occupied_slots.has(slot)
			or not _is_integer(record["record_id"])
			or record_id <= 0
			or record_id >= MemoryStoreScript.MAX_RECORD_ID
			or record_ids.has(record_id)
			or not _is_integer(record["kind"])
			or not MemoryTypesScript.is_valid_kind(kind)
		):
			last_error = "invalid_creature_memory_record_id"
			return false
		occupied_slots[slot] = true
		record_ids[record_id] = true
		maximum_record_id = maxi(maximum_record_id, record_id)

		if (
			typeof(record["position"]) != TYPE_ARRAY
			or record["position"].size() != 2
		):
			last_error = "invalid_creature_memory_position"
			return false
		var memory_x: float = _variant_float(
			record["position"][0],
			-INF
		)
		var memory_y: float = _variant_float(
			record["position"][1],
			-INF
		)
		if (
			memory_x < 0.0
			or memory_y < 0.0
			or memory_x >= float(p_world_width)
			or memory_y >= float(p_world_height)
		):
			last_error = "invalid_creature_memory_position"
			return false
		if (
			typeof(record["has_creature_id"]) != TYPE_BOOL
			or not _is_integer(record["creature_id"])
		):
			last_error = "invalid_creature_memory_owner"
			return false
		var has_creature_id: bool = bool(record["has_creature_id"])
		var creature_id: int = _variant_int(record["creature_id"], -1)
		if (
			(has_creature_id and creature_id < 0)
			or (not has_creature_id and creature_id != 0)
		):
			last_error = "invalid_creature_memory_owner"
			return false
		for key: String in [
			"confidence",
			"strength",
			"usefulness",
			"safety",
		]:
			if not _validate_float_value(record[key], 0.0, 1.0):
				last_error = "invalid_creature_memory_score"
				return false
		if (
			not _is_integer(record["successes"])
			or not _is_integer(record["failures"])
			or _variant_int(record["successes"], -1) < 0
			or _variant_int(record["failures"], -1) < 0
			or _variant_int(record["successes"], -1)
			> MemoryRecordScript.MAX_OUTCOME_COUNT
			or _variant_int(record["failures"], -1)
			> MemoryRecordScript.MAX_OUTCOME_COUNT
			or not _validate_float_value(
				record["age"],
				0.0,
				1_000_000_000.0
			)
			or not _validate_float_value(
				record["last_updated_time"],
				0.0,
				simulation_time
			)
		):
			last_error = "invalid_creature_memory_history"
			return false
		if float(record["confidence"]) < MemoryStoreScript.MIN_RETAINED_CONFIDENCE:
			last_error = "invalid_creature_memory_confidence"
			return false

	if (
		_variant_int(memory["next_record_id"], 0) <= maximum_record_id
		or _variant_int(memory["next_record_id"], 0) > MemoryStoreScript.MAX_RECORD_ID
	):
		last_error = "invalid_creature_memory_next_id"
		return false
	var restored: MemoryStoreScript = MemoryStoreScript.from_dictionary(memory)
	if restored == null:
		last_error = "invalid_creature_memory_contract"
		return false
	return true

func _memory_target_is_valid(
	p_memory: Variant,
	p_record_id: int,
	p_goal_id: int,
	p_position: Vector2
) -> bool:
	if typeof(p_memory) != TYPE_DICTIONARY:
		return false
	var expected_kind: int = -1
	match p_goal_id:
		BehaviorTypesScript.GoalId.SEEK_FOOD:
			expected_kind = MemoryTypesScript.MemoryKind.FOOD
		BehaviorTypesScript.GoalId.SEEK_WATER:
			expected_kind = MemoryTypesScript.MemoryKind.WATER
		BehaviorTypesScript.GoalId.SEEK_SHELTER, \
		BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE:
			expected_kind = MemoryTypesScript.MemoryKind.SHELTER
		BehaviorTypesScript.GoalId.SEEK_MATE, \
		BehaviorTypesScript.GoalId.REPRODUCE:
			expected_kind = MemoryTypesScript.MemoryKind.MATE
	if expected_kind < 0:
		return false

	var records: Array = (p_memory as Dictionary).get("records", [])
	for raw_record: Variant in records:
		if typeof(raw_record) != TYPE_DICTIONARY:
			continue
		var record: Dictionary = raw_record
		if _variant_int(record.get("record_id", 0), 0) != p_record_id:
			continue
		var raw_position: Variant = record.get("position", null)
		if (
			typeof(raw_position) != TYPE_ARRAY
			or raw_position.size() != 2
			or _variant_int(record.get("kind", -1), -1) != expected_kind
		):
			return false
		var memory_position := Vector2(
			_variant_float(raw_position[0], INF),
			_variant_float(raw_position[1], INF)
		)
		return (
			is_finite(memory_position.x)
			and is_finite(memory_position.y)
			and memory_position.distance_squared_to(p_position)
				<= 0.05 * 0.05
		)
	return false

func _validate_territory(
	p_data: Variant,
	p_world: Dictionary,
	p_max_population: int,
	p_creature_alive_by_id: Dictionary
) -> bool:
	if typeof(p_data) != TYPE_DICTIONARY:
		last_error = "invalid_territory_state"
		return false
	var territory_data: Dictionary = p_data
	for key: String in [
		"schema",
		"world_rect",
		"bucket_size",
		"max_owners",
		"update_interval",
		"max_updates_per_batch",
		"max_familiarity_records",
		"familiarity_cell_size",
		"max_claim_radius",
		"simulation_time",
		"batch_cursor",
		"owners",
		"pending",
		"instrumentation",
	]:
		if not territory_data.has(key):
			last_error = "territory_missing_" + key
			return false
	var restored: TerritorySystemScript = TerritorySystemScript.new()
	if not restored.restore_state(territory_data):
		last_error = "invalid_territory_contract"
		return false

	var width: float = float(p_world["width"])
	var height: float = float(p_world["height"])
	var raw_rect: Variant = territory_data["world_rect"]
	if (
		typeof(raw_rect) != TYPE_ARRAY
		or raw_rect.size() != 4
		or _variant_float(raw_rect[0], INF) != 0.0
		or _variant_float(raw_rect[1], INF) != 0.0
		or _variant_float(raw_rect[2], INF) != width
		or _variant_float(raw_rect[3], INF) != height
	):
		last_error = "invalid_territory_world_rect"
		return false
	var expected_max_owners: int = mini(
		p_max_population,
		TerritorySystemScript.HARD_MAX_OWNERS
	)
	if (
		not _is_integer(territory_data["max_owners"])
		or _variant_int(territory_data["max_owners"], -1)
		!= expected_max_owners
	):
		last_error = "invalid_territory_owner_limit"
		return false

	var owners: Array = territory_data["owners"]
	var owner_ids: Dictionary = {}
	for raw_owner: Variant in owners:
		var owner: Dictionary = raw_owner as Dictionary
		if not _is_integer(owner.get("owner_id", null)):
			last_error = "invalid_territory_owner"
			return false
		var owner_id: int = _variant_int(owner["owner_id"], -1)
		if (
			owner_ids.has(owner_id)
			or not p_creature_alive_by_id.has(owner_id)
			or not bool(p_creature_alive_by_id[owner_id])
		):
			last_error = "invalid_territory_owner"
			return false
		owner_ids[owner_id] = true
		if bool(owner.get("has_claim", false)):
			var raw_anchor: Variant = owner.get("anchor", null)
			if (
				typeof(raw_anchor) != TYPE_ARRAY
				or raw_anchor.size() != 2
				or _variant_float(raw_anchor[0], INF) < 0.0
				or _variant_float(raw_anchor[0], INF) >= width
				or _variant_float(raw_anchor[1], INF) < 0.0
				or _variant_float(raw_anchor[1], INF) >= height
			):
				last_error = "invalid_territory_anchor"
				return false
		var raw_place: Variant = owner.get("place_familiarity", null)
		if typeof(raw_place) != TYPE_DICTIONARY:
			last_error = "invalid_territory_familiarity"
			return false
		var place_state: Dictionary = raw_place
		var familiarity_records: Array = place_state.get("records", [])
		var familiarity_cell_size: float = _variant_float(
			place_state.get("cell_size", 0.0),
			0.0
		)
		for raw_familiarity: Variant in familiarity_records:
			var familiarity: Dictionary = raw_familiarity as Dictionary
			var raw_cell: Variant = familiarity.get("cell", null)
			if (
				typeof(raw_cell) != TYPE_ARRAY
				or raw_cell.size() != 2
				or not _is_integer(raw_cell[0])
				or not _is_integer(raw_cell[1])
				or _variant_int(raw_cell[0], -1) < 0
				or _variant_int(raw_cell[1], -1) < 0
				or float(_variant_int(raw_cell[0], -1))
				* familiarity_cell_size >= width
				or float(_variant_int(raw_cell[1], -1))
				* familiarity_cell_size >= height
			):
				last_error = "invalid_territory_familiarity_cell"
				return false
	if owners.size() > expected_max_owners:
		last_error = "invalid_territory_owner_limit"
		return false

	var pending: Array = territory_data["pending"]
	for raw_pending: Variant in pending:
		var entry: Dictionary = raw_pending as Dictionary
		var owner_id: int = _variant_int(entry.get("owner_id", -1), -1)
		if not owner_ids.has(owner_id):
			last_error = "invalid_territory_pending_owner"
			return false
		var success: float = _variant_float(entry.get("success", NAN), NAN)
		var weighted_x: float = _variant_float(
			entry.get("weighted_x", NAN),
			NAN
		)
		var weighted_y: float = _variant_float(
			entry.get("weighted_y", NAN),
			NAN
		)
		if (
			success <= 0.0
			or weighted_x / success < 0.0
			or weighted_x / success >= width
			or weighted_y / success < 0.0
			or weighted_y / success >= height
		):
			last_error = "invalid_territory_pending_position"
			return false
		var places: Array = entry.get("places", [])
		for raw_place: Variant in places:
			var place: Dictionary = raw_place as Dictionary
			var place_success: float = _variant_float(
				place.get("success", NAN),
				NAN
			)
			var place_x: float = _variant_float(
				place.get("weighted_x", NAN),
				NAN
			)
			var place_y: float = _variant_float(
				place.get("weighted_y", NAN),
				NAN
			)
			if (
				place_success <= 0.0
				or place_x / place_success < 0.0
				or place_x / place_success >= width
				or place_y / place_success < 0.0
				or place_y / place_success >= height
			):
				last_error = "invalid_territory_pending_position"
				return false
	return true

func _validate_behavior(
	p_data: Variant,
	p_memory: Variant,
	p_world_width: int,
	p_world_height: int
) -> bool:
	if typeof(p_data) != TYPE_DICTIONARY:
		last_error = "invalid_creature_behavior"
		return false
	var behavior: Dictionary = p_data
	var required: Array[String] = [
		"goal_id", "action_id", "goal_score", "goal_elapsed", "action_elapsed",
		"goal_commit_remaining", "action_commit_remaining", "transition_count",
		"last_selection_reason_id", "last_transition_reason_id", "last_event_id",
		"reevaluation_remaining", "reevaluation_count", "target_available",
		"target_goal_id", "target_position", "target_creature_id",
		"target_is_memory", "target_memory_id", "target_source",
	]
	for key: String in required:
		if not behavior.has(key):
			last_error = "behavior_missing_" + key
			return false
	if (
		not _is_integer(behavior["goal_id"])
		or not BehaviorTypesScript.is_goal_id(_variant_int(behavior["goal_id"], -1))
		or not _is_integer(behavior["target_goal_id"])
		or not BehaviorTypesScript.is_goal_id(_variant_int(behavior["target_goal_id"], -1))
	):
		last_error = "invalid_behavior_goal"
		return false
	if (
		not _is_integer(behavior["action_id"])
		or not BehaviorTypesScript.is_action_id(_variant_int(behavior["action_id"], -1))
		or not _is_integer(behavior["last_selection_reason_id"])
		or not BehaviorTypesScript.is_selection_reason_id(
			_variant_int(behavior["last_selection_reason_id"], -1)
		)
		or not _is_integer(behavior["last_transition_reason_id"])
		or not BehaviorTypesScript.is_transition_reason_id(
			_variant_int(behavior["last_transition_reason_id"], -1)
		)
		or not _is_integer(behavior["last_event_id"])
		or not BehaviorTypesScript.is_action_event_id(
			_variant_int(behavior["last_event_id"], -1)
		)
	):
		last_error = "invalid_behavior_action"
		return false
	for key: String in [
		"goal_elapsed",
		"action_elapsed",
		"goal_commit_remaining",
		"action_commit_remaining",
		"reevaluation_remaining",
	]:
		if not _validate_float_value(behavior[key], 0.0, 1_000_000.0):
			last_error = "invalid_behavior_timer"
			return false
	if not _validate_float_value(behavior["goal_score"], 0.0, 1.0):
		last_error = "invalid_behavior_score"
		return false
	if (
		not _is_integer(behavior["transition_count"])
		or _variant_int(behavior["transition_count"], -1) < 0
		or not _is_integer(behavior["reevaluation_count"])
		or _variant_int(behavior["reevaluation_count"], -1) < 0
		or typeof(behavior["target_available"]) != TYPE_BOOL
		or not _is_integer(behavior["target_creature_id"])
		or typeof(behavior["target_is_memory"]) != TYPE_BOOL
		or not _is_integer(behavior["target_memory_id"])
		or _variant_int(behavior["target_memory_id"], -1) < 0
		or typeof(behavior["target_source"]) != TYPE_STRING
	):
		last_error = "invalid_behavior_counter"
		return false
	if typeof(behavior["target_position"]) != TYPE_ARRAY or behavior["target_position"].size() != 2:
		last_error = "invalid_behavior_target_position"
		return false
	var target_x: float = _variant_float(behavior["target_position"][0], -1.0)
	var target_y: float = _variant_float(behavior["target_position"][1], -1.0)
	if (
		target_x < 0.0
		or target_y < 0.0
		or target_x >= float(p_world_width)
		or target_y >= float(p_world_height)
	):
		last_error = "invalid_behavior_target_position"
		return false

	var target_available: bool = bool(behavior["target_available"])
	var target_is_memory: bool = bool(behavior["target_is_memory"])
	var target_memory_id: int = _variant_int(
		behavior["target_memory_id"],
		-1
	)
	var target_source: String = str(behavior["target_source"])
	var target_goal_id: int = _variant_int(behavior["target_goal_id"], -1)
	if target_source not in ["none", "direct", "memory"]:
		last_error = "invalid_behavior_target_source"
		return false
	if not target_available:
		if (
			target_is_memory
			or target_memory_id != 0
			or target_source != "none"
			or target_goal_id != BehaviorTypesScript.GoalId.NONE
		):
			last_error = "stale_behavior_target"
			return false
		return true
	if (
		target_source == "none"
		or target_goal_id == BehaviorTypesScript.GoalId.NONE
		or target_goal_id != _variant_int(behavior["goal_id"], -1)
		or target_is_memory != (target_source == "memory")
	):
		last_error = "invalid_behavior_target_source"
		return false
	if target_source == "memory" and target_memory_id <= 0:
		last_error = "missing_memory_target_id"
		return false
	if target_memory_id > 0 and not _memory_target_is_valid(
		p_memory,
		target_memory_id,
		target_goal_id,
		Vector2(target_x, target_y)
	):
		last_error = "stale_behavior_memory_target"
		return false
	return true

func _validate_genome(p_genome: Dictionary) -> bool:
	var required: Array[String] = [
		"input_weights", "input_biases", "output_weights", "output_biases",
		"speed", "metabolism", "perception", "sex", "lifespan",
		"disease_resistance", "rest_efficiency", "swimming_capacity", "phenotype",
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
	if not _validate_float_value(p_genome["swimming_capacity"], 0.0, 1.0):
		last_error = "invalid_genome_swimming_capacity"
		return false
	if not _validate_phenotype(p_genome["phenotype"]):
		return false
	return true

func _validate_phenotype(p_data: Variant) -> bool:
	if typeof(p_data) != TYPE_DICTIONARY:
		last_error = "invalid_genome_phenotype"
		return false
	var phenotype: Dictionary = p_data
	for trait_name: String in PhenotypeScript.TRAIT_NAMES:
		if not phenotype.has(trait_name):
			last_error = "phenotype_missing_" + trait_name
			return false
		var bounds: Vector2 = PhenotypeScript.trait_bounds(trait_name)
		if not _validate_float_value(phenotype[trait_name], bounds.x, bounds.y):
			last_error = "invalid_phenotype_" + trait_name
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
