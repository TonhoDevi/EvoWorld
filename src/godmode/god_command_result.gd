class_name GodCommandResult
extends RefCounted

const SCHEMA: String = "evoworld.godmode.command_result"
const SCHEMA_VERSION: int = 1

const STATUS_APPLIED: String = "applied"
const STATUS_REJECTED: String = "rejected"
const STATUS_NOT_IMPLEMENTED: String = "not_implemented"
const STATUS_FAILED: String = "failed"

var status: String = STATUS_REJECTED
var command_id: int = -1
var command_kind: int = 0
var command_type: String = "unknown"
var errors: Array[String] = []
var effects: Array[Dictionary] = []
var events: Array[Dictionary] = []
var normalizations: Array[Dictionary] = []
var details: Dictionary = {}

func _init(
	p_status: String = STATUS_REJECTED,
	p_command_id: int = -1,
	p_command_kind: int = 0,
	p_command_type: String = "unknown",
	p_errors: Array[String] = [],
	p_effects: Array[Dictionary] = [],
	p_events: Array[Dictionary] = [],
	p_normalizations: Array[Dictionary] = [],
	p_details: Dictionary = {}
) -> void:
	status = p_status
	command_id = p_command_id
	command_kind = p_command_kind
	command_type = p_command_type
	errors = _copy_strings(p_errors)
	effects = _copy_dictionary_array(p_effects)
	events = _copy_dictionary_array(p_events)
	normalizations = _copy_dictionary_array(p_normalizations)
	details = p_details.duplicate(true)

func is_applied() -> bool:
	return status == STATUS_APPLIED

func is_rejected() -> bool:
	return status == STATUS_REJECTED

func is_not_implemented() -> bool:
	return status == STATUS_NOT_IMPLEMENTED

func is_failure() -> bool:
	return status == STATUS_FAILED

func get_effects() -> Array[Dictionary]:
	return _copy_dictionary_array(effects)

func get_events() -> Array[Dictionary]:
	return _copy_dictionary_array(events)

func get_errors() -> Array[String]:
	return _copy_strings(errors)

func to_audit_payload() -> Dictionary:
	return {
		"schema": SCHEMA,
		"version": SCHEMA_VERSION,
		"status": status,
		"applied": is_applied(),
		"atomic": true,
		"partial_effects": false,
		"id": command_id,
		"kind": command_kind,
		"type": command_type,
		"errors": _copy_strings(errors),
		"effects": _copy_dictionary_array(effects),
		"events": _copy_dictionary_array(events),
		"normalizations": _copy_dictionary_array(normalizations),
		"details": details.duplicate(true),
		"effect_count": effects.size(),
		"event_count": events.size(),
	}

func to_dictionary() -> Dictionary:
	return to_audit_payload()

func get_summary() -> String:
	return "%s:%s:%d effects:%d errors" % [
		command_type,
		status,
		effects.size(),
		errors.size(),
	]

func _copy_strings(p_values: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for value: String in p_values:
		result.append(value)
	return result

func _copy_dictionary_array(p_values: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for value: Dictionary in p_values:
		result.append(value.duplicate(true))
	return result
