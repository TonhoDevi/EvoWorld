class_name GodCommandRecorder
extends RefCounted

const GodCommandScript = preload("res://src/godmode/god_command.gd")
const GodCommandResultScript = preload("res://src/godmode/god_command_result.gd")

const SCHEMA: String = "evoworld.godmode.audit"
const SCHEMA_VERSION: int = 1
const DEFAULT_MAX_ENTRIES: int = 2048

var max_entries: int = DEFAULT_MAX_ENTRIES
var _entries: Array[Dictionary] = []
var _next_sequence: int = 1

func _init(p_max_entries: int = DEFAULT_MAX_ENTRIES) -> void:
	max_entries = clampi(p_max_entries, 1, 1000000)

func record(
	p_command: GodCommandScript,
	p_result: GodCommandResultScript
) -> Dictionary:
	if p_command == null or p_result == null:
		return {}

	var entry: Dictionary = {
		"sequence": _next_sequence,
		"command": p_command.to_audit_payload(),
		"result": p_result.to_audit_payload(),
	}
	_next_sequence += 1
	_entries.append(entry)
	_trim_history()
	return entry.duplicate(true)

func record_command(
	p_command: GodCommandScript,
	p_result: GodCommandResultScript
) -> Dictionary:
	return record(p_command, p_result)

func get_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in _entries:
		result.append(entry.duplicate(true))
	return result

func get_last_entry() -> Dictionary:
	if _entries.is_empty():
		return {}
	return _entries[_entries.size() - 1].duplicate(true)

func size() -> int:
	return _entries.size()

func clear() -> void:
	_entries.clear()
	_next_sequence = 1

func to_audit_payload() -> Dictionary:
	return {
		"schema": SCHEMA,
		"version": SCHEMA_VERSION,
		"count": _entries.size(),
		"next_sequence": _next_sequence,
		"max_entries": max_entries,
		"entries": get_entries(),
	}

func to_dictionary() -> Dictionary:
	return to_audit_payload()

func _trim_history() -> void:
	var excess: int = _entries.size() - max_entries
	if excess <= 0:
		return
	_entries = _entries.slice(excess, _entries.size())
