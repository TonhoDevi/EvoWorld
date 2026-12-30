class_name TerraformCommand
extends "res://src/godmode/god_command.gd"

const OPERATION_RAISE: String = "raise"
const OPERATION_LOWER: String = "lower"
const OPERATION_FLATTEN: String = "flatten"
const MAX_BRUSH_WIDTH: int = 16
const MAX_BRUSH_HEIGHT: int = 16
const MAX_TERRAIN_INTENSITY: float = 0.35
const MIN_BRUSH_FALLOFF: float = 0.15
const MIN_TERRAIN_HEIGHT: float = -1.0
const MAX_TERRAIN_HEIGHT: float = 1.0
const HEIGHT_COMPARISON_EPSILON: float = 0.000001

var operation: String = OPERATION_RAISE

func _init(
	p_id: int = 0,
	p_area: Rect2i = Rect2i(0, 0, 1, 1),
	p_intensity: float = 1.0,
	p_cost: float = 0.0,
	p_operation: String = OPERATION_RAISE,
	p_parameters: Variant = null
) -> void:
	_configure_command(p_id, p_area, p_intensity, p_cost)
	operation = p_operation.strip_edges().to_lower()
	parameters = {
		"operation": operation,
	}
	if typeof(p_parameters) == TYPE_DICTIONARY:
		var supplied: Dictionary = p_parameters
		for key: Variant in supplied:
			if typeof(key) == TYPE_STRING:
				parameters[str(key)] = supplied[key]
		if parameters.has("operation"):
			operation = str(parameters["operation"]).strip_edges().to_lower()
			parameters["operation"] = operation
	elif typeof(p_parameters) == TYPE_FLOAT or typeof(p_parameters) == TYPE_INT:
		parameters["target_height"] = float(p_parameters)

	parameter = operation
	validators = [
		"area_in_bounds",
		"area_dimensions_clamped",
		"terraform_operation_supported",
		"terraform_targets_not_ocean",
		"terraform_inputs_finite",
	]
	events_produced = ["terrain_height_changed", "terrain_domain_changed"]
	effect_timing = TIMING_IMMEDIATE

static func raise_area(
	p_area: Rect2i,
	p_intensity: float,
	p_id: int = 0,
	p_cost: float = 0.0
) -> TerraformCommand:
	return TerraformCommand.new(
		p_id,
		p_area,
		p_intensity,
		p_cost,
		OPERATION_RAISE
	)

static func lower_area(
	p_area: Rect2i,
	p_intensity: float,
	p_id: int = 0,
	p_cost: float = 0.0
) -> TerraformCommand:
	return TerraformCommand.new(
		p_id,
		p_area,
		p_intensity,
		p_cost,
		OPERATION_LOWER
	)

static func flatten_area(
	p_area: Rect2i,
	p_target_height: Variant = null,
	p_id: int = 0,
	p_cost: float = 0.0
) -> TerraformCommand:
	return TerraformCommand.new(
		p_id,
		p_area,
		0.0,
		p_cost,
		OPERATION_FLATTEN,
		{"target_height": p_target_height}
		if p_target_height != null
		else {}
	)

func get_kind() -> int:
	return Kind.TERRAFORM

func get_command_type() -> String:
	return "terraform"

func is_supported() -> bool:
	return true

func get_max_intensity() -> float:
	return MAX_TERRAIN_INTENSITY

func get_effective_area() -> Rect2i:
	return Rect2i(area.position, _effective_area_size())

func validate(p_context: Variant) -> Array[String]:
	var errors: Array[String] = super.validate(p_context)
	if parameters.has("target_height"):
		var raw_target: Variant = parameters["target_height"]
		if (
			(typeof(raw_target) == TYPE_FLOAT or typeof(raw_target) == TYPE_INT)
			and not _is_finite_float(float(raw_target))
		):
			errors.append("terraform_target_height_not_finite")
	return _unique_errors(errors)

func _validate_domain(p_world: Object) -> Array[String]:
	var errors: Array[String] = []
	for method_name: String in [
		"apply_terrain_edits",
		"get_height",
		"get_terrain",
		"in_bounds",
		"index_at",
	]:
		if not p_world.has_method(method_name):
			errors.append("world_missing_method_" + method_name)

	if (
		operation != OPERATION_RAISE
		and operation != OPERATION_LOWER
		and operation != OPERATION_FLATTEN
	):
		errors.append("terraform_operation_unsupported")
	elif (
		operation != OPERATION_FLATTEN
		and intensity <= 0.0
	):
		errors.append("terraform_intensity_not_positive")

	if parameters.has("target_height"):
		var raw_target: Variant = parameters["target_height"]
		if typeof(raw_target) != TYPE_FLOAT and typeof(raw_target) != TYPE_INT:
			errors.append("terraform_target_height_not_numeric")
		elif not _is_finite_float(float(raw_target)):
			errors.append("terraform_target_height_not_finite")

	if not errors.is_empty():
		return errors

	for cell: Vector2i in _effective_area_cells():
		var index: int = int(p_world.call("index_at", cell.x, cell.y))
		if int(p_world.call("get_terrain", index)) == 0:
			errors.append(
				"terraform_target_is_ocean_%d_%d" % [cell.x, cell.y]
			)
	return errors

func _normalized_parameters() -> Dictionary:
	var effective_area: Rect2i = get_effective_area()
	var details: Dictionary = {
		"operation": operation,
		"intensity": get_normalized_intensity(),
		"requested_intensity": intensity,
		"effective_area": {
			"x": effective_area.position.x,
			"y": effective_area.position.y,
			"width": effective_area.size.x,
			"height": effective_area.size.y,
		},
		"falloff": "radial_distance",
	}
	if parameters.has("target_height"):
		details["target_height"] = _normalized_target_height()
		details["requested_target_height"] = float(
			parameters["target_height"]
		)
	return details

func _build_normalizations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var normalized_intensity: float = get_normalized_intensity()
	if (
		_is_finite_float(intensity)
		and not is_equal_approx(normalized_intensity, intensity)
	):
		result.append({
			"field": "intensity",
			"requested": intensity,
			"effective": normalized_intensity,
		})

	var effective_size: Vector2i = _effective_area_size()
	if effective_size.x != area.size.x:
		result.append({
			"field": "area_width",
			"requested": area.size.x,
			"effective": effective_size.x,
		})
	if effective_size.y != area.size.y:
		result.append({
			"field": "area_height",
			"requested": area.size.y,
			"effective": effective_size.y,
		})
	if parameters.has("target_height"):
		var requested: float = float(parameters["target_height"])
		var normalized: float = _normalized_target_height()
		if (
			_is_finite_float(requested)
			and not is_equal_approx(requested, normalized)
		):
			result.append({
				"field": "target_height",
				"requested": requested,
				"effective": normalized,
			})
	return result

func _prepare_valid_plan(
	_p_context: Variant,
	p_world: Object
) -> Dictionary:
	var cells: Array[Vector2i] = _effective_area_cells()
	var weighted_target: float = 0.0
	var target_weight: float = 0.0
	for cell: Vector2i in cells:
		var falloff: float = _falloff_for_cell(cell)
		var index: int = int(p_world.call("index_at", cell.x, cell.y))
		weighted_target += float(p_world.call("get_height", index)) * falloff
		target_weight += falloff

	var flatten_target: float = _normalized_target_height()
	var target_source: String = "weighted_area_mean"
	if operation == OPERATION_FLATTEN:
		if not parameters.has("target_height"):
			flatten_target = (
				weighted_target / target_weight
				if target_weight > 0.0
				else 0.0
			)
		else:
			target_source = "parameters"
		flatten_target = clampf(
			flatten_target,
			MIN_TERRAIN_HEIGHT,
			MAX_TERRAIN_HEIGHT
		)

	var operations: Array[Dictionary] = []
	for cell: Vector2i in cells:
		var index: int = int(p_world.call("index_at", cell.x, cell.y))
		var before: float = float(p_world.call("get_height", index))
		var falloff: float = _falloff_for_cell(cell)
		var after: float = before
		match operation:
			OPERATION_RAISE:
				after = before + get_normalized_intensity() * falloff
			OPERATION_LOWER:
				after = before - get_normalized_intensity() * falloff
			OPERATION_FLATTEN:
				after = flatten_target
		after = clampf(after, MIN_TERRAIN_HEIGHT, MAX_TERRAIN_HEIGHT)
		operations.append({
			"operation": operation,
			"x": cell.x,
			"y": cell.y,
			"index": index,
			"terrain_before": int(p_world.call("get_terrain", index)),
			"height_before": before,
			"height_after": after,
			"height_delta_planned": after - before,
			"falloff": falloff,
		})

	var revision_value: Variant = p_world.get("resource_revision")
	var revision_before: int = int(revision_value) if typeof(revision_value) == TYPE_INT else -1
	return {
		"valid": true,
		"errors": [],
		"operations": operations,
		"resource_revision_before": revision_before,
		"target_height": flatten_target if operation == OPERATION_FLATTEN else null,
		"target_height_source": target_source if operation == OPERATION_FLATTEN else "not_applicable",
	}

func _apply_valid_plan(
	p_context: Variant,
	p_plan: Dictionary
) -> GodCommandResultScript:
	var world: Object = resolve_world(p_context)
	if world == null:
		return _failure_result(
			["world_unavailable_during_apply"],
			p_plan.get("normalizations", [])
		)
	var raw_operations: Variant = p_plan.get("operations", [])
	if typeof(raw_operations) != TYPE_ARRAY or (raw_operations as Array).is_empty():
		return _failure_result(
			["invalid_prepared_terraform_operations"],
			p_plan.get("normalizations", [])
		)
	var operations: Array = raw_operations
	var expected_revision: int = int(
		p_plan.get("resource_revision_before", -1)
	)
	var current_revision: Variant = world.get("resource_revision")
	if (
		expected_revision >= 0
		and typeof(current_revision) == TYPE_INT
		and int(current_revision) != expected_revision
	):
		return _failure_result(
			["world_changed_after_terraform_prepare"],
			p_plan.get("normalizations", [])
		)

	var edit_operations: Array[Dictionary] = []
	var operation_order_errors: Array[String] = []
	for raw_operation: Variant in operations:
		if typeof(raw_operation) != TYPE_DICTIONARY:
			operation_order_errors.append("invalid_prepared_terraform_operation")
			break
		var plan_operation: Dictionary = raw_operation
		var x: int = int(plan_operation.get("x", -1))
		var y: int = int(plan_operation.get("y", -1))
		if not bool(world.call("in_bounds", x, y)):
			operation_order_errors.append("prepared_terraform_cell_out_of_bounds")
			break
		var index: int = int(world.call("index_at", x, y))
		var expected_before: float = float(
			plan_operation.get("height_before", NAN)
		)
		var expected_terrain: int = int(
			plan_operation.get("terrain_before", -1)
		)
		var actual_before: float = float(world.call("get_height", index))
		var actual_terrain: int = int(world.call("get_terrain", index))
		var after: float = float(plan_operation.get("height_after", NAN))
		if (
			not is_finite(after)
			or not is_finite(expected_before)
			or absf(actual_before - expected_before) > HEIGHT_COMPARISON_EPSILON
		):
			operation_order_errors.append("terraform_plan_height_state_changed")
			break
		if actual_terrain == 0 or actual_terrain != expected_terrain:
			operation_order_errors.append("terraform_plan_terrain_state_changed")
			break
		edit_operations.append({
			"x": x,
			"y": y,
			"height_after": after,
		})

	if not operation_order_errors.is_empty():
		return _failure_result(
			operation_order_errors,
			p_plan.get("normalizations", [])
		)

	var raw_edit_result: Variant = world.call(
		"apply_terrain_edits",
		edit_operations
	)
	if typeof(raw_edit_result) != TYPE_DICTIONARY:
		return _failure_result(
			["terrain_edit_result_invalid"],
			p_plan.get("normalizations", [])
		)
	var edit_result: Dictionary = raw_edit_result
	if not bool(edit_result.get("applied", false)):
		return _failure_result(
			_variant_strings(edit_result.get("errors", [])),
			p_plan.get("normalizations", [])
		)

	var effects: Array[Dictionary] = []
	var events: Array[Dictionary] = []
	for raw_operation: Variant in operations:
		var plan_operation: Dictionary = raw_operation
		var x: int = int(plan_operation.get("x", 0))
		var y: int = int(plan_operation.get("y", 0))
		var index: int = int(world.call("index_at", x, y))
		var before: float = float(plan_operation.get("height_before", 0.0))
		var after: float = float(world.call("get_height", index))
		var changed: bool = absf(after - before) > HEIGHT_COMPARISON_EPSILON
		effects.append({
			"effect": _effect_name(),
			"x": x,
			"y": y,
			"operation": operation,
			"height_before": before,
			"height_after": after,
			"height_delta": after - before,
			"falloff": float(plan_operation.get("falloff", 0.0)),
			"changed": changed,
		})
		if changed:
			events.append({
				"event": "terrain_height_changed",
				"x": x,
				"y": y,
				"operation": operation,
			})

	if bool(edit_result.get("changed", false)):
		events.append({
			"event": "terrain_domain_changed",
			"changed_cells": int(edit_result.get("changed_cells", 0)),
			"recomputed_cells": int(edit_result.get("recomputed_cells", 0)),
		})

	var details: Dictionary = p_plan.get("details", {})
	details = details.duplicate(true)
	details["changed_cells"] = int(edit_result.get("changed_cells", 0))
	details["target_cells"] = operations.size()
	details["recomputed_cells"] = int(edit_result.get("recomputed_cells", 0))
	details["resource_revision_before"] = int(
		edit_result.get("resource_revision_before", expected_revision)
	)
	details["resource_revision_after"] = int(
		edit_result.get("resource_revision_after", expected_revision)
	)
	details["target_height"] = p_plan.get("target_height", null)
	details["target_height_source"] = str(
		p_plan.get("target_height_source", "not_applicable")
	)
	details["water_and_terrain_preserved"] = true
	return GodCommandResultScript.new(
		GodCommandResultScript.STATUS_APPLIED,
		id,
		get_kind(),
		get_command_type(),
		[],
		effects,
		events,
		_dictionary_array(p_plan.get("normalizations", [])),
		details
	)

func _failure_result(
	p_errors: Array[String],
	p_normalizations: Variant
) -> GodCommandResultScript:
	return GodCommandResultScript.new(
		GodCommandResultScript.STATUS_FAILED,
		id,
		get_kind(),
		get_command_type(),
		_unique_errors(p_errors),
		[],
		[],
		_dictionary_array(p_normalizations),
		{}
	)

func _effective_area_size() -> Vector2i:
	return Vector2i(
		clampi(area.size.x, 1, MAX_BRUSH_WIDTH),
		clampi(area.size.y, 1, MAX_BRUSH_HEIGHT)
	)

func _effective_area_cells() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	var size: Vector2i = _effective_area_size()
	for y in range(area.position.y, area.position.y + size.y):
		for x in range(area.position.x, area.position.x + size.x):
			result.append(Vector2i(x, y))
	return result

func _falloff_for_cell(p_cell: Vector2i) -> float:
	var size: Vector2i = _effective_area_size()
	if size.x <= 1 and size.y <= 1:
		return 1.0
	var center: Vector2 = Vector2(
		float(area.position.x) + float(size.x - 1) * 0.5,
		float(area.position.y) + float(size.y - 1) * 0.5
	)
	var corner_distance: float = Vector2(
		float(size.x - 1) * 0.5,
		float(size.y - 1) * 0.5
	).length()
	if corner_distance <= 0.0:
		return 1.0
	var normalized_distance: float = clampf(
		Vector2(float(p_cell.x), float(p_cell.y)).distance_to(center)
		/ corner_distance,
		0.0,
		1.0
	)
	return lerpf(
		1.0,
		MIN_BRUSH_FALLOFF,
		normalized_distance
	)

func _normalized_target_height() -> float:
	if not parameters.has("target_height"):
		return 0.0
	var raw_target: Variant = parameters["target_height"]
	if typeof(raw_target) != TYPE_FLOAT and typeof(raw_target) != TYPE_INT:
		return 0.0
	return clampf(
		float(raw_target),
		MIN_TERRAIN_HEIGHT,
		MAX_TERRAIN_HEIGHT
	) if is_finite(float(raw_target)) else 0.0

func _effect_name() -> String:
	match operation:
		OPERATION_LOWER:
			return "terrain_lowered"
		OPERATION_FLATTEN:
			return "terrain_flattened"
		_:
			return "terrain_raised"
