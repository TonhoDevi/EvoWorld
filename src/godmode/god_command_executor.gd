class_name GodCommandExecutor
extends RefCounted

const GodCommandScript = preload("res://src/godmode/god_command.gd")
const GodCommandResultScript = preload("res://src/godmode/god_command_result.gd")
const GodCommandRecorderScript = preload("res://src/godmode/god_command_recorder.gd")

var recorder: GodCommandRecorderScript = GodCommandRecorderScript.new()

func _init(p_recorder: GodCommandRecorderScript = null) -> void:
	if p_recorder != null:
		recorder = p_recorder

func apply(
	p_command: GodCommandScript,
	p_context: Variant
) -> GodCommandResultScript:
	if p_command == null:
		return GodCommandResultScript.new(
			GodCommandResultScript.STATUS_REJECTED,
			-1,
			GodCommandScript.Kind.UNKNOWN,
			"unknown",
			["command_is_null"],
			[],
			[],
			[],
			{}
		)

	var plan: Dictionary = p_command.prepare_plan(p_context)
	var plan_errors: Array[String] = _variant_strings(
		plan.get("errors", [])
	)
	var result: GodCommandResultScript = null
	if not bool(plan.get("valid", false)):
		result = GodCommandResultScript.new(
			GodCommandResultScript.STATUS_REJECTED,
			p_command.id,
			p_command.get_kind(),
			p_command.get_command_type(),
			plan_errors,
			[],
			[],
			[],
			plan.get("details", {})
		)
	elif not p_command.is_supported():
		result = GodCommandResultScript.new(
			GodCommandResultScript.STATUS_NOT_IMPLEMENTED,
			p_command.id,
			p_command.get_kind(),
			p_command.get_command_type(),
			[],
			[],
			[],
			_dictionary_array(plan.get("normalizations", [])),
			plan.get("details", {})
		)
	else:
		result = p_command.apply_prepared(p_context, plan)
		if result == null:
			result = GodCommandResultScript.new(
				GodCommandResultScript.STATUS_FAILED,
				p_command.id,
				p_command.get_kind(),
				p_command.get_command_type(),
				["command_apply_returned_null"],
				[],
				[],
				[],
				plan.get("details", {})
			)

	recorder.record(p_command, result)
	return result

func execute(
	p_context: Variant,
	p_command: GodCommandScript
) -> GodCommandResultScript:
	return apply(p_command, p_context)

func execute_command(
	p_context: Variant,
	p_command: GodCommandScript
) -> GodCommandResultScript:
	return apply(p_command, p_context)

func get_audit_payload() -> Dictionary:
	return recorder.to_audit_payload()

func _variant_strings(p_values: Variant) -> Array[String]:
	var result: Array[String] = []
	if typeof(p_values) != TYPE_ARRAY:
		return result
	for value: Variant in p_values:
		result.append(str(value))
	return result

func _dictionary_array(p_values: Variant) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if typeof(p_values) != TYPE_ARRAY:
		return result
	for value: Variant in p_values:
		if typeof(value) == TYPE_DICTIONARY:
			var entry: Dictionary = value
			result.append(entry.duplicate(true))
	return result
