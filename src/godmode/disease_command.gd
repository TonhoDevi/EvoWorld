class_name DiseaseCommand
extends "res://src/godmode/god_command.gd"

const OPERATION_INFECT: String = "infect"
const OPERATION_OUTBREAK: String = "outbreak"

func _init(
	p_id: int = 0,
	p_area: Rect2i = Rect2i(0, 0, 1, 1),
	p_intensity: float = 1.0,
	p_cost: float = 0.0,
	p_operation: String = OPERATION_INFECT
) -> void:
	_configure_command(p_id, p_area, p_intensity, p_cost)
	parameter = p_operation.strip_edges().to_lower()
	parameters = {"operation": parameter}
	validators = ["area_in_bounds", "disease_operation_supported"]
	events_produced = ["disease_requested"]
	effect_timing = TIMING_PER_STEP

func get_kind() -> int:
	return Kind.DISEASE

func get_command_type() -> String:
	return "disease"

func _validate_domain(_p_world: Object) -> Array[String]:
	if intensity <= 0.0:
		return ["disease_intensity_not_positive"]
	if not parameter in [OPERATION_INFECT, OPERATION_OUTBREAK]:
		return ["disease_operation_unsupported"]
	return []

func _normalized_parameters() -> Dictionary:
	return {
		"operation": parameter,
		"intensity": get_normalized_intensity(),
		"requested_intensity": intensity,
	}
