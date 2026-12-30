class_name MutationCommand
extends "res://src/godmode/god_command.gd"

const OPERATION_MUTATE: String = "mutate"
const OPERATION_MORPHOLOGY: String = "morphology"
const OPERATION_BEHAVIOR: String = "behavior"

func _init(
	p_id: int = 0,
	p_area: Rect2i = Rect2i(0, 0, 1, 1),
	p_intensity: float = 1.0,
	p_cost: float = 0.0,
	p_operation: String = OPERATION_MUTATE
) -> void:
	_configure_command(p_id, p_area, p_intensity, p_cost)
	parameter = p_operation.strip_edges().to_lower()
	parameters = {"operation": parameter}
	validators = ["area_in_bounds", "mutation_operation_supported"]
	events_produced = ["mutation_requested"]
	effect_timing = TIMING_IMMEDIATE

func get_kind() -> int:
	return Kind.MUTATION

func get_command_type() -> String:
	return "mutation"

func _validate_domain(_p_world: Object) -> Array[String]:
	if intensity <= 0.0:
		return ["mutation_intensity_not_positive"]
	if not parameter in [
		OPERATION_MUTATE,
		OPERATION_MORPHOLOGY,
		OPERATION_BEHAVIOR,
	]:
		return ["mutation_operation_unsupported"]
	return []

func _normalized_parameters() -> Dictionary:
	return {
		"operation": parameter,
		"intensity": get_normalized_intensity(),
		"requested_intensity": intensity,
	}
