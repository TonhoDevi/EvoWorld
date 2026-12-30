class_name FoodCommand
extends "res://src/godmode/god_command.gd"

const OPERATION_ADD: String = "add"
const DEFAULT_AMOUNT: float = 4.0
const MAX_AMOUNT: float = 10.0

func _init(
	p_id: int = 0,
	p_area: Rect2i = Rect2i(0, 0, 1, 1),
	p_intensity: float = DEFAULT_AMOUNT,
	p_cost: float = 0.0
) -> void:
	_configure_command(p_id, p_area, p_intensity, p_cost)
	parameter = OPERATION_ADD
	parameters = {
		"operation": OPERATION_ADD,
	}
	validators = [
		"area_in_bounds",
		"target_not_water",
		"positive_food_amount",
	]
	events_produced = ["food_changed", "sensor_index_invalidated"]
	effect_timing = TIMING_IMMEDIATE

static func add_at(
	p_position: Vector2i,
	p_amount: float = DEFAULT_AMOUNT,
	p_id: int = 0,
	p_cost: float = 0.0
) -> FoodCommand:
	return FoodCommand.new(
		p_id,
		Rect2i(p_position, Vector2i.ONE),
		p_amount,
		p_cost
	)

func get_kind() -> int:
	return Kind.FOOD

func get_command_type() -> String:
	return "food"

func is_supported() -> bool:
	return true

func get_max_intensity() -> float:
	return MAX_AMOUNT

func _validate_domain(p_world: Object) -> Array[String]:
	var errors: Array[String] = []
	for method_name: String in [
		"in_bounds",
		"index_at",
		"get_food",
		"get_capacity",
		"add_food_at",
		"is_ocean_at_position",
		"is_fresh_water_at_position",
	]:
		if not p_world.has_method(method_name):
			errors.append("world_missing_method_" + method_name)

	if intensity <= 0.0:
		errors.append("food_amount_not_positive")
	if not errors.is_empty():
		return errors

	for cell: Vector2i in _area_cells():
		var center: Vector2 = Vector2(
			float(cell.x) + 0.5,
			float(cell.y) + 0.5
		)
		var cell_suffix: String = "_%d_%d" % [cell.x, cell.y]
		if bool(p_world.call("is_ocean_at_position", center)):
			errors.append("food_target_is_ocean" + cell_suffix)
		elif bool(p_world.call("is_fresh_water_at_position", center)):
			errors.append("food_target_is_fresh_water" + cell_suffix)
	return errors

func _normalized_parameters() -> Dictionary:
	return {
		"operation": OPERATION_ADD,
		"amount": get_normalized_intensity(),
		"requested_amount": intensity,
	}

func _prepare_valid_plan(
	p_context: Variant,
	p_world: Object
) -> Dictionary:
	var operations: Array[Dictionary] = []
	var world_revision: int = 0
	var revision_value: Variant = p_world.get("resource_revision")
	if typeof(revision_value) == TYPE_INT:
		world_revision = int(revision_value)
	var amount: float = get_normalized_intensity()

	for cell: Vector2i in _area_cells():
		var index: int = int(p_world.call("index_at", cell.x, cell.y))
		var food_before: float = float(p_world.call("get_food", index))
		var capacity: float = float(p_world.call("get_capacity", index))
		operations.append({
			"operation": OPERATION_ADD,
			"x": cell.x,
			"y": cell.y,
			"food_before": food_before,
			"food_after_planned": clampf(food_before + amount, 0.0, capacity),
			"capacity": capacity,
			"amount": amount,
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

	var operations: Array = p_plan.get("operations", [])
	for raw_operation: Variant in operations:
		if typeof(raw_operation) != TYPE_DICTIONARY:
			return GodCommandResultScript.new(
				GodCommandResultScript.STATUS_FAILED,
				id,
				get_kind(),
				get_command_type(),
				["invalid_prepared_food_operation"],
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

	var effects: Array[Dictionary] = []
	var events: Array[Dictionary] = []
	var changed_cells: int = 0
	for raw_operation: Variant in operations:
		var plan_operation: Dictionary = raw_operation
		var x: int = int(plan_operation.get("x", 0))
		var y: int = int(plan_operation.get("y", 0))
		var amount: float = float(plan_operation.get("amount", 0.0))
		world.call("add_food_at", x, y, amount)

		var index: int = int(world.call("index_at", x, y))
		var food_before: float = float(plan_operation.get("food_before", 0.0))
		var food_after: float = float(world.call("get_food", index))
		var changed: bool = not is_equal_approx(food_before, food_after)
		if changed:
			changed_cells += 1
			events.append({
				"event": "food_changed",
				"x": x,
				"y": y,
				"delta": food_after - food_before,
			})
		effects.append({
			"effect": "food_added",
			"x": x,
			"y": y,
			"food_before": food_before,
			"food_after": food_after,
			"food_delta": food_after - food_before,
			"capacity": float(plan_operation.get("capacity", 0.0)),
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

	var details: Dictionary = p_plan.get("details", {})
	details = details.duplicate(true)
	details["changed_cells"] = changed_cells
	details["target_cells"] = operations.size()
	details["sensor_invalidated"] = sensor_invalidated
	details["resource_revision_before"] = int(
		p_plan.get("resource_revision_before", 0)
	)
	details["resource_revision_after"] = int(world.get("resource_revision"))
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
