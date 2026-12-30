class_name CatastropheCommand
extends "res://src/godmode/god_command.gd"

const OPERATION_FIRE: String = "fire"
const OPERATION_FLOOD: String = "flood"
const OPERATION_COLD: String = "cold"
const OPERATION_DROUGHT: String = "drought"
const OPERATION_DISEASE: String = "localized_disease"

func _init(
	p_id: int = 0,
	p_area: Rect2i = Rect2i(0, 0, 1, 1),
	p_intensity: float = 1.0,
	p_cost: float = 0.0,
	p_operation: String = OPERATION_FIRE
) -> void:
	_configure_command(p_id, p_area, p_intensity, p_cost)
	parameter = p_operation.strip_edges().to_lower()
	parameters = {"operation": parameter}
	validators = ["area_in_bounds", "catastrophe_operation_supported"]
	events_produced = ["catastrophe_requested"]
	effect_timing = TIMING_PER_STEP

func get_kind() -> int:
	return Kind.CATASTROPHE

func get_command_type() -> String:
	return "catastrophe"

func _validate_domain(_p_world: Object) -> Array[String]:
	if intensity <= 0.0:
		return ["catastrophe_intensity_not_positive"]
	if not parameter in [
		OPERATION_FIRE,
		OPERATION_FLOOD,
		OPERATION_COLD,
		OPERATION_DROUGHT,
		OPERATION_DISEASE,
	]:
		return ["catastrophe_operation_unsupported"]
	return []

func _normalized_parameters() -> Dictionary:
	return {
		"operation": parameter,
		"intensity": get_normalized_intensity(),
		"requested_intensity": intensity,
	}
