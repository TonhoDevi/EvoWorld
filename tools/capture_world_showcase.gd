extends SceneTree

# Captura real (OpenGL3, sem --headless) da ilha: receitas x vistas x hora x clima.
# Uso:
#   godot --path . --rendering-driver opengl3 --resolution 1600x900 \
#     --script res://tools/capture_world_showcase.gd -- \
#     --recipes=temperate,tropical --views=overview,close --times=day,dusk,night \
#     --weather=clear,rain --tag=after [--seed=4242] [--size=48] [--out=docs/screenshots]

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const World3DScript = preload("res://src/3d/world_3d.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")

const WARMUP_FRAMES: int = 24

var _args: Dictionary = {}

# [daylight, fase 0..1 do dia] para a hora escolhida.
const TIMES: Dictionary = {
	"dawn": [0.5, 0.25],
	"day": [1.0, 0.5],
	"dusk": [0.5, 0.75],
	"night": [0.12, 0.0],
}


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = argument.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "true"
	var recipes: PackedStringArray = String(_args.get("recipes", "temperate")).split(",")
	var views: PackedStringArray = String(_args.get("views", "overview,close")).split(",")
	var times: PackedStringArray = String(_args.get("times", "day")).split(",")
	var weathers: PackedStringArray = String(_args.get("weather", "clear")).split(",")
	var tag: String = String(_args.get("tag", "after"))
	var seed_value: int = int(_args.get("seed", "4242"))
	var world_size: int = int(_args.get("size", "48"))
	var out_dir: String = String(_args.get("out", "docs/screenshots"))
	for recipe: String in recipes:
		var core: SimulationCoreScript = SimulationCoreScript.new(
			seed_value, world_size, world_size, 24, 180, recipe, 180.0, 0
		)
		var camera: Camera3D = Camera3D.new()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.near = 0.1
		camera.far = 500.0
		root.add_child(camera)
		camera.make_current()
		var world_3d: World3DScript = World3DScript.new()
		root.add_child(world_3d)
		world_3d.configure(core.world, core.creatures, seed_value, 2.0, core.life_form)
		world_3d.set_selected_id(-1)
		var triangles: Dictionary = _triangle_counts(world_3d)
		print("triangles %s: %s" % [recipe, triangles])
		for time_name: String in times:
			for weather: String in weathers:
				for view: String in views:
					await _capture(
						core, world_3d, camera, recipe, view, time_name, weather, tag, out_dir
					)
		world_3d.dispose()
		world_3d.free()
		camera.free()
		await process_frame
	quit(0)


func _capture(
	p_core: SimulationCoreScript,
	p_world_3d: World3DScript,
	p_camera: Camera3D,
	p_recipe: String,
	p_view: String,
	p_time: String,
	p_weather: String,
	p_tag: String,
	p_out_dir: String
) -> void:
	var time_data: Array = TIMES.get(p_time, TIMES["day"])
	var rainfall: float = 1.8 if p_weather == "rain" else 1.0
	var world_size: Vector2 = Vector2(float(p_core.world.width), float(p_core.world.height)) * 2.0
	var focus: Vector3 = Vector3(world_size.x * 0.5, 0.0, world_size.y * 0.5)
	var camera_size: float = 76.0
	var offset: Vector3 = Vector3(72.0, 72.0, 72.0)
	match p_view:
		"mid":
			camera_size = 38.0
		"close":
			camera_size = float(_args.get("closesize", "18"))
			var spot: Vector2 = _scenic_spot(p_core.world)
			focus = Vector3(spot.x * 2.0, 0.0, spot.y * 2.0)
		"shore":
			camera_size = float(_args.get("closesize", "18"))
			var shore: Vector2 = _shore_spot(p_core.world)
			focus = Vector3(shore.x * 2.0, 0.0, shore.y * 2.0)
	if _args.has("size_override"):
		camera_size = float(_args["size_override"])
	focus.y = p_world_3d.ground_height(Vector2(focus.x, focus.z) / 2.0)
	p_camera.size = camera_size
	p_camera.global_position = focus + offset
	p_camera.look_at(focus, Vector3.UP)
	for _frame in range(WARMUP_FRAMES):
		_update_sky(p_world_3d, float(time_data[0]), rainfall, float(time_data[1]))
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var path: String = ProjectSettings.globalize_path(
		"res://%s/world-%s-%s-%s-%s-%s.png" % [p_out_dir, p_recipe, p_view, p_time, p_weather, p_tag]
	)
	var error: Error = image.save_png(path)
	print("capture %s (%dx%d) err=%d" % [path, image.get_width(), image.get_height(), error])


func _update_sky(p_world_3d: Node, p_daylight: float, p_rain: float, p_phase: float) -> void:
	# Aceita a assinatura antiga (3 argumentos) e a nova (com fase do dia).
	for method: Dictionary in p_world_3d.get_method_list():
		if method["name"] == "update_sky":
			if (method["args"] as Array).size() >= 4:
				p_world_3d.call("update_sky", p_daylight, p_rain, false, p_phase)
			else:
				p_world_3d.call("update_sky", p_daylight, p_rain, false)
			return


func _scenic_spot(p_world: WorldGridScript) -> Vector2:
	# Ponto de terra com vegetação perto da água e relevo variado.
	var best: Vector2 = Vector2(p_world.width * 0.5, p_world.height * 0.5)
	var best_score: float = -INF
	for y: int in range(6, p_world.height - 6, 2):
		for x: int in range(6, p_world.width - 6, 2):
			if p_world.get_terrain_at(x, y) == WorldGridScript.TerrainType.OCEAN:
				continue
			var water_near: float = 0.0
			var relief: float = 0.0
			var land: float = 0.0
			for oy: int in range(-4, 5):
				for ox: int in range(-4, 5):
					var tx: int = x + ox
					var ty: int = y + oy
					if tx < 0 or ty < 0 or tx >= p_world.width or ty >= p_world.height:
						continue
					if p_world.get_terrain_at(tx, ty) == WorldGridScript.TerrainType.OCEAN:
						water_near += 1.0
					else:
						land += 1.0
					relief += absf(p_world.get_height_at(tx, ty) - p_world.get_height_at(x, y))
			var score: float = land - absf(water_near - 14.0) * 0.5 + relief * 6.0
			score -= Vector2(x - p_world.width * 0.5, y - p_world.height * 0.5).length() * 0.2
			if score > best_score:
				best_score = score
				best = Vector2(x + 0.5, y + 0.5)
	return best


func _shore_spot(p_world: WorldGridScript) -> Vector2:
	var best: Vector2 = Vector2(p_world.width * 0.5, p_world.height * 0.5)
	var best_score: float = -INF
	for y: int in range(6, p_world.height - 6, 2):
		for x: int in range(6, p_world.width - 6, 2):
			var ocean: float = 0.0
			var land: float = 0.0
			for oy: int in range(-3, 4):
				for ox: int in range(-3, 4):
					if p_world.get_terrain_at(x + ox, y + oy) == WorldGridScript.TerrainType.OCEAN:
						ocean += 1.0
					else:
						land += 1.0
			var score: float = -absf(ocean - land) - Vector2(
				x - p_world.width * 0.5, y - p_world.height * 0.5
			).length() * 0.05
			if score > best_score:
				best_score = score
				best = Vector2(x + 0.5, y + 0.5)
	return best


func _triangle_counts(p_world_3d: Node) -> Dictionary:
	var result: Dictionary = {"terrain": 0, "habitats": 0}
	for child: Node in p_world_3d.get_children():
		if child is MeshInstance3D and child.name == "ContinuousEcologicalGrid":
			result["terrain"] = _mesh_triangles((child as MeshInstance3D).mesh)
		elif child is MultiMeshInstance3D and (
			child.name.begins_with("Habitat") or child.name == "RenewableFoodInstances"
		):
			var multimesh: MultiMesh = (child as MultiMeshInstance3D).multimesh
			result["habitats"] += (
				_mesh_triangles(multimesh.mesh) * multimesh.visible_instance_count
				if multimesh.visible_instance_count >= 0
				else _mesh_triangles(multimesh.mesh) * multimesh.instance_count
			)
	return result


func _mesh_triangles(p_mesh: Mesh) -> int:
	var total: int = 0
	if p_mesh == null:
		return 0
	for surface: int in range(p_mesh.get_surface_count()):
		var arrays: Array = p_mesh.surface_get_arrays(surface)
		var indices: Variant = arrays[Mesh.ARRAY_INDEX]
		if indices != null and (indices as PackedInt32Array).size() > 0:
			total += (indices as PackedInt32Array).size() / 3
		else:
			total += (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return total
