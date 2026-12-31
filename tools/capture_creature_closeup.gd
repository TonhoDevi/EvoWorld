extends SceneTree

# Captura real (OpenGL3, sem --headless) do close-up da criatura selecionada.
# Uso:
#   godot --path . --rendering-driver opengl3 --resolution 1280x720 \
#     --script res://tools/capture_creature_closeup.gd -- \
#     --prefix=creatures-closeup --forms=mammal,reptile,bird [--angle=portrait|iso|side] \
#     [--state=idle|walk|eat|drink|rest|observe|hot|cold] [--size=3.4] [--variant=0]

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const PhenotypeScript = preload("res://src/evolution/phenotype/phenotype.gd")
const World3DScript = preload("res://src/3d/world_3d.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")

const WARMUP_FRAMES: int = 90

var _args: Dictionary = {}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	var forms: PackedStringArray = String(
		_args.get("forms", "mammal,reptile,bird")
	).split(",")
	var prefix: String = String(_args.get("prefix", "creatures-closeup"))
	var angle: String = String(_args.get("angle", "portrait"))
	var state: String = String(_args.get("state", "idle"))
	var variant: int = int(_args.get("variant", "0"))
	var size: float = float(_args.get("size", "3.4"))
	for form: String in forms:
		await _capture_form(form, prefix, angle, state, variant, size)
	quit(0)


func _capture_form(
	p_form: String,
	p_prefix: String,
	p_angle: String,
	p_state: String,
	p_variant: int,
	p_size: float
) -> void:
	var life_form: int = LifeFormScript.normalize(p_form)
	var world: WorldGridScript = WorldGridScript.new(24, 24, 4242, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(4242, 0, 2)
	var spot: Vector2 = _flat_land_spot(world)
	var creature: CreatureStateScript = _new_creature(1, spot, p_variant)
	_apply_state(creature, p_state)
	creatures.creatures.append(creature)

	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = p_size
	camera.near = 0.1
	camera.far = 400.0
	root.add_child(camera)
	camera.make_current()

	var world_3d: World3DScript = World3DScript.new()
	root.add_child(world_3d)
	world_3d.configure(world, creatures, 4242, 2.0, life_form)
	world_3d.set_selected_id(creature.id)
	var marker: Node = world_3d.find_child("SelectedCreatureMarker", true, false)
	if marker != null and not _args.has("marker"):
		marker.set("visible", false)
	if not _args.has("habitats"):
		for child: Node in world_3d.get_children():
			if child.name.begins_with("Habitat") or child.name == "RenewableFoodInstances":
				child.set("visible", false)

	var focus: Vector3 = Vector3(spot.x * 2.0, 0.0, spot.y * 2.0)
	for _frame in range(WARMUP_FRAMES):
		world_3d.advance_creature_visuals(1.0 / 60.0)
		world_3d.update_creatures()
		focus = world_3d.get_creature_visual_world_position(creature.id)
		_place_camera(camera, focus + Vector3(0.0, 0.55, 0.0), p_angle)
		await process_frame
	await RenderingServer.frame_post_draw

	var image: Image = root.get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(
		"res://docs/screenshots/%s-%s.png" % [p_prefix, p_form]
	)
	var error: Error = image.save_png(path)
	print(
		"capture %s -> %s (%dx%d) err=%d detailed=%s"
		% [
			p_form,
			path,
			image.get_width(),
			image.get_height(),
			error,
			world_3d.get_detailed_creature_ids(),
		]
	)
	world_3d.dispose()
	world_3d.free()
	camera.free()
	await process_frame


func _place_camera(p_camera: Camera3D, p_focus: Vector3, p_angle: String) -> void:
	var yaw: float = deg_to_rad(38.0)
	var pitch: float = deg_to_rad(20.0)
	match p_angle:
		"iso":
			yaw = deg_to_rad(45.0)
			pitch = deg_to_rad(35.26)
		"side":
			yaw = deg_to_rad(90.0)
			pitch = deg_to_rad(8.0)
		"front":
			yaw = deg_to_rad(8.0)
			pitch = deg_to_rad(10.0)
		"top":
			yaw = deg_to_rad(20.0)
			pitch = deg_to_rad(70.0)
		"rear":
			yaw = deg_to_rad(160.0)
			pitch = deg_to_rad(22.0)
	var direction: Vector3 = Vector3(
		sin(yaw) * cos(pitch),
		sin(pitch),
		cos(yaw) * cos(pitch)
	)
	p_camera.global_position = p_focus + direction * 60.0
	p_camera.look_at(p_focus, Vector3.UP)


func _flat_land_spot(p_world: WorldGridScript) -> Vector2:
	var best: Vector2 = Vector2(12.5, 12.5)
	var best_score: float = INF
	for y: int in range(3, p_world.height - 3):
		for x: int in range(3, p_world.width - 3):
			if p_world.get_terrain_at(x, y) != WorldGridScript.TerrainType.GRASS:
				continue
			var spread: float = 0.0
			var center_height: float = p_world.get_height_at(x, y)
			var all_land: bool = true
			for oy: int in range(-1, 2):
				for ox: int in range(-1, 2):
					if p_world.get_terrain_at(x + ox, y + oy) == WorldGridScript.TerrainType.OCEAN:
						all_land = false
					spread += absf(p_world.get_height_at(x + ox, y + oy) - center_height)
			if not all_land:
				continue
			spread += Vector2(x - 12.0, y - 12.0).length() * 0.004
			if spread < best_score:
				best_score = spread
				best = Vector2(x + 0.5, y + 0.5)
	return best


func _new_creature(p_id: int, p_position: Vector2, p_variant: int) -> CreatureStateScript:
	var genome: GenomeScript = GenomeScript.new(null, false)
	genome.sex = 0.0
	genome.speed = 1.0
	genome.perception = 1.1
	var data: Dictionary = {
		"body_size": 1.0,
		"hue": 0.08,
		"markings": 0.62,
		"leg_ratio": 1.0,
		"tail": 0.55,
		"ear": 0.62,
		"horn": 0.30,
		"coat": 0.55,
		"skull": 0.50,
		"thermal_adaptation": 0.0,
		"fat_reserve": 0.35,
	}
	if p_variant == 1:
		data = {
			"body_size": 1.2,
			"hue": 0.58,
			"markings": 0.20,
			"leg_ratio": 1.35,
			"tail": 0.20,
			"ear": 0.25,
			"horn": 0.75,
			"coat": 0.20,
			"skull": 0.85,
			"thermal_adaptation": 0.7,
			"fat_reserve": 0.12,
		}
		genome.sex = 1.0
	genome.phenotype = PhenotypeScript.new(data)
	var creature: CreatureStateScript = CreatureStateScript.new(
		p_id,
		p_position,
		genome,
		0
	)
	return creature


func _apply_state(p_creature: CreatureStateScript, p_state: String) -> void:
	match p_state:
		"walk":
			p_creature.current_action = BehaviorTypesScript.ActionId.EXPLORE
			p_creature.last_movement = Vector2(0.0, 0.8)
		"eat":
			p_creature.current_action = BehaviorTypesScript.ActionId.CONSUME
			p_creature.current_goal = BehaviorTypesScript.GoalId.SEEK_FOOD
		"drink":
			p_creature.current_action = BehaviorTypesScript.ActionId.CONSUME
			p_creature.current_goal = BehaviorTypesScript.GoalId.SEEK_WATER
		"rest":
			p_creature.current_action = BehaviorTypesScript.ActionId.REST
		"observe":
			p_creature.current_action = BehaviorTypesScript.ActionId.EXPLORE
		"hot":
			p_creature.body_temperature = 36.0
		"cold":
			p_creature.body_temperature = 8.0
		_:
			pass
