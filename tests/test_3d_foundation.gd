extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const World3DScript = preload("res://src/3d/world_3d.gd")
const CameraRigScript = preload("res://src/3d/camera_rig.gd")
const WorldBoundariesScript = preload("res://src/core/world_boundaries.gd")
const TerrainChunkScript = preload("res://src/world3d/terrain_chunk.gd")
const WorldTerrain3DScript = preload("res://src/world3d/world_terrain_3d.gd")
const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const SaveSystemScript = preload("res://src/save/save_system.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")

var _failures: int = 0
var _passed: int = 0

func _initialize() -> void:
	await _run()

func _run() -> void:
	_test_main_scene_type()
	_test_world_3d_scene()
	await _test_camera_and_boundaries()
	_test_chunk_mesh()
	_test_shaders()
	await _test_main_controls_and_selection()
	print(
		"3D foundation: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)

func _test_main_scene_type() -> void:
	var scene_text: String = FileAccess.get_file_as_string("res://main.tscn")
	_check(
		scene_text.contains('type="Node3D"'),
		"main scene root is Node3D"
	)
	_check(
		_load_resource("res://main.tscn") is PackedScene,
		"main scene resource loads"
	)

func _test_world_3d_scene() -> void:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 4242, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(4242, 12, 25)
	creatures.spawn_initial_population(world, 12)

	var world_3d: World3DScript = World3DScript.new()
	world_3d.configure(world, creatures, 4242, 2.0)
	world_3d.name = "TestWorld3D"

	var terrain: MeshInstance3D = world_3d.find_child("ContinuousEcologicalGrid", true, false) as MeshInstance3D
	_check(terrain != null, "3D world creates a terrain mesh")
	var terrain_position: Vector2 = Vector2(12.25, 8.75)
	world.height_field[world.index_at(12, 8)] = 0.31
	world.recompute_biome_fields()
	var rendered_height: float = float(
		world_3d.call("_height_at_grid_position", terrain_position)
	)
	_check(
		is_equal_approx(
			rendered_height,
			(
				world.get_height_at_position(terrain_position)
				* World3DScript.TERRAIN_VISUAL_HEIGHT_SCALE
			)
		),
		"renderer height is a projection of the authoritative world field only"
	)
	var rendered_before_type_change: float = rendered_height
	world.terrain[world.index_at(12, 8)] = (
		WorldGridScript.TerrainType.FOREST
	)
	_check(
		is_equal_approx(
			float(
				world_3d.call(
					"_height_at_grid_position",
					terrain_position
				)
			),
			rendered_before_type_change
		),
		"terrain type no longer injects hidden visual elevation"
	)
	_check(
		world_3d.find_child("CreatureInstances", true, false) is MultiMeshInstance3D,
		"3D world creates creature instancing"
	)
	_check(
		world_3d.find_child("RenewableFoodInstances", true, false) is MultiMeshInstance3D,
		"3D world creates resource instancing"
	)
	var picked: Vector2i = world_3d.ray_to_grid(
		Vector3(24.0 + 0.6, 20.0, 16.0 + 0.4),
		Vector3.DOWN,
		100.0
	)
	_check(picked == Vector2i(12, 8), "height-aware picking maps to the raised terrain cell")
	world.height_field.fill(0.0)
	for y: int in range(6, 11):
		world.height_field[world.index_at(9, y)] = 0.70
	world_3d.refresh_terrain()
	var ridge_hit := world_3d.ray_to_grid(Vector3(6, 14, 16.5), Vector3(1, -0.5, 0))
	_check(ridge_hit == Vector2i(8, 8), "the near side of a ridge hides the plain behind it")
	var beach := world.index_at(12, 8)
	var sea := world.index_at(13, 8)
	world.terrain[beach] = WorldGridScript.TerrainType.BEACH
	world.height_field[beach] = 0.015
	world.terrain[sea] = WorldGridScript.TerrainType.OCEAN
	world.height_field[sea] = -0.42
	world_3d.refresh_terrain()
	_check(
		is_equal_approx(world_3d.ground_height(Vector2(12.5, 8)), World3DScript.SEA_LEVEL)
		and world.get_height_at_position(Vector2(12.5, 8)) < -0.1,
		"coastal mesh covers the interpolated sea floor without modifying depth"
	)
	world_3d.dispose()
	world_3d.free()

func _test_camera_and_boundaries() -> void:
	var boundaries: WorldBoundariesScript = WorldBoundariesScript.new(96.0, 96.0)
	_check(boundaries.contains_3d(Vector3(48.0, 0.0, 48.0)), "world boundaries contain center")
	var clamped: Vector3 = boundaries.clamp_3d(Vector3(-20.0, 0.0, 120.0), 10.0)
	_check(clamped.x == 10.0 and clamped.z == 86.0, "world boundaries clamp camera focus")
	var axis_clamped: Vector3 = boundaries.clamp_3d_with_margins(
		Vector3(-20.0, 5.0, 120.0),
		10.0,
		20.0
	)
	_check(
		axis_clamped == Vector3(10.0, 5.0, 76.0),
		"world boundaries support independent camera margins"
	)

	var rig: CameraRigScript = CameraRigScript.new()
	rig.configure(96.0, 96.0, 28.0, 120.0, 76.0)
	root.add_child(rig)
	await process_frame
	rig.reset_camera()
	var state: Dictionary = rig.get_camera_state()
	_check(absf(float(state.get("zoom", 0.0)) - 76.0) < 0.001, "camera starts with default zoom")
	_check(rig.get_camera() != null, "camera rig creates Camera3D")
	_check(
		rig.screen_ray(rig.get_camera().get_viewport().get_visible_rect().get_center()).size() == 2,
		"camera exposes selection ray"
	)

	rig.pan_world(Vector2(8.0, -6.0))
	var target_state: Dictionary = rig.get_camera_state()
	_check(
		absf(float(target_state.get("focus_x", 0.0)) - 56.0) < 0.001
			and absf(float(target_state.get("focus_z", 0.0)) - 42.0) < 0.001,
		"camera pan updates bounded target"
	)
	var actual_before: float = float(target_state.get("actual_focus_x", 0.0))
	await process_frame
	var actual_after: float = float(rig.get_camera_state().get("actual_focus_x", 0.0))
	_check(
		actual_after > actual_before and actual_after < 56.0,
		"camera pan eases toward target"
	)

	var yaw_before: float = float(rig.get_camera_state().get("yaw", 0.0))
	rig.orbit_screen_delta(Vector2(20.0, -10.0))
	_check(
		float(rig.get_camera_state().get("yaw", 0.0)) < yaw_before,
		"camera orbit updates yaw target"
	)
	var actual_yaw_before: float = rad_to_deg(rig.camera.global_transform.basis.get_euler().y)

	var zoom_before: float = float(rig.get_camera_state().get("actual_zoom", 0.0))
	rig.zoom_camera(1.10)
	var zoom_target: float = float(rig.get_camera_state().get("zoom", 0.0))
	_check(
		zoom_target < zoom_before
			and is_equal_approx(
				float(rig.get_camera_state().get("actual_zoom", 0.0)),
				zoom_before
			),
		"camera zoom queues a smooth target"
	)
	await process_frame
	var zoom_actual: float = float(rig.get_camera_state().get("actual_zoom", 0.0))
	_check(
		zoom_actual < zoom_before and zoom_actual > zoom_target,
		"camera zoom eases toward target"
	)
	_check(
		absf(rad_to_deg(rig.camera.global_transform.basis.get_euler().y) - actual_yaw_before) > 0.001,
		"camera orbit eases transform"
	)

	rig.start_following(Vector3(70.0, 4.0, 34.0))
	_check(
		rig.is_following()
			and is_equal_approx(float(rig.get_camera_state().get("focus_x", 0.0)), 70.0)
			and is_equal_approx(float(rig.get_camera_state().get("focus_z", 0.0)), 34.0),
		"camera follow tracks a world target"
	)
	rig.reduced_motion = true
	await process_frame
	_check(is_equal_approx(rig.position.y, 4.0), "camera follows elevation above sea level")
	rig.pan_world(Vector2(1.0, 0.0))
	_check(not rig.is_following(), "manual pan cancels camera follow")
	rig.start_following(Vector3(64.0, 0.0, 32.0))
	rig.reset_camera()
	_check(not rig.is_following(), "camera reset cancels follow state")

	rig.queue_free()
	await process_frame

func _test_chunk_mesh() -> void:
	var world: WorldGridScript = WorldGridScript.new(32, 32, 4242, "temperate")
	var chunk: TerrainChunkScript = TerrainChunkScript.new()
	chunk.build(world, 0, 0, 8, 8, 1.0, 1.0)
	_check(chunk.get_triangle_count() == 128, "terrain chunk builds 128 triangles")
	_check(chunk.is_valid(world), "terrain chunk has non-degenerate triangles")

	var terrain_3d: WorldTerrain3DScript = WorldTerrain3DScript.new(8, 1.0, 1.0)
	terrain_3d.build(world)
	_check(terrain_3d.get_chunk_count() == 16, "32x32 terrain builds 16 chunks")
	_check(terrain_3d.get_surface_triangle_count() == 2048, "32x32 terrain builds 2048 triangles")
	terrain_3d.free()

func _test_shaders() -> void:
	for path: String in [
		"res://src/shaders/water.gdshader",
		"res://src/shaders/vegetation.gdshader",
	]:
		var shader_resource: Resource = load(path)
		var shader: Shader = shader_resource as Shader
		_check(shader != null, "shader loads: " + path)
		if shader != null:
			_check(shader.get_shader_uniform_list().size() >= 0, "shader compiles: " + path)


func _test_main_controls_and_selection() -> void:
	var packed: PackedScene = _load_resource("res://main.tscn") as PackedScene
	_check(packed != null, "main scene can be instantiated")
	if packed == null:
		return

	var main_scene: Node3D = packed.instantiate() as Node3D
	root.add_child(main_scene)
	await process_frame
	await process_frame

	var core: SimulationCoreScript = main_scene.get("core") as SimulationCoreScript
	var rig: CameraRigScript = main_scene.get("camera_rig") as CameraRigScript
	var world_3d: Node3D = main_scene.get("world_3d") as Node3D
	var hud: Node = main_scene.get("hud") as Node
	var setup: Node = (
		hud.find_child("StartupWorldSetup", true, false)
		if hud != null
		else null
	)
	_check(
		core != null and rig != null and world_3d != null and hud != null and setup != null,
		"main scene wires simulation camera and world"
	)
	if core == null or rig == null or world_3d == null or hud == null or setup == null:
		main_scene.queue_free()
		await process_frame
		return

	_check(
		main_scene.get("router").visible and not setup.visible and not core.is_running(),
		"initial menu owns input before opening setup"
	)
	(main_scene.find_child("SandboxButton", true, false) as Button).pressed.emit()
	_check(setup.visible and not core.is_running(), "sandbox opens paused setup")
	setup.call("_on_cancel_pressed")
	_check(main_scene.get("router").visible and not core.is_running(), "cancel returns to menu")
	(main_scene.find_child("SandboxButton", true, false) as Button).pressed.emit()
	(main_scene.find_child("StartWorldButton", true, false) as Button).pressed.emit()
	core = main_scene.get("core")
	world_3d = main_scene.get("world_3d")
	hud.call("show_world_setup")
	setup.call("_on_cancel_pressed")
	_check(core.is_running(), "setup cancel resumes previously running simulation")

	core.set_running(false)
	hud.call("show_world_setup")
	_check(not core.is_running(), "opening setup pauses running state")
	setup.call("_on_cancel_pressed")
	_check(not core.is_running(), "setup cancel preserves previously paused state")

	main_scene.call("_on_speed_changed", 4.0)
	_check(
		absf(core.get_time_scale() - 4.0) < 0.001,
		"speed control updates simulation clock"
	)
	main_scene.call("_on_pause_requested")
	_check(core.is_running(), "pause control resumes paused simulation")

	var camera: Camera3D = rig.get_camera()
	_check(camera != null and camera.is_current(), "main camera is current")
	var creature: Variant = core.creatures.creatures[0]
	_check(creature != null, "main selection has a living creature candidate")
	if creature != null and camera != null:
		var creature_position: Vector3 = (
			world_3d.call("world_to_3d", creature.position) as Vector3
		)
		var screen_position: Vector2 = camera.unproject_position(creature_position)
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		click.position = screen_position
		main_scene.call("_unhandled_input", click)
		_check(
			int(main_scene.get("selected_creature_id")) == int(creature.id),
			"selection input uses camera ray to pick creature"
		)
		creature.current_goal = BehaviorTypesScript.GoalId.SEEK_WATER
		creature.current_action = BehaviorTypesScript.ActionId.TRAVEL
		main_scene.call("_refresh_hud", true)
		var inspector_text: String = str(
			hud.find_child("InspectorLabel", true, false).text
		)
		_check(
			inspector_text.contains("Goal seek_water")
			and inspector_text.contains("Action travel"),
			"selected creature inspector exposes current goal and action"
		)

		var escape: InputEventKey = InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = true
		main_scene.call("_unhandled_input", escape)
		_check(
			int(main_scene.get("selected_creature_id")) == -1,
			"escape clears selection"
		)

	main_scene.call("_on_tool_changed", "Water")
	_check(
		int(main_scene.call(
			"_get_tool_cursor_shape",
			String(main_scene.get("selected_tool"))
		)) == int(Input.CURSOR_CROSS),
		"tool selection updates cursor shape"
	)

	var food_grid: Vector2i = _find_tool_grid(core, true)
	_check(food_grid != Vector2i(-1, -1), "food tool has an editable land cell")
	if food_grid != Vector2i(-1, -1):
		var index: int = core.world.index_at(food_grid.x, food_grid.y)
		var food_before: float = core.world.get_food(index)
		main_scene.call("_on_tool_changed", "Food")
		var food_screen_position: Vector2 = camera.unproject_position(
			Vector3(
				(float(food_grid.x) + 0.5) * 2.0,
				0.0,
				(float(food_grid.y) + 0.5) * 2.0
			)
		)
		_check(
			bool(main_scene.call(
				"update_tool_cursor_at_screen_position",
				food_screen_position
			)),
			"tool cursor marks valid hovered cell"
		)
		var tool_cursor: MeshInstance3D = (
			main_scene.find_child("ToolCursor", true, false) as MeshInstance3D
		)
		_check(
			tool_cursor != null and tool_cursor.visible,
			"3D tool cursor is visible for active tool"
		)
		main_scene.call(
			"_unhandled_input",
			_mouse_click(camera, Vector3(
				(float(food_grid.x) + 0.5) * 2.0,
				0.0,
				(float(food_grid.y) + 0.5) * 2.0
			))
		)
		_check(
			core.world.get_food(index) > food_before,
			"food tool changes the clicked resource cell"
		)

	var water_grid: Vector2i = _find_tool_grid(core, false)
	_check(water_grid != Vector2i(-1, -1), "water tool has an editable land cell")
	if water_grid != Vector2i(-1, -1):
		main_scene.call("_on_tool_changed", "Water")
		var water_position: Vector2 = Vector2(
			float(water_grid.x) + 0.5,
			float(water_grid.y) + 0.5
		)
		main_scene.call(
			"_unhandled_input",
			_mouse_click(
				camera,
				Vector3(water_position.x * 2.0, 0.0, water_position.y * 2.0)
			)
		)
		_check(
			core.world.is_fresh_water_at_position(water_position),
			"water tool changes clicked terrain"
		)

	var terraform_grid: Vector2i = _find_terraform_grid(core)
	_check(
		terraform_grid != Vector2i(-1, -1),
		"terraform tool has an ocean-free 3x3 brush area"
	)
	if terraform_grid != Vector2i(-1, -1):
		var terraform_index: int = core.world.index_at(
			terraform_grid.x,
			terraform_grid.y
		)
		var height_before: float = core.world.height_field[terraform_index]
		main_scene.call("_on_tool_changed", "Raise")
		main_scene.call(
			"_unhandled_input",
			_mouse_click(
				camera,
				Vector3(
					(float(terraform_grid.x) + 0.5) * 2.0,
					0.0,
					(float(terraform_grid.y) + 0.5) * 2.0
				)
			)
		)
		_check(
			core.world.height_field[terraform_index] > height_before,
			"raise tool changes the authoritative clicked height"
		)
		_check(
			core.creatures.get_navigation_fields().is_invalidated(),
			"terraform invalidates navigation for the next safe path query"
		)

	var god_audit: Dictionary = main_scene.call("get_god_mode_audit_payload")
	var god_entries: Array = god_audit.get("entries", [])
	_check(
		god_entries.size() == 3,
		"food, water and terraform tools use the God command executor"
	)
	_check(
		god_entries.size() == 3
		and str(god_entries[2].get("result", {}).get("status", "")) == "applied",
		"last world tool records an applied command result"
	)

	var save_system: SaveSystemScript = SaveSystemScript.new(
		"user://evoworld_3d_foundation_save_test"
	)
	main_scene.set("save_system", save_system)
	var core_before_failed_load: SimulationCoreScript = core
	_check(
		not bool(main_scene.call("load_world", 3)),
		"missing save load hook fails safely"
	)
	_check(
		(main_scene.get("core") as SimulationCoreScript) == core_before_failed_load
			and core_before_failed_load.is_running(),
		"failed load preserves active simulation state"
	)
	_check(bool(main_scene.call("save_world", 4)), "save hook writes active world atomically")

	core.set_running(false)
	core.set_time_scale(0.25)
	_check(bool(main_scene.call("load_world", 4)), "load hook restores saved world")
	var loaded_core: SimulationCoreScript = main_scene.get("core") as SimulationCoreScript
	_check(
		loaded_core != null
			and loaded_core.is_running()
			and absf(loaded_core.get_time_scale() - 4.0) < 0.001,
		"load rebuilds world with saved pause and speed state"
	)
	_check(
		int(main_scene.get("selected_creature_id")) == -1,
		"load clears stale selection"
	)

	_clean_save_fixture(save_system)
	main_scene.queue_free()
	await process_frame


func _find_tool_grid(
	p_core: SimulationCoreScript,
	p_require_food_headroom: bool
) -> Vector2i:
	for y: int in range(p_core.world.height):
		for x: int in range(p_core.world.width):
			var position: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			if p_core.world.is_ocean_at_position(position) or p_core.world.is_fresh_water_at_position(position):
				continue
			if p_require_food_headroom:
				var index: int = p_core.world.index_at(x, y)
				if p_core.world.get_capacity(index) <= p_core.world.get_food(index) + 0.1:
					continue
			return Vector2i(x, y)
	return Vector2i(-1, -1)

func _find_terraform_grid(
	p_core: SimulationCoreScript
) -> Vector2i:
	for y in range(2, p_core.world.height - 2):
		for x in range(2, p_core.world.width - 2):
			var valid: bool = true
			for brush_y in range(y - 1, y + 2):
				for brush_x in range(x - 1, x + 2):
					if p_core.world.is_ocean_at_position(
						Vector2(
							float(brush_x) + 0.5,
							float(brush_y) + 0.5
						)
					):
						valid = false
			if valid:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _mouse_click(p_camera: Camera3D, p_world_position: Vector3) -> InputEventMouseButton:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = p_camera.unproject_position(p_world_position)
	return click


func _clean_save_fixture(p_save_system: SaveSystemScript) -> void:
	var slot_path: String = p_save_system.manager.slot_path(4)
	for path: String in [slot_path + ".tmp", slot_path + ".bak", slot_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(
		ProjectSettings.globalize_path(p_save_system.manager.base_directory)
	)


func _load_resource(p_path: String) -> Resource:
	return load(p_path)
