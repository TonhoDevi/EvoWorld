extends SceneTree

const SaveManagerScript = preload("res://src/save/save_manager.gd")
const SaveStateScript = preload("res://src/save/save_state.gd")
const SaveValidatorScript = preload("res://src/save/save_validator.gd")
const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")
const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")

var _failures: int = 0
var _manager: SaveManager = null

func _initialize() -> void:
	_run_save_roundtrip_tests()

func _run() -> void:
	_run_save_roundtrip_tests()

func _run_save_roundtrip_tests() -> void:
	_manager = SaveManagerScript.new("user://evoworld_save_roundtrip_test")
	_cleanup()
	_test_core_roundtrip()
	_test_v5_validation_guards()
	_test_restore_resets_dead_population_transients()
	_test_corruption_fallback()
	_test_generic_atomic_roundtrip()
	_cleanup()
	print("SAVE_ROUNDTRIP " + ("ok" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)

func _check(p_condition: bool, p_name: String) -> void:
	if p_condition:
		print("PASS: " + p_name)
	else:
		push_error("FAIL: " + p_name)
		_failures += 1

func _test_core_roundtrip() -> void:
	var core: SimulationCoreScript = SimulationCoreScript.new(4242, 24, 24, 10, 25, "temperate", 180.0)
	core.advance(0.5)
	var selected: Variant = core.creatures.creatures[0]
	selected.behavior_state.start_goal(2, 0.83, 2, 1.2, 0.15, 1)
	selected.behavior_state.last_selection_reason_id = 1
	selected.behavior_state.last_event_id = 1
	selected.current_goal = 2
	selected.current_action = 2
	selected.behavior_reevaluation_remaining = 4.2
	selected.behavior_reevaluation_count = 7
	selected.behavior_target_available = true
	selected.behavior_target_goal = 2
	selected.behavior_target_position = selected.position
	selected.behavior_target_creature_id = -1
	var target_memory_id: int = selected.memory.remember(
		MemoryTypesScript.MemoryKind.WATER,
		selected.position
	)
	selected.behavior_target_is_memory = true
	selected.behavior_target_memory_id = target_memory_id
	selected.behavior_target_source = &"memory"
	selected.genome.swimming_capacity = 0.73
	selected.navigation_stuck_seconds = 0.70
	selected.navigation_repath_count = 3
	core.creatures.territory_system.queue_successful_visit(
		selected.id,
		selected.position,
		1.0
	)
	var flooded_cell: Vector2i = _find_land_cell(core.world)
	var flooded_index: int = core.world.index_at(flooded_cell.x, flooded_cell.y)
	var dry_terrain: int = int(core.world.terrain[flooded_index])
	core.world.set_water_at(flooded_cell.x, flooded_cell.y, 100.0)

	var first_data: Dictionary = _manager.capture_state(core)
	_check(first_data.has("format"), "core snapshot has a format")
	_check(
		int(first_data.get("version", 0)) == 5,
		"core snapshot uses save schema version 5"
	)
	_check(_is_plain_data(first_data), "core snapshot contains plain data only")
	_check(
		_is_plain_data(first_data["creatures"]["creatures"][0]["memory"])
		and _is_plain_data(first_data["creatures"]["territory"]),
		"memory and territory snapshots contain plain JSON-safe data"
	)
	_check(first_data["world"].has("rng"), "world snapshot includes RNG state")
	_check(first_data["world"].has("base_capacity"), "world snapshot includes base renewable capacity")
	_check(
		first_data["world"].has("height_field")
			and first_data["world"].has("resource_revision"),
		"v5 snapshot includes authoritative terrain and invalidation state"
	)
	_check(
		int(first_data["world"]["previous_land_terrain"][flooded_index]) == dry_terrain,
		"world snapshot preserves the land terrain beneath fresh water"
	)
	_check(
		bool(first_data["creatures"]["sensor_cache"].get("ready", false)),
		"creature snapshot includes a ready spatial sensor cache"
	)
	_check(first_data["creatures"].has("rng"), "creature snapshot includes RNG state")
	_check(
		first_data["creatures"]["creatures"][0]["genome"].has(
			"swimming_capacity"
		)
			and first_data["creatures"]["creatures"][0].has(
				"navigation_stuck_seconds"
			),
		"v5 snapshot includes swimming and navigation continuation state"
	)
	_check(first_data["creatures"]["genetics"].has("rng"), "genetics snapshot includes RNG state")
	_check(first_data["day_cycle"].has("rng"), "day cycle snapshot includes RNG state")
	_check(_manager.save_slot(core, 1) == OK, "first core save is atomic")

	core.advance(0.5)
	var first_step_count: int = core.step_count
	selected.behavior_state.start_goal(2, 0.83, 2, 1.2, 0.15, 1)
	selected.behavior_state.last_selection_reason_id = 1
	selected.behavior_state.last_event_id = 1
	selected.current_goal = 2
	selected.current_action = 2
	selected.behavior_reevaluation_remaining = 4.2
	selected.behavior_reevaluation_count = 7
	selected.behavior_target_available = true
	selected.behavior_target_goal = 2
	selected.behavior_target_position = selected.position
	selected.behavior_target_creature_id = -1
	target_memory_id = selected.memory.remember(
		MemoryTypesScript.MemoryKind.WATER,
		selected.position
	)
	selected.behavior_target_is_memory = true
	selected.behavior_target_memory_id = target_memory_id
	selected.behavior_target_source = &"memory"
	selected.genome.swimming_capacity = 0.73
	selected.navigation_stuck_seconds = 0.70
	selected.navigation_repath_count = 3
	core.creatures.territory_system.queue_successful_visit(
		selected.id,
		selected.position,
		0.75
	)
	_check(_manager.save_slot(core, 1) == OK, "second core save replaces primary")

	var loaded: Dictionary = _manager.load_slot(1)
	_check(not loaded.is_empty(), "current core save loads")
	_check(loaded["step_count"] == first_step_count, "loaded snapshot keeps step count")

	var restored: SimulationCoreScript = SimulationCoreScript.new(4242, 24, 24, 10, 25, "temperate", 180.0)
	_check(_manager.apply_state(restored, loaded), "loaded snapshot applies to a core")
	_check(restored.step_count == first_step_count, "restored core keeps step count")
	_check(restored.world.width == core.world.width and restored.world.height == core.world.height, "restored world keeps dimensions")
	_check(restored.creatures.get_population() == core.creatures.get_population(), "restored creature population matches")
	_check(restored.world.food.size() == core.world.food.size(), "restored world food array matches")
	_check(
		restored.world.previous_land_terrain == core.world.previous_land_terrain,
		"restored world preserves submerged terrain history"
	)
	_check(
		restored.world.base_capacity == core.world.base_capacity,
		"restored world preserves base renewable capacity"
	)
	_check(
		restored.world.biome_ids == core.world.biome_ids
		and restored.world.shelter_capacity == core.world.shelter_capacity,
		"restored world recomputes biome and shelter fields from saved sources"
	)
	_check(
		restored.world.resource_revision > first_data["world"].get("resource_revision", -1),
		"restored world invalidates resource caches"
	)
	var restored_sensor_cache: Dictionary = (
		restored.creatures._sensor_system.capture_state()
	)
	_check(
		_sensor_cache_states_equal(
			restored_sensor_cache,
			loaded["creatures"]["sensor_cache"]
		),
		"restored sensor cache matches the captured targets and cadence"
	)
	_check(restored.world._rng.get("state") == core.world._rng.get("state"), "restored world RNG state matches")
	_check(restored.creatures._rng.get("seed") == core.creatures._rng.get("seed"), "restored creature RNG seed matches")
	_check(restored.creatures._rng.get("state") == core.creatures._rng.get("state"), "restored creature RNG state matches")
	_check(restored.creatures._genetics._rng.get("state") == core.creatures._genetics._rng.get("state"), "restored genetics RNG state matches")
	_check(restored.day_cycle._rng.get("state") == core.day_cycle._rng.get("state"), "restored day-cycle RNG state matches")
	_check(
		_phenotypes_equal(
			restored.creatures.creatures[0].genome.capture_phenotype(),
			core.creatures.creatures[0].genome.capture_phenotype()
		),
		"restored creature phenotype matches"
	)
	_check(
		is_equal_approx(
			restored.creatures.creatures[0].genome.swimming_capacity,
			0.73
		)
		and is_equal_approx(
			restored.creatures.creatures[0].navigation_stuck_seconds,
			0.70
		)
		and restored.creatures.creatures[0].navigation_repath_count == 3,
		"restored creature preserves swimming and navigation continuation state"
	)
	_check(
		restored.creatures.creatures[0].behavior_state.goal_id
		== 2
		and restored.creatures.creatures[0].behavior_state.action_id
		== 2
		and is_equal_approx(
			restored.creatures.creatures[0].behavior_reevaluation_remaining,
			4.2
		)
		and restored.creatures.creatures[0].behavior_target_available,
		"restored creature preserves behavior intent, timer and target"
	)
	_check(
		restored.creatures.creatures[0].behavior_target_is_memory
		and restored.creatures.creatures[0].behavior_target_memory_id
		== target_memory_id
		and restored.creatures.creatures[0].behavior_target_source == &"memory"
		and restored.creatures.creatures[0].memory.get_record(
			target_memory_id
		) != null,
		"restored creature preserves target memory ID, source and memory payload"
	)
	_check(
		_plain_values_equal(
			restored.creatures.territory_system.capture_state(),
			loaded["creatures"]["territory"]
		),
		"restored territory preserves pending claims and batch cursor"
	)
	_check(
		first_data["creatures"]["creatures"][0]["genome"].has("phenotype"),
		"genome snapshot includes phenotype data"
	)
	restored.world.remove_water_at(flooded_cell.x, flooded_cell.y)
	core.world.remove_water_at(flooded_cell.x, flooded_cell.y)
	_check(
		int(restored.world.terrain[flooded_index]) == dry_terrain
		and int(core.world.terrain[flooded_index]) == dry_terrain,
		"draining a restored water cell returns its original land terrain"
	)

	var created: Variant = _manager.create_core(loaded)
	_check(created != null, "a core can be reconstructed from save data")
	if created != null:
		_check(created.step_count == first_step_count, "reconstructed core keeps step count")
		_check(created.world.width == core.world.width, "reconstructed core keeps world width")

	var state: SaveState = SaveStateScript.new()
	var plain_world: Dictionary = state.capture_state(restored)
	_check(_is_plain_data(plain_world), "restored snapshot remains plain data")

func _test_v5_validation_guards() -> void:
	var core: SimulationCoreScript = SimulationCoreScript.new(
		5252,
		16,
		16,
		4,
		12,
		"temperate",
		180.0
	)
	var creature: CreatureState = core.creatures.creatures[0]
	var memory_id: int = creature.memory.remember(
		MemoryTypesScript.MemoryKind.WATER,
		creature.position
	)
	creature.behavior_state.start_goal(2, 0.8, 2, 1.0, 0.2, 1)
	creature.behavior_target_available = true
	creature.behavior_target_goal = 2
	creature.behavior_target_position = creature.position
	creature.behavior_target_is_memory = true
	creature.behavior_target_memory_id = memory_id
	creature.behavior_target_source = &"memory"
	var state: SaveState = SaveStateScript.new()
	var valid: Dictionary = state.capture_state(core)
	var validator: SaveValidator = SaveValidatorScript.new()
	_check(validator.validate(valid), "v5 memory, terrain and navigation fixture is valid")
	var missing_batch: Dictionary = valid.duplicate(true)
	missing_batch.erase("creature_batch_index")
	_check(
		not validator.validate(missing_batch),
		"v5 validation requires a creature batch index"
	)
	var invalid_batch: Dictionary = valid.duplicate(true)
	invalid_batch["creature_batch_index"] = 6
	_check(
		not validator.validate(invalid_batch),
		"v5 validation rejects a batch index outside 0 through 5"
	)

	var oversized: Dictionary = valid.duplicate(true)
	oversized["creatures"]["creatures"][0]["memory"]["capacity"] = 17
	_check(
		not validator.validate(oversized),
		"v5 validation rejects memory beyond the hard capacity"
	)

	var out_of_bounds: Dictionary = valid.duplicate(true)
	out_of_bounds["creatures"]["creatures"][0]["memory"]["records"][0]["position"] = [
		float(core.world.width + 1),
		0.0,
	]
	_check(
		not validator.validate(out_of_bounds),
		"v5 validation rejects remembered positions outside the world"
	)

	var stale_target: Dictionary = valid.duplicate(true)
	stale_target["creatures"]["creatures"][0]["behavior"]["target_memory_id"] = (
		memory_id + 100
	)
	_check(
		not validator.validate(stale_target),
		"v5 validation rejects stale memory target IDs"
	)

	var invalid_owner: Dictionary = valid.duplicate(true)
	invalid_owner["creatures"]["territory"]["owners"][0]["owner_id"] = 9999
	_check(
		not validator.validate(invalid_owner),
		"v5 validation rejects territory owners not owned by live creatures"
	)

func _test_restore_resets_dead_population_transients() -> void:
	var source: SimulationCoreScript = SimulationCoreScript.new(
		5253,
		16,
		16,
		4,
		12,
		"temperate",
		180.0
	)
	var dead: CreatureState = source.creatures.creatures[0]
	dead.alive = false
	source.creatures.territory_system.remove_owner(dead.id)
	var state: SaveState = SaveStateScript.new()
	var payload: Dictionary = state.capture_state(source)

	var restored: SimulationCoreScript = SimulationCoreScript.new(
		5253,
		16,
		16,
		4,
		12,
		"temperate",
		180.0
	)
	restored.creatures._dead_count_pending = 0
	_check(
		state.restore(restored, payload),
		"dead-population save restores into an existing live core"
	)
	_check(
		restored.creatures.get_population() == 4,
		"restore can temporarily hold a dead entry before cleanup"
	)
	restored.advance(SimulationCoreScript.MACRO_STEP_SIZE)
	var dead_remains: bool = false
	for candidate: CreatureState in restored.creatures.creatures:
		if candidate.id == dead.id:
			dead_remains = true
	_check(
		restored.creatures.get_population() == 3
		and not dead_remains,
		"restore resets pending-death accounting and removes dead entries"
	)

func _test_corruption_fallback() -> void:
	var slot_path: String = _manager.slot_path(1)
	var first_save: FileAccess = FileAccess.open(slot_path, FileAccess.WRITE)
	if first_save != null:
		first_save.store_string("{\"format\":\"evoworld-save\",\"world\":")
		first_save.close()
	var loaded: Dictionary = _manager.load_slot(1)
	_check(not loaded.is_empty(), "corrupt primary falls back to backup")
	_check(_manager.get_last_status() == "ok", "backup fallback has ok status")
	_check(_manager.get_last_source().ends_with(".bak"), "backup fallback reports .bak source")

	var recovery_core: SimulationCoreScript = SimulationCoreScript.new(4242, 24, 24, 8, 25, "temperate", 180.0)
	_check(_manager.save_slot(recovery_core, 1) == OK, "saving over a corrupt primary preserves the backup")
	_check(FileAccess.file_exists(slot_path + ".bak"), "existing backup remains after recovery save")

func _test_generic_atomic_roundtrip() -> void:
	var path: String = _manager.base_directory + "/generic.json"
	var first: Dictionary = {
		"version": 3,
		"player": {"hp": 7, "position": [1.5, -2.0]},
		"flags": {"met_guard": true},
	}
	var second: Dictionary = first.duplicate(true)
	second["player"]["hp"] = 4
	_check(_manager.save_atomic(path, first) == OK, "generic first save writes")
	_check(_manager.save_atomic(path, second) == OK, "generic second save writes atomically")
	_check(_manager.load_save(path)["player"]["hp"] == 4, "generic atomic save round-trips")

	var corrupt: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if corrupt != null:
		corrupt.store_string("{\"version\":3,\"player\":")
		corrupt.close()
	var fallback: Dictionary = _manager.load_save(path)
	_check(fallback["player"]["hp"] == 7, "generic corrupt primary falls back to backup")

func _is_plain_data(p_value: Variant) -> bool:
	match typeof(p_value):
		TYPE_NIL:
			return false
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return true
		TYPE_ARRAY:
			for item in p_value:
				if not _is_plain_data(item):
					return false
			return true
		TYPE_DICTIONARY:
			for key in p_value:
				if typeof(key) != TYPE_STRING:
					return false
				if not _is_plain_data(p_value[key]):
					return false
			return true
	return false

func _plain_values_equal(p_left: Variant, p_right: Variant) -> bool:
	if p_left is Dictionary and p_right is Dictionary:
		var left: Dictionary = p_left
		var right: Dictionary = p_right
		if left.size() != right.size():
			return false
		for key: Variant in left:
			if not right.has(key):
				return false
			if not _plain_values_equal(left[key], right[key]):
				return false
		return true
	if p_left is Array and p_right is Array:
		var left: Array = p_left
		var right: Array = p_right
		if left.size() != right.size():
			return false
		for index in range(left.size()):
			if not _plain_values_equal(left[index], right[index]):
				return false
		return true
	if (
		(p_left is int or p_left is float)
		and (p_right is int or p_right is float)
	):
		return (
			is_equal_approx(float(p_left), float(p_right))
		)
	return p_left == p_right

func _phenotypes_equal(p_left: Dictionary, p_right: Dictionary) -> bool:
	if p_left.keys() != p_right.keys():
		return false
	for trait_name: Variant in p_left:
		if not is_equal_approx(float(p_left[trait_name]), float(p_right[trait_name])):
			return false
	return true

func _sensor_cache_states_equal(
	p_left: Dictionary,
	p_right: Dictionary
) -> bool:
	if bool(p_left.get("ready", false)) != bool(p_right.get("ready", false)):
		return false
	for key: String in [
		"schema",
		"revision_lag",
		"world_width",
		"world_height",
		"refresh_step_count",
		"refresh_calls",
		"unchanged_refreshes",
		"deferred_refreshes",
		"rebuild_count",
	]:
		if int(p_left.get(key, -1)) != int(p_right.get(key, -1)):
			return false
	for key: String in ["food_targets", "water_targets", "shelter_targets"]:
		if p_left.get(key, []) != p_right.get(key, []):
			return false
	return true

func _find_land_cell(p_world: Variant) -> Vector2i:
	for y in range(p_world.height):
		for x in range(p_world.width):
			var terrain_type: int = p_world.get_terrain(
				p_world.index_at(x, y)
			)
			if terrain_type in [
				WorldGridScript.TerrainType.BEACH,
				WorldGridScript.TerrainType.GRASS,
				WorldGridScript.TerrainType.FOREST,
				WorldGridScript.TerrainType.DRYLAND,
			]:
				return Vector2i(x, y)
	return Vector2i(
		maxi(p_world.width / 2, 0),
		maxi(p_world.height / 2, 0)
	)

func _cleanup() -> void:
	var paths: Array[String] = []
	for slot in range(5):
		paths.append(_manager.slot_path(slot))
		paths.append(_manager.slot_path(slot) + ".bak")
		paths.append(_manager.slot_path(slot) + ".tmp")
	paths.append(_manager.autosave_path())
	paths.append(_manager.autosave_path() + ".bak")
	paths.append(_manager.autosave_path() + ".tmp")
	paths.append(_manager.base_directory + "/generic.json")
	paths.append(_manager.base_directory + "/generic.json.bak")
	paths.append(_manager.base_directory + "/generic.json.tmp")
	for path in paths:
		var absolute_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(absolute_path)
