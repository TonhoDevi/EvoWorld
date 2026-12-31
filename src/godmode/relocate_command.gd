extends "res://src/godmode/god_command.gd"

const System = preload("res://src/creatures/creature_system.gd")

func _init(command_id: int, member_id: int, target: Vector2i) -> void:
	_configure_command(command_id, Rect2i(target, Vector2i.ONE), 1.0, 0.0)
	parameter = "relocate"
	parameters = {"member_id": member_id}
	events_produced = ["creature_relocated"]

func get_kind() -> int:
	return Kind.RELOCATE

func get_command_type() -> String:
	return "relocate"

func is_supported() -> bool:
	return true

func _prepare_valid_plan(context: Variant, world: Object) -> Dictionary:
	var system := resolve_creatures(context) as System
	if system == null or not world is WorldGrid:
		return {"valid": false, "errors": ["population_unavailable"]}
	if not world.is_walkable_at(area.position.x, area.position.y):
		return {"valid": false, "errors": ["destination_unwalkable"]}
	for member: CreatureState in system.creatures:
		if member.id == parameters.member_id and member.alive:
			return {"valid": true, "operations": [{"id": member.id, "from_x": member.position.x,
				"from_y": member.position.y, "to_x": area.position.x, "to_y": area.position.y}]}
	return {"valid": false, "errors": ["living_member_required"]}

func _apply_valid_plan(context: Variant, plan: Dictionary) -> GodCommandResultScript:
	var system := resolve_creatures(context) as System
	var world := resolve_world(context) as WorldGrid
	if system != null and system.relocate(world, parameters.member_id, area.position):
		return GodCommandResultScript.new(GodCommandResultScript.STATUS_APPLIED, id, get_kind(),
			get_command_type(), [], _dictionary_array(plan.operations), [{"type": "creature_relocated"}])
	return GodCommandResultScript.new(GodCommandResultScript.STATUS_FAILED, id, get_kind(),
		get_command_type(), ["relocation_target_changed"])
