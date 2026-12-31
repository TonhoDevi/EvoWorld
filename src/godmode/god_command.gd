class_name GodCommand
extends RefCounted

const GodCommandResultScript = preload("res://src/godmode/god_command_result.gd")

const SCHEMA: String = "evoworld.godmode.command"
const SCHEMA_VERSION: int = 1
const MAX_CELLS_PER_COMMAND: int = 4096
const TIMING_IMMEDIATE: String = "immediate"
const TIMING_PER_STEP: String = "per_step"

enum Kind {
	UNKNOWN,
	WATER,
	FOOD,
	TERRAFORM,
	CLIMATE,
	RESOURCE,
	DISEASE,
	CURE,
	MUTATION,
	CATASTROPHE,
	RELOCATE,
}

var id: int = 0
var parameter: String = "intervention"
var area: Rect2i = Rect2i(0, 0, 1, 1)
var intensity: float = 1.0
var cost: float = 0.0
var validators: Array[String] = []
var events_produced: Array[String] = []
var effect_timing: String = TIMING_IMMEDIATE
var parameters: Dictionary = {}

func _init(
	p_id: int = 0,
	p_area: Rect2i = Rect2i(0, 0, 1, 1),
	p_intensity: float = 1.0,
	p_cost: float = 0.0
) -> void:
	_configure_command(p_id, p_area, p_intensity, p_cost)

func _configure_command(
	p_id: int,
	p_area: Rect2i,
	p_intensity: float,
	p_cost: float
) -> void:
	id = p_id
	area = p_area
	intensity = p_intensity
	cost = p_cost

func get_kind() -> int:
	return Kind.UNKNOWN

func get_command_type() -> String:
	return "unknown"

func is_supported() -> bool:
	return false

func get_max_intensity() -> float:
	return 100.0

func get_normalized_intensity() -> float:
	return clampf(intensity, 0.0, get_max_intensity())

func get_command_id() -> int:
	return id

func validate(p_context: Variant) -> Array[String]:
	var errors: Array[String] = []
	if id < 0:
		errors.append("command_id_negative")
	if not _is_finite_float(intensity):
		errors.append("intensity_not_finite")
	elif intensity < 0.0:
		errors.append("intensity_negative")
	if not _is_finite_float(cost):
		errors.append("cost_not_finite")
	elif cost < 0.0:
		errors.append("cost_negative")
	if parameter.strip_edges().is_empty():
		errors.append("parameter_empty")
	if not _is_plain_data(parameters):
		errors.append("parameters_not_plain")

	var area_cell_count: int = area.size.x * area.size.y
	if area.size.x <= 0 or area.size.y <= 0:
		errors.append("area_size_invalid")
	elif area_cell_count > MAX_CELLS_PER_COMMAND:
		errors.append("area_too_large")
	if effect_timing != TIMING_IMMEDIATE and effect_timing != TIMING_PER_STEP:
		errors.append("effect_timing_invalid")

	var world: Object = resolve_world(p_context)
	if world == null:
		errors.append("world_unavailable")
	elif not _area_in_bounds(world):
		errors.append("area_out_of_bounds")

	if not errors.is_empty() or world == null:
		return _unique_errors(errors)

	errors.append_array(_validate_domain(world))
	return _unique_errors(errors)

func prepare_plan(p_context: Variant) -> Dictionary:
	var validation_errors: Array[String] = validate(p_context)
	if not validation_errors.is_empty():
		return {
			"valid": false,
			"supported": is_supported(),
			"errors": validation_errors,
			"normalizations": [],
			"details": {},
			"operations": [],
		}

	var normalizations: Array[Dictionary] = _build_normalizations()
	var details: Dictionary = _normalized_parameters()
	if not is_supported():
		return {
			"valid": true,
			"supported": false,
			"errors": [],
			"normalizations": normalizations,
			"details": details,
			"operations": [],
		}

	var plan: Dictionary = _prepare_valid_plan(
		p_context,
		resolve_world(p_context)
	)
	plan["valid"] = bool(plan.get("valid", true))
	plan["supported"] = true
	plan["errors"] = _variant_strings(plan.get("errors", []))
	plan["normalizations"] = normalizations
	plan["details"] = details
	return plan

func apply_prepared(
	p_context: Variant,
	p_plan: Dictionary
) -> GodCommandResultScript:
	var plan_errors: Array[String] = _variant_strings(
		p_plan.get("errors", [])
	)
	if not bool(p_plan.get("valid", false)):
		return GodCommandResultScript.new(
			GodCommandResultScript.STATUS_REJECTED,
			id,
			get_kind(),
			get_command_type(),
			plan_errors,
			[],
			[],
			[],
			{}
		)
	if not is_supported():
		return GodCommandResultScript.new(
			GodCommandResultScript.STATUS_NOT_IMPLEMENTED,
			id,
			get_kind(),
			get_command_type(),
			[],
			[],
			[],
			_dictionary_array(p_plan.get("normalizations", [])),
			p_plan.get("details", {})
		)
	return _apply_valid_plan(p_context, p_plan)

func resolve_world(p_context: Variant) -> Object:
	if p_context is Object:
		var direct: Object = p_context
		if _looks_like_world(direct):
			return direct
	var candidate: Variant = _resolve_member(p_context, "world")
	if candidate is Object:
		var world: Object = candidate
		if _looks_like_world(world):
			return world
	return null

func resolve_creatures(p_context: Variant) -> Object:
	if p_context is Object:
		var direct: Object = p_context
		if direct.has_method("invalidate_sensor_index"):
			return direct
	var candidate: Variant = _resolve_member(p_context, "creatures")
	if candidate is Object:
		var creatures: Object = candidate
		if creatures.has_method("invalidate_sensor_index"):
			return creatures
	return null

func resolve_day_cycle(p_context: Variant) -> Object:
	var candidate: Variant = _resolve_member(p_context, "day_cycle")
	return candidate if candidate is Object else null

func to_audit_payload() -> Dictionary:
	return {
		"schema": SCHEMA,
		"version": SCHEMA_VERSION,
		"id": id,
		"kind": get_kind(),
		"type": get_command_type(),
		"parameter": parameter,
		"parameters": _audit_safe_value(parameters),
		"area": {
			"x": area.position.x,
			"y": area.position.y,
			"width": area.size.x,
			"height": area.size.y,
		},
		"intensity": _audit_safe_value(intensity),
		"cost": _audit_safe_value(cost),
		"validators": validators.duplicate(),
		"events_produced": events_produced.duplicate(),
		"effect_timing": effect_timing,
		"supported": is_supported(),
		"atomic": true,
	}

func to_dictionary() -> Dictionary:
	return to_audit_payload()

func get_description() -> String:
	return "%s(id=%d, parameter=%s, area=%s, intensity=%s)" % [
		get_command_type(),
		id,
		parameter,
		str(area),
		str(intensity),
	]

func _validate_domain(_p_world: Object) -> Array[String]:
	return []

func _normalized_parameters() -> Dictionary:
	return {
		"parameter": parameter,
		"intensity": get_normalized_intensity(),
	}

func _build_normalizations() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var normalized: float = get_normalized_intensity()
	if normalized != intensity and _is_finite_float(intensity):
		result.append({
			"field": "intensity",
			"requested": intensity,
			"effective": normalized,
		})
	return result

func _prepare_valid_plan(
	_p_context: Variant,
	_p_world: Object
) -> Dictionary:
	return {
		"valid": false,
		"errors": ["command_has_no_apply_implementation"],
		"operations": [],
	}

func _apply_valid_plan(
	_p_context: Variant,
	_p_plan: Dictionary
) -> GodCommandResultScript:
	return GodCommandResultScript.new(
		GodCommandResultScript.STATUS_FAILED,
		id,
		get_kind(),
		get_command_type(),
		["command_has_no_apply_implementation"],
		[],
		[],
		[],
		{}
	)

func _area_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if area.size.x <= 0 or area.size.y <= 0:
		return cells
	for y in range(area.position.y, area.position.y + area.size.y):
		for x in range(area.position.x, area.position.x + area.size.x):
			cells.append(Vector2i(x, y))
	return cells

func _area_in_bounds(p_world: Object) -> bool:
	if p_world == null or not p_world.has_method("in_bounds"):
		return false
	if area.size.x <= 0 or area.size.y <= 0:
		return false
	var last_x: int = area.position.x + area.size.x - 1
	var last_y: int = area.position.y + area.size.y - 1
	return (
		bool(p_world.call("in_bounds", area.position.x, area.position.y))
		and bool(p_world.call("in_bounds", last_x, last_y))
	)

func _resolve_member(p_context: Variant, p_name: String) -> Variant:
	if typeof(p_context) == TYPE_DICTIONARY:
		var data: Dictionary = p_context
		return data.get(p_name, null)
	if p_context is Object:
		var object: Object = p_context
		for property_data: Variant in object.get_property_list():
			if typeof(property_data) != TYPE_DICTIONARY:
				continue
			var property: Dictionary = property_data
			if str(property.get("name", "")) == p_name:
				return object.get(p_name)
	return null

func _looks_like_world(p_world: Object) -> bool:
	return p_world != null and p_world.has_method("in_bounds")

func _is_plain_data(p_value: Variant) -> bool:
	match typeof(p_value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return true
		TYPE_FLOAT:
			return _is_finite_float(float(p_value))
		TYPE_ARRAY:
			for item: Variant in p_value:
				if not _is_plain_data(item):
					return false
			return true
		TYPE_DICTIONARY:
			var data: Dictionary = p_value
			for key: Variant in data:
				if typeof(key) != TYPE_STRING or not _is_plain_data(data[key]):
					return false
			return true
	return false

func _audit_safe_value(p_value: Variant) -> Variant:
	match typeof(p_value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_STRING:
			return p_value
		TYPE_FLOAT:
			return float(p_value) if _is_finite_float(float(p_value)) else "<non_finite_float>"
		TYPE_ARRAY:
			var safe_array: Array = []
			for item: Variant in p_value:
				safe_array.append(_audit_safe_value(item))
			return safe_array
		TYPE_DICTIONARY:
			var safe_dictionary: Dictionary = {}
			var data: Dictionary = p_value
			for key: Variant in data:
				if typeof(key) == TYPE_STRING:
					safe_dictionary[str(key)] = _audit_safe_value(data[key])
			return safe_dictionary
	return "<unsupported:%s>" % type_string(typeof(p_value))

func _is_finite_float(p_value: float) -> bool:
	return (
		p_value == p_value
		and p_value != INF
		and p_value != -INF
	)

func _unique_errors(p_errors: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for error: String in p_errors:
		if not error in result:
			result.append(error)
	return result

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
