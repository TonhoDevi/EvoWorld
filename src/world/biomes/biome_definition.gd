class_name BiomeDefinition
extends RefCounted

var id: int
var key: StringName
var display_name: String
var resource_capacity_multiplier: float
var vegetation_capacity_multiplier: float
var shelter_capacity_multiplier: float

func _init(
	p_id: int = -1,
	p_key: StringName = &"",
	p_display_name: String = "",
	p_resource_capacity_multiplier: float = 1.0,
	p_vegetation_capacity_multiplier: float = 1.0,
	p_shelter_capacity_multiplier: float = 1.0
) -> void:
	id = p_id
	key = p_key
	display_name = p_display_name
	resource_capacity_multiplier = p_resource_capacity_multiplier
	vegetation_capacity_multiplier = p_vegetation_capacity_multiplier
	shelter_capacity_multiplier = p_shelter_capacity_multiplier

func is_valid() -> bool:
	return (
		id >= 0
		and not String(key).is_empty()
		and not display_name.is_empty()
		and is_finite(resource_capacity_multiplier)
		and resource_capacity_multiplier >= 0.0
		and is_finite(vegetation_capacity_multiplier)
		and vegetation_capacity_multiplier >= 0.0
		and is_finite(shelter_capacity_multiplier)
		and shelter_capacity_multiplier >= 0.0
	)
