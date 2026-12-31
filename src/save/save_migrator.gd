class_name SaveMigrator
extends RefCounted

const SaveConfigScript = preload("res://src/config/save_config.gd")
const CreatureSaveStateScript = preload("res://src/save/creature_save_state.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const LineageSystemScript = preload("res://src/evolution/lineage/lineage_system.gd")
const PhenotypeScript = preload("res://src/evolution/phenotype/phenotype.gd")
const MemoryStoreScript = preload("res://src/creatures/memory/memory_store.gd")
const TerritorySystemScript = preload("res://src/ecology/territory/territory_system.gd")

var last_error: String = ""

func migrate(p_data: Dictionary, p_target_version: int = SaveConfigScript.CURRENT_VERSION) -> Dictionary:
	last_error = ""
	if p_data.is_empty():
		last_error = "save_data_is_empty"
		return {}

	var result: Dictionary = p_data.duplicate(true)
	var version: int = SaveConfigScript.detected_version(result)
	var target: int = maxi(p_target_version, 0)
	if version < 0:
		last_error = "invalid_save_version"
		return {}
	if version > target:
		last_error = "save_from_newer_version"
		return {}

	while version < target:
		match version:
			0:
				result = _migration_0_to_1(result)
			1:
				result = _migration_1_to_2(result)
			2:
				result = _migration_2_to_3(result)
			3:
				result = _migration_3_to_4(result)
			4:
				result = _migration_4_to_5(result)
			5:
				result = _migration_5_to_6(result)
				if result.is_empty():
					return {}
			6:
				result = _migration_6_to_7(result)
			_:
				last_error = "unsupported_save_migration"
				return {}
		version += 1
		result["version"] = version

	result["version"] = int(target)
	return result

func migrate_to_current(p_data: Dictionary) -> Dictionary:
	return migrate(p_data, SaveConfigScript.CURRENT_VERSION)

func get_last_error() -> String:
	return last_error

func _migration_0_to_1(p_data: Dictionary) -> Dictionary:
	if not p_data.has("format"):
		p_data["format"] = SaveConfigScript.SAVE_FORMAT

	var seed_text: String = _seed_text(p_data.get("seed", p_data.get("rng_seed", "0")))
	p_data["seed"] = seed_text
	p_data["step_count"] = maxi(_variant_int(p_data.get("step_count", 0), 0), 0)

	if not p_data.has("world"):
		if p_data.has("world_state"):
			p_data["world"] = p_data["world_state"].duplicate(true) if typeof(p_data["world_state"]) == TYPE_DICTIONARY else {}
		else:
			p_data["world"] = {}
	_ensure_world(p_data["world"], seed_text)

	if not p_data.has("creatures"):
		if p_data.has("creature_state"):
			p_data["creatures"] = p_data["creature_state"].duplicate(true) if typeof(p_data["creature_state"]) == TYPE_DICTIONARY else {}
		elif p_data.has("population"):
			p_data["creatures"] = {"creatures": p_data["population"].duplicate(true) if typeof(p_data["population"]) == TYPE_ARRAY else []}
		else:
			p_data["creatures"] = {}
	_ensure_creature_system(p_data["creatures"], seed_text)

	if not p_data.has("clock"):
		p_data["clock"] = {}
	_ensure_clock(p_data["clock"])

	if not p_data.has("day_cycle"):
		p_data["day_cycle"] = {}
	_ensure_day_cycle(p_data["day_cycle"], seed_text)

	if not p_data.has("metrics"):
		p_data["metrics"] = {"history": []}
	elif typeof(p_data["metrics"]) != TYPE_DICTIONARY:
		p_data["metrics"] = {"history": []}
	elif not p_data["metrics"].has("history"):
		p_data["metrics"]["history"] = []

	p_data["rng_state"] = _ensure_top_rng_state(p_data, seed_text)
	return p_data

func _migration_1_to_2(p_data: Dictionary) -> Dictionary:
	p_data["format"] = SaveConfigScript.SAVE_FORMAT

	var seed_text: String = _seed_text(p_data.get("seed", "0"))
	p_data["seed"] = seed_text
	p_data["step_count"] = maxi(_variant_int(p_data.get("step_count", 0), 0), 0)

	if typeof(p_data.get("world", null)) != TYPE_DICTIONARY:
		p_data["world"] = {}
	_ensure_world(p_data["world"], seed_text)

	if typeof(p_data.get("creatures", null)) != TYPE_DICTIONARY:
		p_data["creatures"] = {}
	_ensure_creature_system(p_data["creatures"], seed_text)

	if typeof(p_data.get("clock", null)) != TYPE_DICTIONARY:
		p_data["clock"] = {}
	_ensure_clock(p_data["clock"])

	if typeof(p_data.get("day_cycle", null)) != TYPE_DICTIONARY:
		p_data["day_cycle"] = {}
	_ensure_day_cycle(p_data["day_cycle"], seed_text)

	if typeof(p_data.get("metrics", null)) != TYPE_DICTIONARY:
		p_data["metrics"] = {"history": []}
	elif typeof(p_data["metrics"].get("history", null)) != TYPE_ARRAY:
		p_data["metrics"]["history"] = []

	p_data["rng_state"] = _ensure_top_rng_state(p_data, seed_text)
	return p_data

func _migration_2_to_3(p_data: Dictionary) -> Dictionary:
	p_data["format"] = SaveConfigScript.SAVE_FORMAT
	var seed_text: String = _seed_text(p_data.get("seed", "0"))
	p_data["seed"] = seed_text

	if typeof(p_data.get("world", null)) != TYPE_DICTIONARY:
		p_data["world"] = {}
	_ensure_world(p_data["world"], seed_text)

	if typeof(p_data.get("creatures", null)) != TYPE_DICTIONARY:
		p_data["creatures"] = {}
	_ensure_creature_system(p_data["creatures"], seed_text)
	return p_data

func _migration_3_to_4(p_data: Dictionary) -> Dictionary:
	p_data["format"] = SaveConfigScript.SAVE_FORMAT
	p_data["creature_batch_index"] = clampi(
		_variant_int(p_data.get("creature_batch_index", 0), 0),
		0,
		5
	)
	var seed_text: String = _seed_text(p_data.get("seed", "0"))
	p_data["seed"] = seed_text
	if typeof(p_data.get("world", null)) != TYPE_DICTIONARY:
		p_data["world"] = {}
	_ensure_world(p_data["world"], seed_text)
	if typeof(p_data.get("creatures", null)) != TYPE_DICTIONARY:
		p_data["creatures"] = {}
	_ensure_creature_system(p_data["creatures"], seed_text)
	_ensure_memory_and_territory(p_data, seed_text)
	return p_data

func _migration_4_to_5(p_data: Dictionary) -> Dictionary:
	p_data["format"] = SaveConfigScript.SAVE_FORMAT
	var seed_text: String = _seed_text(p_data.get("seed", "0"))
	p_data["seed"] = seed_text
	if typeof(p_data.get("world", null)) != TYPE_DICTIONARY:
		p_data["world"] = {}
	_ensure_world(p_data["world"], seed_text)
	if typeof(p_data.get("creatures", null)) != TYPE_DICTIONARY:
		p_data["creatures"] = {}
	_ensure_creature_system(p_data["creatures"], seed_text)
	_invalidate_shore_sensor_cache(p_data["creatures"])
	p_data["rng_state"] = _ensure_top_rng_state(p_data, seed_text)
	return p_data

func _migration_5_to_6(p_data: Dictionary) -> Dictionary:
	if not p_data.get("creatures") is Dictionary:
		last_error = "missing_creature_state"
		return {}
	var system: Dictionary = p_data["creatures"]
	if not system.get("creatures") is Array:
		last_error = "invalid_creature_array"
		return {}
	var records: Array = system["creatures"]
	if records.size() > TerritorySystemScript.HARD_MAX_OWNERS:
		last_error = "creature_population_exceeds_limit"
		return {}

	# Only the migrator can request a provisional root. Keep the original v5
	# fields untouched for validation, including any malformed values.
	var members: Array[CreatureStateScript] = []
	for record: Variant in records:
		if not record is Dictionary or not record.get("genome") is Dictionary:
			last_error = "invalid_creature_entry"
			return {}
		var genome: Dictionary = record["genome"].duplicate(true)
		_ensure_genome(genome)
		var position: Array = _ensure_float_array(record.get("position"), 2, 0.0)
		var member := CreatureStateScript.new(
			_variant_int(record.get("id"), 0),
			Vector2(position[0], position[1]),
			CreatureSaveStateScript.restore_genome(genome),
			_variant_int(record.get("generation"), 0)
		)
		member.alive = _ensure_bool(record.get("alive"), true)
		members.append(member)

	var lineages := LineageSystemScript.new()
	if not lineages.restore_state({"ancestry_incomplete": true}, members):
		last_error = "failed_to_migrate_lineages"
		return {}
	for index in range(members.size()):
		records[index].merge(CreatureSaveStateScript.capture_life_state(members[index]), true)
	system["lineages"] = lineages.capture_state()
	return p_data

func _migration_6_to_7(p_data: Dictionary) -> Dictionary:
	p_data["life_form"] = "mammal"
	return p_data

func _invalidate_shore_sensor_cache(p_system: Dictionary) -> void:
	_ensure_sensor_cache(p_system)
	var cache: Dictionary = p_system["sensor_cache"]
	cache["ready"] = false
	cache["revision_lag"] = 0
	for key: String in ["food_targets", "water_targets", "shelter_targets"]:
		cache[key] = []

func _ensure_memory_and_territory(
	p_data: Dictionary,
	p_seed: String
) -> void:
	var world: Dictionary = p_data["world"]
	var system: Dictionary = p_data["creatures"]
	var creatures: Array = system["creatures"]
	for raw_creature: Variant in creatures:
		var creature: Dictionary = raw_creature
		creature["memory"] = MemoryStoreScript.new().to_json_safe_data()
		_ensure_behavior(creature)
		var behavior: Dictionary = creature["behavior"]
		behavior["target_is_memory"] = false
		behavior["target_memory_id"] = 0
		behavior["target_source"] = (
			"direct"
			if bool(behavior.get("target_available", false))
			else "none"
		)

	var width: int = maxi(_variant_int(world.get("width", 48), 48), 1)
	var height: int = maxi(_variant_int(world.get("height", 48), 48), 1)
	var max_population: int = clampi(
		_variant_int(system.get("max_population", 180), 180),
		1,
		TerritorySystemScript.HARD_MAX_OWNERS
	)
	var territory: TerritorySystemScript = TerritorySystemScript.new(
		Rect2(0.0, 0.0, float(width), float(height)),
		TerritorySystemScript.DEFAULT_BUCKET_SIZE,
		max_population,
		0.1,
		64,
		TerritorySystemScript.DEFAULT_MAX_FAMILIARITY_RECORDS,
		TerritorySystemScript.DEFAULT_FAMILIARITY_CELL_SIZE,
		TerritorySystemScript.DEFAULT_MAX_CLAIM_RADIUS
	)
	system["territory"] = territory.capture_state()
	p_data["rng_state"] = _ensure_top_rng_state(p_data, p_seed)

func _ensure_world(p_world: Dictionary, p_seed: String) -> void:
	p_world["width"] = maxi(_variant_int(p_world.get("width", 48), 48), 1)
	p_world["height"] = maxi(_variant_int(p_world.get("height", 48), 48), 1)
	p_world["seed"] = _seed_text(p_world.get("seed", p_seed))
	p_world["preset"] = str(p_world.get("preset", "temperate"))
	p_world["rainfall"] = _variant_float(p_world.get("rainfall", 1.0), 1.0)
	p_world["ambient_temperature"] = _variant_float(p_world.get("ambient_temperature", 22.0), 22.0)
	p_world["ocean_margin"] = clampi(_variant_int(p_world.get("ocean_margin", 3), 3), 0, 32)
	p_world["bloom_timer"] = maxf(_variant_float(p_world.get("bloom_timer", 12.0), 12.0), 0.0)

	var size: int = p_world["width"] * p_world["height"]
	p_world["terrain"] = _ensure_int_array(p_world.get("terrain", []), size, 0)
	var previous_land_terrain: Array = _ensure_int_array(
		p_world.get("previous_land_terrain", []),
		size,
		-1
	)
	for i in range(size):
		var terrain_type: int = int(p_world["terrain"][i])
		if terrain_type == 5:
			if not int(previous_land_terrain[i]) in [1, 2, 3, 4]:
				previous_land_terrain[i] = 2
		else:
			previous_land_terrain[i] = -1
	p_world["previous_land_terrain"] = previous_land_terrain
	p_world["water"] = _ensure_float_array(p_world.get("water", []), size, 0.0)
	p_world["food"] = _ensure_float_array(p_world.get("food", []), size, 0.0)
	p_world["capacity"] = _ensure_float_array(p_world.get("capacity", []), size, 0.0)
	p_world["base_capacity"] = _ensure_float_array(
		p_world.get("base_capacity", p_world["capacity"]),
		size,
		0.0
	)
	p_world["height_field"] = _ensure_float_array(p_world.get("height_field", []), size, -0.5)
	p_world["moisture"] = _ensure_float_array(p_world.get("moisture", []), size, 0.5)
	p_world["temperature"] = _ensure_float_array(p_world.get("temperature", []), size, 22.0)
	p_world["resource_revision"] = maxi(
		_variant_int(p_world.get("resource_revision", 1), 1),
		1
	)
	p_world["rng"] = _ensure_rng(p_world.get("rng", {}), p_seed)

func _ensure_creature_system(p_system: Dictionary, p_seed: String) -> void:
	p_system["next_id"] = maxi(_variant_int(p_system.get("next_id", 1), 1), 1)
	p_system["max_population"] = clampi(
		_variant_int(p_system.get("max_population", 180), 180),
		1,
		TerritorySystemScript.HARD_MAX_OWNERS
	)
	p_system["mutation_enabled"] = _ensure_bool(p_system.get("mutation_enabled", true), true)
	p_system["birth_count"] = maxi(_variant_int(p_system.get("birth_count", 0), 0), 0)
	p_system["death_count"] = maxi(_variant_int(p_system.get("death_count", 0), 0), 0)
	p_system["food_obtained_total"] = maxf(_variant_float(p_system.get("food_obtained_total", 0.0), 0.0), 0.0)
	p_system["rng"] = _ensure_rng(p_system.get("rng", {}), p_seed)

	if typeof(p_system.get("genetics", null)) != TYPE_DICTIONARY:
		p_system["genetics"] = {}
	p_system["genetics"]["mutation_rate"] = clampf(
		_variant_float(p_system["genetics"].get("mutation_rate", 0.10), 0.10),
		0.0,
		1.0
	)
	p_system["genetics"]["mutation_strength"] = maxf(
		_variant_float(p_system["genetics"].get("mutation_strength", 0.20), 0.20),
		0.0
	)
	p_system["genetics"]["rng"] = _ensure_rng(p_system["genetics"].get("rng", {}), p_seed)
	_ensure_sensor_cache(p_system)

	if typeof(p_system.get("creatures", null)) != TYPE_ARRAY:
		p_system["creatures"] = []
	var creatures: Array = p_system["creatures"]
	for i in range(creatures.size()):
		if typeof(creatures[i]) != TYPE_DICTIONARY:
			creatures[i] = {}
		_ensure_creature(creatures[i], i + 1)

func _ensure_sensor_cache(p_system: Dictionary) -> void:
	if typeof(p_system.get("sensor_cache", null)) != TYPE_DICTIONARY:
		p_system["sensor_cache"] = {}
	var cache: Dictionary = p_system["sensor_cache"]
	cache["schema"] = 2
	cache["ready"] = _ensure_bool(cache.get("ready", false), false)
	cache["revision_lag"] = maxi(
		_variant_int(cache.get("revision_lag", 0), 0),
		0
	)
	cache["world_width"] = maxi(_variant_int(cache.get("world_width", 0), 0), 0)
	cache["world_height"] = maxi(_variant_int(cache.get("world_height", 0), 0), 0)
	cache["refresh_step_count"] = maxi(
		_variant_int(cache.get("refresh_step_count", 0), 0),
		0
	)
	cache["refresh_calls"] = maxi(
		_variant_int(cache.get("refresh_calls", 0), 0),
		0
	)
	cache["unchanged_refreshes"] = maxi(
		_variant_int(cache.get("unchanged_refreshes", 0), 0),
		0
	)
	cache["deferred_refreshes"] = maxi(
		_variant_int(cache.get("deferred_refreshes", 0), 0),
		0
	)
	cache["rebuild_count"] = maxi(
		_variant_int(cache.get("rebuild_count", 0), 0),
		0
	)
	for key: String in ["food_targets", "water_targets", "shelter_targets"]:
		if typeof(cache.get(key, null)) != TYPE_ARRAY:
			cache[key] = []

func _ensure_creature(p_creature: Dictionary, p_default_id: int) -> void:
	p_creature["id"] = maxi(_variant_int(p_creature.get("id", p_default_id), p_default_id), 0)
	p_creature["position"] = _ensure_float_array(p_creature.get("position", [0.5, 0.5]), 2, 0.0)
	p_creature["energy"] = clampf(_variant_float(p_creature.get("energy", 100.0), 100.0), 0.0, 100.0)
	p_creature["thirst"] = clampf(_variant_float(p_creature.get("thirst", 0.0), 0.0), 0.0, 100.0)
	p_creature["age"] = maxf(_variant_float(p_creature.get("age", 0.0), 0.0), 0.0)
	p_creature["hunger"] = clampf(_variant_float(p_creature.get("hunger", 0.0), 0.0), 0.0, 100.0)
	p_creature["tiredness"] = clampf(_variant_float(p_creature.get("tiredness", 0.0), 0.0), 0.0, 100.0)
	p_creature["mood"] = clampf(_variant_float(p_creature.get("mood", 0.75), 0.75), 0.0, 1.0)
	p_creature["anxiety"] = clampf(_variant_float(p_creature.get("anxiety", 0.10), 0.10), 0.0, 1.0)
	p_creature["body_temperature"] = _variant_float(p_creature.get("body_temperature", 22.0), 22.0)
	p_creature["shelter"] = clampf(_variant_float(p_creature.get("shelter", 0.0), 0.0), 0.0, 1.0)
	p_creature["disease_remaining"] = maxf(_variant_float(p_creature.get("disease_remaining", 0.0), 0.0), 0.0)
	p_creature["immunity_remaining"] = maxf(_variant_float(p_creature.get("immunity_remaining", 0.0), 0.0), 0.0)
	p_creature["health"] = clampf(_variant_float(p_creature.get("health", 1.0), 1.0), 0.0, 1.0)
	p_creature["resting"] = _ensure_bool(p_creature.get("resting", false), false)
	p_creature["navigation_stuck_seconds"] = clampf(
		_variant_float(p_creature.get("navigation_stuck_seconds", 0.0), 0.0),
		0.0,
		60.0
	)
	p_creature["navigation_repath_count"] = maxi(
		_variant_int(p_creature.get("navigation_repath_count", 0), 0),
		0
	)
	_ensure_behavior(p_creature)
	p_creature["hidden_state"] = _ensure_float_array(p_creature.get("hidden_state", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]), 6, 0.0)
	p_creature["brain_activity"] = clampf(_variant_float(p_creature.get("brain_activity", 0.0), 0.0), 0.0, 1.0)
	p_creature["pregnant"] = _ensure_bool(p_creature.get("pregnant", false), false)
	p_creature["gestation_remaining"] = maxf(_variant_float(p_creature.get("gestation_remaining", 0.0), 0.0), 0.0)
	p_creature["partner_id"] = _variant_int(p_creature.get("partner_id", -1), -1)
	p_creature["generation"] = maxi(_variant_int(p_creature.get("generation", 0), 0), 0)
	p_creature["reproduction_cooldown"] = maxf(_variant_float(p_creature.get("reproduction_cooldown", 0.0), 0.0), 0.0)
	p_creature["wander_angle"] = _variant_float(p_creature.get("wander_angle", 0.0), 0.0)
	p_creature["last_movement"] = _ensure_float_array(p_creature.get("last_movement", [0.0, 0.0]), 2, 0.0)
	p_creature["food_obtained"] = maxf(_variant_float(p_creature.get("food_obtained", 0.0), 0.0), 0.0)
	p_creature["alive"] = _ensure_bool(p_creature.get("alive", true), true)

	if typeof(p_creature.get("genome", null)) != TYPE_DICTIONARY:
		p_creature["genome"] = {}
	_ensure_genome(p_creature["genome"])

func _ensure_behavior(p_creature: Dictionary) -> void:
	if typeof(p_creature.get("behavior", null)) != TYPE_DICTIONARY:
		p_creature["behavior"] = {}
	var behavior: Dictionary = p_creature["behavior"]
	behavior["goal_id"] = clampi(_variant_int(behavior.get("goal_id", 0), 0), 0, 10)
	behavior["action_id"] = clampi(_variant_int(behavior.get("action_id", 0), 0), 0, 12)
	behavior["goal_score"] = clampf(
		_variant_float(behavior.get("goal_score", 0.0), 0.0),
		0.0,
		1.0
	)
	behavior["goal_elapsed"] = maxf(
		_variant_float(behavior.get("goal_elapsed", 0.0), 0.0),
		0.0
	)
	behavior["action_elapsed"] = maxf(
		_variant_float(behavior.get("action_elapsed", 0.0), 0.0),
		0.0
	)
	behavior["goal_commit_remaining"] = maxf(
		_variant_float(behavior.get("goal_commit_remaining", 0.0), 0.0),
		0.0
	)
	behavior["action_commit_remaining"] = maxf(
		_variant_float(behavior.get("action_commit_remaining", 0.0), 0.0),
		0.0
	)
	behavior["transition_count"] = maxi(
		_variant_int(behavior.get("transition_count", 0), 0),
		0
	)
	behavior["last_selection_reason_id"] = clampi(
		_variant_int(behavior.get("last_selection_reason_id", 0), 0),
		0,
		6
	)
	behavior["last_transition_reason_id"] = clampi(
		_variant_int(behavior.get("last_transition_reason_id", 0), 0),
		0,
		12
	)
	behavior["last_event_id"] = clampi(
		_variant_int(behavior.get("last_event_id", 0), 0),
		0,
		7
	)
	behavior["reevaluation_remaining"] = clampf(
		_variant_float(behavior.get("reevaluation_remaining", 0.0), 0.0),
		0.0,
		6.0
	)
	behavior["reevaluation_count"] = maxi(
		_variant_int(behavior.get("reevaluation_count", 0), 0),
		0
	)
	behavior["target_available"] = _ensure_bool(
		behavior.get("target_available", false),
		false
	)
	behavior["target_goal_id"] = clampi(
		_variant_int(behavior.get("target_goal_id", 0), 0),
		0,
		10
	)
	behavior["target_position"] = _ensure_float_array(
		behavior.get("target_position", [0.0, 0.0]),
		2,
		0.0
	)
	behavior["target_creature_id"] = _variant_int(
		behavior.get("target_creature_id", -1),
		-1
	)
	behavior["target_is_memory"] = _ensure_bool(
		behavior.get("target_is_memory", false),
		false
	)
	behavior["target_memory_id"] = maxi(
		_variant_int(behavior.get("target_memory_id", 0), 0),
		0
	)
	behavior["target_source"] = (
		str(behavior.get("target_source", "direct"))
		if bool(behavior["target_available"])
		else "none"
	)
	if (
		behavior["target_source"] not in [
			"direct",
			"memory",
			"none",
		]
	):
		behavior["target_source"] = (
			"memory"
			if bool(behavior["target_is_memory"])
			else "direct"
		)

func _ensure_genome(p_genome: Dictionary) -> void:
	p_genome["input_weights"] = _ensure_float_array(p_genome.get("input_weights", []), 96, 0.0)
	p_genome["input_biases"] = _ensure_float_array(p_genome.get("input_biases", []), 6, 0.0)
	p_genome["output_weights"] = _ensure_float_array(p_genome.get("output_weights", []), 24, 0.0)
	p_genome["output_biases"] = _ensure_float_array(p_genome.get("output_biases", []), 4, 0.0)
	p_genome["speed"] = clampf(_variant_float(p_genome.get("speed", 1.0), 1.0), 0.65, 1.5)
	p_genome["metabolism"] = clampf(_variant_float(p_genome.get("metabolism", 0.9), 0.9), 0.55, 1.35)
	p_genome["perception"] = clampf(_variant_float(p_genome.get("perception", 1.0), 1.0), 0.65, 1.5)
	p_genome["sex"] = clampf(_variant_float(p_genome.get("sex", 1.0), 1.0), 0.0, 1.0)
	p_genome["lifespan"] = clampf(_variant_float(p_genome.get("lifespan", 70.0), 70.0), 45.0, 110.0)
	p_genome["disease_resistance"] = clampf(_variant_float(p_genome.get("disease_resistance", 1.0), 1.0), 0.45, 1.75)
	p_genome["rest_efficiency"] = clampf(_variant_float(p_genome.get("rest_efficiency", 1.0), 1.0), 0.55, 1.45)
	p_genome["swimming_capacity"] = clampf(
		_variant_float(
			p_genome.get("swimming_capacity", 0.0),
			0.0
		),
		0.0,
		1.0
	)
	if typeof(p_genome.get("phenotype", null)) != TYPE_DICTIONARY:
		p_genome["phenotype"] = {}
	var phenotype: Dictionary = p_genome["phenotype"]
	var defaults: Dictionary = PhenotypeScript.new().to_data()
	for trait_name: String in PhenotypeScript.TRAIT_NAMES:
		var bounds: Vector2 = PhenotypeScript.trait_bounds(trait_name)
		phenotype[trait_name] = clampf(
			_variant_float(phenotype.get(trait_name, defaults[trait_name]), float(defaults[trait_name])),
			bounds.x,
			bounds.y
		)

func _ensure_clock(p_clock: Dictionary) -> void:
	p_clock["step_size"] = maxf(_variant_float(p_clock.get("step_size", 0.1), 0.1), 0.001)
	p_clock["accumulator"] = maxf(_variant_float(p_clock.get("accumulator", 0.0), 0.0), 0.0)
	p_clock["time_scale"] = clampf(_variant_float(p_clock.get("time_scale", 1.0), 1.0), 0.25, 4.0)
	p_clock["running"] = _ensure_bool(p_clock.get("running", true), true)
	p_clock["max_steps_per_frame"] = maxi(_variant_int(p_clock.get("max_steps_per_frame", 120), 120), 1)

func _ensure_day_cycle(p_cycle: Dictionary, p_seed: String) -> void:
	p_cycle["phase"] = clampf(_variant_float(p_cycle.get("phase", 0.25), 0.25), 0.0, 1.0)
	p_cycle["duration_seconds"] = clampf(_variant_float(p_cycle.get("duration_seconds", 180.0), 180.0), 30.0, 3600.0)
	p_cycle["elapsed_seconds"] = clampf(_variant_float(p_cycle.get("elapsed_seconds", 45.0), 45.0), 0.0, p_cycle["duration_seconds"])
	p_cycle["weather"] = clampi(_variant_int(p_cycle.get("weather", 0), 0), 0, 3)
	p_cycle["weather_timer"] = maxf(_variant_float(p_cycle.get("weather_timer", 60.0), 60.0), 0.0)
	p_cycle["temperature_offset"] = _variant_float(p_cycle.get("temperature_offset", 0.0), 0.0)
	p_cycle["rng"] = _ensure_rng(p_cycle.get("rng", {}), p_seed)

func _ensure_top_rng_state(p_data: Dictionary, p_seed: String) -> Dictionary:
	var result: Dictionary = {}
	if typeof(p_data.get("rng_state", null)) == TYPE_DICTIONARY:
		result = p_data["rng_state"].duplicate(true)
	elif typeof(p_data.get("rng", null)) == TYPE_DICTIONARY:
		result = p_data["rng"].duplicate(true)

	var world_data: Dictionary = p_data["world"] if typeof(p_data.get("world", null)) == TYPE_DICTIONARY else {}
	var creature_data: Dictionary = p_data["creatures"] if typeof(p_data.get("creatures", null)) == TYPE_DICTIONARY else {}
	var day_data: Dictionary = p_data["day_cycle"] if typeof(p_data.get("day_cycle", null)) == TYPE_DICTIONARY else {}

	result["world"] = _ensure_rng(world_data.get("rng", result.get("world", {})), p_seed)
	result["creatures"] = _ensure_rng(creature_data.get("rng", result.get("creatures", {})), p_seed)
	result["genetics"] = _ensure_rng(
		creature_data.get("genetics", {}).get("rng", result.get("genetics", {})),
		p_seed
	)
	result["day_cycle"] = _ensure_rng(day_data.get("rng", result.get("day_cycle", {})), p_seed)
	return result

func _ensure_rng(p_rng: Variant, p_seed: String) -> Dictionary:
	var result: Dictionary = p_rng.duplicate(true) if typeof(p_rng) == TYPE_DICTIONARY else {}
	result["seed"] = _seed_text(result.get("seed", p_seed))
	result["state"] = _seed_text(result.get("state", "0"))
	return result

func _ensure_int_array(p_value: Variant, p_size: int, p_default: int) -> Array:
	var result: Array = []
	result.resize(p_size)
	for i in range(p_size):
		result[i] = p_default
	if typeof(p_value) == TYPE_ARRAY:
		for i in range(mini(p_value.size(), p_size)):
			result[i] = _variant_int(p_value[i], p_default)
	return result

func _ensure_float_array(p_value: Variant, p_size: int, p_default: float) -> Array:
	var result: Array = []
	result.resize(p_size)
	for i in range(p_size):
		result[i] = p_default
	if typeof(p_value) == TYPE_ARRAY:
		for i in range(mini(p_value.size(), p_size)):
			result[i] = _variant_float(p_value[i], p_default)
	return result

func _ensure_bool(p_value: Variant, p_default: bool) -> bool:
	if typeof(p_value) == TYPE_BOOL:
		return bool(p_value)
	return p_default

func _seed_text(p_value: Variant) -> String:
	match typeof(p_value):
		TYPE_INT:
			return str(int(p_value))
		TYPE_FLOAT:
			return str(int(p_value))
		TYPE_STRING:
			var text: String = str(p_value)
			if text.is_valid_int():
				return text
	return "0"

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
		TYPE_STRING:
			if str(p_value).is_valid_float():
				return float(p_value)
	return p_default
