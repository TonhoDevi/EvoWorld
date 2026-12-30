class_name SaveSystem
extends RefCounted

const SaveManagerScript = preload("res://src/save/save_manager.gd")

var manager: SaveManager = SaveManagerScript.new()

func _init(p_base_directory: String = "") -> void:
	if not p_base_directory.is_empty():
		manager = SaveManagerScript.new(p_base_directory)

func capture_state(p_core: Variant) -> Dictionary:
	return manager.capture_state(p_core)

func apply_state(p_core: Variant, p_data: Dictionary) -> bool:
	return manager.apply_state(p_core, p_data)

func save_core(p_core: Variant, p_slot: int = 1) -> Error:
	return manager.save_core(p_core, p_slot)

func save_slot(p_core: Variant, p_slot: int = 1) -> Error:
	return manager.save_slot(p_core, p_slot)

func save_autosave(p_core: Variant) -> Error:
	return manager.save_autosave(p_core)

func save_atomic(p_path: String, p_data: Dictionary) -> Error:
	return manager.save_atomic(p_path, p_data)

func load_save(p_path: String) -> Dictionary:
	return manager.load_save(p_path)

func load_save_with_status(p_path: String) -> Dictionary:
	return manager.load_save_with_status(p_path)

func load_slot(p_slot: int) -> Dictionary:
	return manager.load_slot(p_slot)

func load_autosave() -> Dictionary:
	return manager.load_autosave()

func load(p_core: Variant, p_slot: int = 1) -> bool:
	return manager.load(p_core, p_slot)

func autosave_if_due(p_core: Variant, p_delta_seconds: float) -> bool:
	return manager.autosave_if_due(p_core, p_delta_seconds)

func set_autosave_interval(p_seconds: float) -> void:
	manager.set_autosave_interval(p_seconds)

func get_last_error() -> String:
	return manager.get_last_error()

func get_last_status() -> String:
	return manager.get_last_status()
