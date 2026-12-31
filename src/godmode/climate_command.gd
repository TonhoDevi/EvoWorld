class_name ClimateCommand
extends "res://src/godmode/god_command.gd"

const OPERATION_RAIN: String = "rain"
const OPERATION_DROUGHT: String = "drought"
const OPERATION_TEMPERATURE: String = "temperature"

func _init(
	p_id: int = 0,
	p_area: Rect2i = Rect2i(0, 0, 1, 1),
	p_intensity: float = 1.0,
	p_cost: float = 0.0,
	p_operation: String = OPERATION_RAIN
) -> void:
	_configure_command(p_id, p_area, p_intensity, p_cost)
	parameter = p_operation.strip_edges().to_lower()
	parameters = {"operation": parameter}
	validators = ["area_in_bounds", "climate_operation_supported"]
	events_produced = ["climate_requested"]
	effect_timing = TIMING_PER_STEP

func get_kind() -> int:
	return Kind.CLIMATE

func get_command_type() -> String:
	return "climate"

func is_supported() -> bool:
	return parameter in [OPERATION_RAIN, OPERATION_DROUGHT]

func _prepare_valid_plan(context: Variant, _world: Object) -> Dictionary:
	if not resolve_day_cycle(context) is DayCycle:
		return {"valid": false, "errors": ["day_cycle_unavailable"]}
	return {"valid": true}

func _apply_valid_plan(context: Variant, plan: Dictionary) -> GodCommandResultScript:
	var cycle := resolve_day_cycle(context) as DayCycle
	if cycle == null:
		return GodCommandResultScript.new(GodCommandResultScript.STATUS_FAILED, id, get_kind(),
			get_command_type(), ["day_cycle_unavailable"])
	var previous: int = cycle.weather
	cycle.set_weather(DayCycle.Weather.RAIN if parameter == OPERATION_RAIN else DayCycle.Weather.DROUGHT)
	cycle.weather_timer = get_normalized_intensity()
	return GodCommandResultScript.new(GodCommandResultScript.STATUS_APPLIED, id, get_kind(),
		get_command_type(), [], [{"weather_before": previous, "weather_after": cycle.weather,
			"duration": cycle.weather_timer}], [{"type": "weather_changed"}],
		_dictionary_array(plan.normalizations), plan.details)

func _validate_domain(_p_world: Object) -> Array[String]:
	if intensity <= 0.0:
		return ["climate_intensity_not_positive"]
	if not parameter in [
		OPERATION_RAIN,
		OPERATION_DROUGHT,
		OPERATION_TEMPERATURE,
	]:
		return ["climate_operation_unsupported"]
	return []

func _normalized_parameters() -> Dictionary:
	return {
		"operation": parameter,
		"intensity": get_normalized_intensity(),
		"requested_intensity": intensity,
	}
