class_name WaterCommand
extends "res://src/godmode/god_command.gd"

const WorldGridScript = preload("res://src/world/world_grid.gd")

const OPERATION_ADD: String = "add"
const OPERATION_REMOVE: String = "remove"
const DEFAULT_AMOUNT: float = 100.0
const MAX_AMOUNT: float = 100.0

var operation: String = OPERATION_ADD

func _init(
	p_id: int = 0,
	p_area: Rect2i = Rect2i(0, 0, 1, 1),
	p_intensity: float = DEFAULT_AMOUNT,
	p_cost: float = 0.0,
	p_operation: String = OPERATION_ADD
) -> void:
	_configure_command(p_id, p_area, p_intensity, p_cost)
	operation = p_operation.strip_edges().to_lower()
	parameter = operation
	parameters = {
		"operation": operation,
	}
	validators = [
		"area_in_bounds",
		"target_not_ocean",
		"positive_add_amount",
		"remove_target_fresh_water",
	]
	events_produced = ["water_changed", "sensor_index_invalidated"]
	effect_timing = TIMING_IMMEDIATE

static func add_at(
	p_position: Vector2i,
	p_amount: float = DEFAULT_AMOUNT,
	p_id: int = 0,
	p_cost: float = 0.0
) -> WaterCommand:
	return WaterCommand.new(
		p_id,
		Rect2i(p_position, Vector2i.ONE),
		p_amount,
		p_cost,
		OPERATION_ADD
	)

static func remove_at(
	p_position: Vector2i,
	p_id: int = 0,
	p_cost: float = 0.0
) -> WaterCommand:
	return WaterCommand.new(
		p_id,
		Rect2i(p_position, Vector2i.ONE),
		0.0,
		p_cost,
		OPERATION_REMOVE
	)

func get_kind() -> int:
	return Kind.WATER

func get_command_type() -> String:
	return "water"

func is_supported() -> bool:
	return true

func get_max_intensity() -> float:
	return MAX_AMOUNT

func get_normalized_intensity() -> float:
	if operation == OPERATION_REMOVE:
		return 0.0
	return clampf(intensity, 0.0, MAX_AMOUNT)

func _validate_domain(p_world: Object) -> Array[String]:
	var errors: Array[String] = []
	for method_name: String in [
		"in_bounds",
		"index_at",
		"get_water",
		"get_terrain",
		"set_water_at",
		"remove_water_at",
		"is_ocean_at_position",
		"is_fresh_water_at_position",
	]:
		if not p_world.has_method(method_name):
			errors.append("world_missing_method_" + method_name)

	if operation != OPERATION_ADD and operation != OPERATION_REMOVE:
		errors.append("water_operation_unsupported")
	elif operation == OPERATION_ADD and intensity <= 0.0:
		errors.append("water_amount_not_positive")

	if not errors.is_empty():
		return errors

	for cell: Vector2i in _area_cells():
		var center: Vector2 = Vector2(
			float(cell.x) + 0.5,
			float(cell.y) + 0.5
		)
		var cell_suffix: String = "_%d_%d" % [cell.x, cell.y]
		if bool(p_world.call("is_ocean_at_position", center)):
			errors.append("water_target_is_ocean" + cell_suffix)
			continue
		if (
			operation == OPERATION_REMOVE
			and not bool(p_world.call("is_fresh_water_at_position", center))
		):
			errors.append("water_target_not_fresh" + cell_suffix)
	return errors

func _normalized_parameters() -> Dictionary:
	return {
		"operation": operation,
		"amount": get_normalized_intensity(),
		"requested_amount": intensity,
	}

func _prepare_valid_plan(
	p_context: Variant,
	p_world: Object
) -> Dictionary:
	var operations: Array[Dictionary] = []
	var world_revision: int = 0
	if p_world != null:
		var revision_value: Variant = p_world.get("resource_revision")
		if typeof(revision_value) == TYPE_INT:
			world_revision = int(revision_value)

	for cell: Vector2i in _area_cells():
		var index: int = int(p_world.call("index_at", cell.x, cell.y))
		var water_before: float = float(p_world.call("get_water", index))
		var terrain_before: int = int(p_world.call("get_terrain", index))
		var amount_after: float = get_normalized_intensity()
		var terrain_after: int = (
			WorldGridScript.TerrainType.FRESH_WATER
			if operation == OPERATION_ADD
			else WorldGridScript.TerrainType.GRASS
		)
		operations.append({
			"operation": operation,
			"x": cell.x,
			"y": cell.y,
			"water_before": water_before,
			"water_after_planned": amount_after,
			"terrain_before": terrain_before,
			"terrain_after_planned": terrain_after,
			"amount": amount_after,
		})

	return {
		"valid": true,
		"errors": [],
		"operations": operations,
		"resource_revision_before": world_revision,
		"context_has_creatures": resolve_creatures(p_context) != null,
	}

func _apply_valid_plan(
	p_context: Variant,
	p_plan: Dictionary
) -> GodCommandResultScript:
	var world: Object = resolve_world(p_context)
	if world == null:
		return GodCommandResultScript.new(
			GodCommandResultScript.STATUS_FAILED,
			id,
			get_kind(),
			get_command_type(),
			["world_unavailable_during_apply"],
			[],
			[],
			[],
			{}
		)

	var effects: Array[Dictionary] = []
	var events: Array[Dictionary] = []
	var changed_cells: int = 0
	var operations: Array = p_plan.get("operations", [])
	for raw_operation: Variant in operations:
		if typeof(raw_operation) != TYPE_DICTIONARY:
			return GodCommandResultScript.new(
				GodCommandResultScript.STATUS_FAILED,
				id,
				get_kind(),
				get_command_type(),
				["invalid_prepared_water_operation"],
				[],
				[],
				[],
				{}
			)
		var plan_operation: Dictionary = raw_operation
		var x: int = int(plan_operation.get("x", 0))
		var y: int = int(plan_operation.get("y", 0))
		if not bool(world.call("in_bounds", x, y)):
			return GodCommandResultScript.new(
				GodCommandResultScript.STATUS_FAILED,
				id,
				get_kind(),
				get_command_type(),
				["prepared_cell_out_of_bounds"],
				[],
				[],
				[],
				{}
			)

	for raw_operation: Variant in operations:
		var plan_operation: Dictionary = raw_operation
		var x: int = int(plan_operation.get("x", 0))
		var y: int = int(plan_operation.get("y", 0))
		var amount: float = float(plan_operation.get("amount", 0.0))
		if operation == OPERATION_ADD:
			world.call("set_water_at", x, y, amount)
		else:
			world.call("remove_water_at", x, y)

		var index: int = int(world.call("index_at", x, y))
		var water_before: float = float(plan_operation.get("water_before", 0.0))
		var terrain_before: int = int(plan_operation.get("terrain_before", 0))
		var water_after: float = float(world.call("get_water", index))
		var terrain_after: int = int(world.call("get_terrain", index))
		var changed: bool = (
			not is_equal_approx(water_before, water_after)
			or terrain_before != terrain_after
		)
		if changed:
			changed_cells += 1
			events.append({
				"event": "water_changed",
				"x": x,
				"y": y,
				"operation": operation,
			})
		effects.append({
			"effect": (
				"water_added"
				if operation == OPERATION_ADD
				else "water_removed"
			),
			"x": x,
			"y": y,
			"water_before": water_before,
			"water_after": water_after,
			"water_delta": water_after - water_before,
			"terrain_before": terrain_before,
			"terrain_after": terrain_after,
			"requested_amount": intensity,
			"input_amount": amount,
			"changed": changed,
		})

	var sensor_invalidated: bool = false
	var creatures: Object = resolve_creatures(p_context)
	if creatures != null:
		creatures.call("invalidate_sensor_index")
		sensor_invalidated = true
		events.append({
			"event": "sensor_index_invalidated",
		})

	var revision_before: int = int(p_plan.get("resource_revision_before", 0))
	var revision_after: int = int(world.get("resource_revision"))
	var details: Dictionary = p_plan.get("details", {})
	details = details.duplicate(true)
	details["changed_cells"] = changed_cells
	details["target_cells"] = operations.size()
	details["sensor_invalidated"] = sensor_invalidated
	details["resource_revision_before"] = revision_before
	details["resource_revision_after"] = revision_after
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
