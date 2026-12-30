extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const IsometricWorldViewScript = preload("res://src/rendering/isometric_world_view.gd")

func _initialize() -> void:
	await process_frame

	var world: WorldGridScript = WorldGridScript.new(48, 48, 4242, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(4242, 45, 180)
	creatures.spawn_initial_population(world, 45)

	var view: IsometricWorldViewScript = IsometricWorldViewScript.new()
	root.add_child(view)
	view.set_world(world, creatures)

	await process_frame
	await process_frame

	var camera: Camera3D = view.get_camera()
	if camera == null:
		push_error("Isometric smoke: camera missing")
		quit(1)
		return

	var viewport_center: Vector2 = view.get_viewport().get_visible_rect().get_center()
	var ground: Vector3 = view.screen_to_world_ground(viewport_center)
	var grid: Vector2i = view.world_to_grid(ground)
	print("ISOMETRIC_SMOKE_READY world=%dx%d population=%d ground=%s grid=%s" % [
		world.width,
		world.height,
		creatures.creatures.size(),
		str(ground),
		str(grid),
	])
	quit(0)
