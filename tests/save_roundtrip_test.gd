extends SceneTree

const SaveManagerScript = preload("res://src/save/save_manager.gd")
const SaveStateScript = preload("res://src/save/save_state.gd")
const SimulationCoreScript = preload("res://src/core/simulation_core.gd")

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

	var first_data: Dictionary = _manager.capture_state(core)
	_check(first_data.has("format"), "core snapshot has a format")
	_check(_is_plain_data(first_data), "core snapshot contains plain data only")
	_check(first_data["world"].has("rng"), "world snapshot includes RNG state")
	_check(first_data["creatures"].has("rng"), "creature snapshot includes RNG state")
	_check(first_data["creatures"]["genetics"].has("rng"), "genetics snapshot includes RNG state")
	_check(first_data["day_cycle"].has("rng"), "day cycle snapshot includes RNG state")
	_check(_manager.save_slot(core, 1) == OK, "first core save is atomic")

	core.advance(0.5)
	var first_step_count: int = core.step_count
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
		restored.world.resource_revision > first_data["world"].get("resource_revision", -1),
		"restored world invalidates resource caches"
	)
	_check(restored.world._rng.get("state") == core.world._rng.get("state"), "restored world RNG state matches")
	_check(restored.creatures._rng.get("seed") == core.creatures._rng.get("seed"), "restored creature RNG seed matches")
	_check(restored.creatures._rng.get("state") == core.creatures._rng.get("state"), "restored creature RNG state matches")
	_check(restored.creatures._genetics._rng.get("state") == core.creatures._genetics._rng.get("state"), "restored genetics RNG state matches")
	_check(restored.day_cycle._rng.get("state") == core.day_cycle._rng.get("state"), "restored day-cycle RNG state matches")

	var created: Variant = _manager.create_core(loaded)
	_check(created != null, "a core can be reconstructed from save data")
	if created != null:
		_check(created.step_count == first_step_count, "reconstructed core keeps step count")
		_check(created.world.width == core.world.width, "reconstructed core keeps world width")

	var state: SaveState = SaveStateScript.new()
	var plain_world: Dictionary = state.capture_state(restored)
	_check(_is_plain_data(plain_world), "restored snapshot remains plain data")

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
