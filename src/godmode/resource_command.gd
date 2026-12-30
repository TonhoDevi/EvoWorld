class_name ResourceCommand
extends "res://src/godmode/god_command.gd"

const OPERATION_PLANT: String = "plant"
const OPERATION_FERTILITY: String = "fertility"

func _init(
	p_id: int = 0,
	p_area: Rect2i = Rect2i(0, 0, 1, 1),
	p_intensity: float = 1.0,
	p_cost: float = 0.0,
	p_operation: String = OPERATION_FERTILITY
) -> void:
	_configure_command(p_id, p_area, p_intensity, p_cost)
	parameter = p_operation.strip_edges().to_lower()
	parameters = {"operation": parameter}
	validators = ["area_in_bounds", "resource_operation_supported"]
	events_produced = ["resource_intervention_requested"]
	effect_timing = TIMING_IMMEDIATE

func get_kind() -> int:
	return Kind.RESOURCE

func get_command_type() -> String:
	return "resource"

func _validate_domain(_p_world: Object) -> Array[String]:
	if intensity <= 0.0:
		return ["resource_intensity_not_positive"]
	if not parameter in [OPERATION_PLANT, OPERATION_FERTILITY]:
		return ["resource_operation_unsupported"]
	return []

func _normalized_parameters() -> Dictionary:
	return {
		"operation": parameter,
		"intensity": get_normalized_intensity(),
		"requested_intensity": intensity,
	}
