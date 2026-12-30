class_name SaveCodec
extends RefCounted

const SaveStateScript = preload("res://src/save/save_state.gd")

var _state: SaveState = SaveStateScript.new()

func encode(p_core: Variant) -> Dictionary:
	return _state.capture(p_core)

func decode(p_core: Variant, p_data: Dictionary) -> bool:
	return _state.restore(p_core, p_data)

func capture_state(p_core: Variant) -> Dictionary:
	return encode(p_core)

func apply_state(p_core: Variant, p_data: Dictionary) -> bool:
	return decode(p_core, p_data)

func create_core(p_data: Dictionary) -> Variant:
	return _state.create_core(p_data)

func get_last_error() -> String:
	return _state.get_last_error()
