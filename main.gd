extends Node3D

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const World3DScript = preload("res://src/3d/world_3d.gd")
const CameraRig3DScript = preload("res://src/3d/camera_rig.gd")
const WorldBoundariesScript = preload("res://src/core/world_boundaries.gd")
const HUDScript = preload("res://src/ui/hud.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const SaveSystemScript = preload("res://src/save/save_system.gd")
const GodCommandExecutorScript = preload("res://src/godmode/god_command_executor.gd")
const GodCommandScript = preload("res://src/godmode/god_command.gd")
const GodCommandResultScript = preload("res://src/godmode/god_command_result.gd")
const WaterCommandScript = preload("res://src/godmode/water_command.gd")
const FoodCommandScript = preload("res://src/godmode/food_command.gd")
const TerraformCommandScript = preload("res://src/godmode/terraform_command.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")

const DEFAULT_SAVE_SLOT: int = 1
const SELECTION_RAY_RADIUS: float = 0.68
const SUPPORTED_TOOLS: Array[String] = [
	"Select",
	"Water",
	"Food",
	"Raise",
	"Lower",
	"Flatten",
]
const TOOL_CURSOR_Y_OFFSET: float = 0.06
const CURSOR_HOVER_REFRESH_SECONDS: float = 0.25
const HUD_UPDATE_INTERVAL_SECONDS: float = 0.50
const ORBIT_CLICK_DRAG_THRESHOLD_SQUARED: float = 16.0
const TERRAFORM_BRUSH_RADIUS: int = 1
const TERRAFORM_BRUSH_INTENSITY: float = 0.12

var core: SimulationCoreScript = null
var world_3d: World3DScript = null
var camera_rig: CameraRig3DScript = null
var world_boundaries: WorldBoundariesScript = null
var hud: HUDScript = null
var save_system: SaveSystemScript = null
var selected_creature_id: int = -1
var selected_tool: String = "Select"
var _hud_update_timer: float = 0.0
var _setup_open: bool = false
var _running_before_setup: bool = true
var _save_load_busy: bool = false
var _tool_cursor: MeshInstance3D = null
var _tool_cursor_material: StandardMaterial3D = null
var _cursor_hover_timer: float = 0.0
var _cursor_hover_position: Vector2 = Vector2(INF, INF)
var _cursor_hover_dirty: bool = true
var _last_cursor_shape: int = Input.CURSOR_ARROW
var _right_button_pressed: bool = false
var _right_dragged: bool = false
var _right_press_position: Vector2 = Vector2.ZERO
var _god_command_executor: GodCommandExecutorScript = null
var _last_god_command_result: GodCommandResultScript = null
var _next_god_command_id: int = 1
var _neural_lab_open: bool = false
var _running_before_neural_lab: bool = false


func _ready() -> void:
	save_system = SaveSystemScript.new()
	_god_command_executor = GodCommandExecutorScript.new()
	_create_world(4242, 45, 48, 48, "temperate")
	_create_tool_cursor()

	hud = HUDScript.new()
	hud.pause_requested.connect(_on_pause_requested)
	hud.speed_changed.connect(_on_speed_changed)
	hud.tool_changed.connect(_on_tool_changed)
	hud.world_setup_requested.connect(_on_world_setup_requested)
	hud.setup_cancelled.connect(_on_setup_cancelled)
	hud.world_setup_opened.connect(_on_world_setup_opened)
	hud.world_setup_closed.connect(_on_world_setup_closed)
	hud.neural_lab_requested.connect(_on_neural_lab_requested)
	hud.neural_lab_opened.connect(_on_neural_lab_opened)
	hud.neural_lab_closed.connect(_on_neural_lab_closed)
	_connect_optional_save_signals()
	add_child(hud)
	_refresh_hud(true)
	_apply_tool_cursor()

	print("EvoWorld 3D foundation ready")
	print("EvoWorld HUD ready")
	print("Camera state: " + str(camera_rig.get_camera_state()))

func start_world(
	p_seed: int,
	p_population: int,
	p_width: int,
	p_height: int,
	p_preset: String
) -> void:
	_setup_open = false
	_create_world(
		p_seed,
		p_population,
		p_width,
		p_height,
		p_preset
	)
	core.set_running(true)
	_running_before_setup = true
	_refresh_hud(true)

func get_population_snapshot() -> Dictionary:
	if core == null:
		return {}
	return core.get_population_snapshot()

func _create_world(
	p_seed: int,
	p_population: int,
	p_width: int,
	p_height: int,
	p_preset: String
) -> void:
	var new_core: SimulationCoreScript = SimulationCoreScript.new(
		p_seed,
		p_width,
		p_height,
		p_population,
		maxi(p_population, 180),
		p_preset,
		180.0
	)
	new_core.creatures.spawn_initial_population(new_core.world, p_population)
	_install_core(new_core)


func _install_core(p_core: SimulationCoreScript) -> void:
	if p_core == null:
		return
	if hud != null and hud.is_neural_lab_open():
		hud.close_neural_lab()

	if world_3d != null:
		world_3d.dispose()
		world_3d.queue_free()

	core = p_core
	_god_command_executor = GodCommandExecutorScript.new()
	_last_god_command_result = null
	_next_god_command_id = 1
	clear_selection(false)

	var world_width: float = float(core.world.width) * 2.0
	var world_depth: float = float(core.world.height) * 2.0
	world_boundaries = WorldBoundariesScript.new(world_width, world_depth)

	world_3d = World3DScript.new()
	world_3d.configure(core.world, core.creatures, core.seed, 2.0)
	add_child(world_3d)

	if camera_rig == null:
		camera_rig = CameraRig3DScript.new()
		add_child(camera_rig)
	camera_rig.configure(world_width, world_depth, 28.0, 120.0, 76.0)
	camera_rig.reset_camera()
	world_3d.set_selected_id(-1)
	_hud_update_timer = 0.0
	_cursor_hover_dirty = true


func _physics_process(delta: float) -> void:
	if core != null and not _setup_open and not _neural_lab_open:
		core.advance(delta)

func _process(delta: float) -> void:
	_update_follow_camera()
	_refresh_world_cursor(delta)
	_hud_update_timer -= delta
	if _hud_update_timer <= 0.0:
		_hud_update_timer = HUD_UPDATE_INTERVAL_SECONDS
		_refresh_hud(false)


func _on_pause_requested() -> void:
	if core == null or _setup_open or _neural_lab_open:
		return
	core.set_running(not core.is_running())
	_refresh_hud(true)


func _on_speed_changed(p_time_scale: float) -> void:
	if core == null or _setup_open or _neural_lab_open:
		return
	core.set_time_scale(clampf(p_time_scale, 0.25, 4.0))
	_refresh_hud(true)

func _on_tool_changed(p_tool_name: String) -> void:
	selected_tool = p_tool_name if p_tool_name in SUPPORTED_TOOLS else "Select"
	if selected_tool != "Select":
		clear_selection(false)
	_apply_tool_cursor()
	_refresh_hud(true)

func _on_world_setup_requested(
	p_seed: int,
	p_population: int,
	p_width: int,
	p_height: int,
	p_preset: String
) -> void:
	start_world(p_seed, p_population, p_width, p_height, p_preset)

func _on_setup_cancelled() -> void:
	_setup_open = false
	if core != null:
		core.set_running(_running_before_setup)
	_refresh_hud(true)

func _on_world_setup_opened() -> void:
	if core == null:
		return
	if not _setup_open:
		_running_before_setup = core.is_running()
	_setup_open = true
	core.set_running(false)
	_refresh_hud(true)

func _on_world_setup_closed() -> void:
	_setup_open = false
	if core != null:
		core.set_running(_running_before_setup)
	_refresh_hud(true)

func open_neural_lab_for_selected() -> bool:
	var selected: CreatureStateScript = _get_selected_creature()
	if (
		selected == null
		or core == null
		or hud == null
		or _setup_open
		or _save_load_busy
		or _neural_lab_open
	):
		return false
	return hud.open_neural_lab(
		selected,
		core.creatures.build_decision_trace(selected)
	)

func close_neural_lab() -> void:
	if hud != null:
		hud.close_neural_lab()

func _on_neural_lab_requested() -> void:
	open_neural_lab_for_selected()

func _on_neural_lab_opened() -> void:
	if core == null:
		return
	_running_before_neural_lab = core.is_running()
	_neural_lab_open = true
	core.set_running(false)
	_refresh_hud(true)

func _on_neural_lab_closed() -> void:
	_neural_lab_open = false
	if core != null and not _setup_open:
		core.set_running(_running_before_neural_lab)
	_refresh_hud(true)

func _refresh_hud(_p_force: bool) -> void:
	if core == null or hud == null:
		return
	hud.set_compact_mode(core.creatures.get_population() >= 500)
	hud.set_active_tool(selected_tool)
	hud.update_status(core.get_population_snapshot(), core.is_running(), core.get_time_scale())
	_update_inspector()

func _update_inspector() -> void:
	if core == null or hud == null:
		return
	var selected: CreatureStateScript = _get_selected_creature()
	if selected == null:
		if selected_creature_id >= 0:
			selected_creature_id = -1
			if camera_rig != null:
				camera_rig.stop_following()
			if world_3d != null:
				world_3d.set_selected_id(-1)
		hud.update_inspector("No creature selected")
		hud.update_brain(null)
		return

	hud.update_inspector(
		"ID " + str(selected.id)
		+ " | Gen " + str(selected.generation) + "\n"
		+ "Goal " + String(
			BehaviorTypesScript.goal_name(selected.current_goal)
		)
		+ " | Action " + String(
			BehaviorTypesScript.action_name(selected.current_action)
		) + "\n"
		+ "Life " + core.creatures.get_life_stage(selected)
		+ " | Age " + str(snapped(selected.age, 0.1)) + "\n"
		+ "Energy " + str(snapped(selected.energy, 0.1))
		+ " | Hunger " + str(snapped(selected.hunger, 0.1)) + "\n"
		+ "Thirst " + str(snapped(selected.thirst, 0.1))
		+ " | Tired " + str(snapped(selected.tiredness, 0.1)) + "\n"
		+ "Mood " + str(snapped(selected.mood, 0.01))
		+ " | Anxiety " + str(snapped(selected.anxiety, 0.01)) + "\n"
		+ "Disease " + str(snapped(selected.disease_remaining, 0.1))
		+ " | Shelter " + str(snapped(selected.shelter, 0.01)) + "\n"
		+ "Sex " + ("F" if selected.genome.sex < 0.5 else "M")
		+ " | Resistance " + str(snapped(selected.genome.disease_resistance, 0.01))
	)
	hud.update_brain(selected)

func _get_selected_creature() -> CreatureStateScript:
	if selected_creature_id < 0 or core == null:
		return null
	for creature: CreatureStateScript in core.creatures.creatures:
		if creature.id == selected_creature_id and creature.alive:
			return creature
	return null


func _unhandled_input(event: InputEvent) -> void:
	if _setup_open or _save_load_busy or _neural_lab_open:
		return

	if event is InputEventKey and event.pressed:
		var is_repeatable_pan: bool = (
			not event.ctrl_pressed
			and not event.alt_pressed
			and not event.meta_pressed
			and _is_pan_key(event.keycode)
		)
		if event.is_echo() and not is_repeatable_pan:
			return
		var handled: bool = true
		if event.ctrl_pressed and event.keycode == KEY_S:
			_on_save_requested(DEFAULT_SAVE_SLOT)
		elif event.ctrl_pressed and event.keycode == KEY_L:
			_on_load_requested(DEFAULT_SAVE_SLOT)
		else:
			match event.keycode:
				KEY_SPACE:
					_on_pause_requested()
				KEY_1:
					_on_speed_changed(0.25)
				KEY_2:
					_on_speed_changed(1.0)
				KEY_3:
					_on_speed_changed(4.0)
				KEY_F5:
					_on_save_requested(DEFAULT_SAVE_SLOT)
				KEY_F9:
					_on_load_requested(DEFAULT_SAVE_SLOT)
				KEY_ESCAPE:
					clear_selection()
				KEY_R, KEY_HOME:
					if camera_rig != null:
						camera_rig.reset_camera()
				KEY_A, KEY_LEFT:
					if camera_rig != null:
						camera_rig.pan_world(Vector2(-4.0, 0.0))
				KEY_D, KEY_RIGHT:
					if camera_rig != null:
						camera_rig.pan_world(Vector2(4.0, 0.0))
				KEY_W, KEY_UP:
					if camera_rig != null:
						camera_rig.pan_world(Vector2(0.0, -4.0))
				KEY_S, KEY_DOWN:
					if camera_rig != null:
						camera_rig.pan_world(Vector2(0.0, 4.0))
				_:
					handled = false
		if handled:
			_cursor_hover_dirty = true
			get_viewport().set_input_as_handled()

	if event is InputEventMouseMotion:
		_cursor_hover_dirty = true
		if camera_rig == null:
			return
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			camera_rig.pan_screen_delta(event.relative)
			get_viewport().set_input_as_handled()
		elif _right_button_pressed and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			if event.position.distance_squared_to(_right_press_position) >= ORBIT_CLICK_DRAG_THRESHOLD_SQUARED:
				_right_dragged = true
			camera_rig.orbit_screen_delta(event.relative)
			get_viewport().set_input_as_handled()

	if event is InputEventMouseButton:
		if (
			event.button_index == MOUSE_BUTTON_RIGHT
			and not event.pressed
			and _right_button_pressed
		):
			if not _right_dragged:
				clear_selection()
			_right_button_pressed = false
			_right_dragged = false
			get_viewport().set_input_as_handled()
		elif not event.pressed:
			return
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_right_button_pressed = true
			_right_dragged = false
			_right_press_position = event.position
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if camera_rig != null:
				camera_rig.zoom_camera(1.10)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if camera_rig != null:
				camera_rig.zoom_camera(1.0 / 1.10)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_handle_left_click(event.position)
			get_viewport().set_input_as_handled()

func _handle_left_click(p_screen_position: Vector2) -> void:
	if core == null or world_3d == null or camera_rig == null:
		return

	if selected_tool == "Select":
		select_creature_at_screen_position(p_screen_position)
		return

	var grid_position: Vector2i = world_3d.screen_to_grid(
		camera_rig.get_camera(),
		p_screen_position
	)
	if not core.world.in_bounds(grid_position.x, grid_position.y):
		return

	var position: Vector2 = Vector2(
		float(grid_position.x) + 0.5,
		float(grid_position.y) + 0.5
	)
	if selected_tool == "Water":
		var water_command: WaterCommandScript = (
			WaterCommandScript.remove_at(grid_position, _next_god_command_id)
			if core.world.is_fresh_water_at_position(position)
			else WaterCommandScript.add_at(
				grid_position,
				WaterCommandScript.DEFAULT_AMOUNT,
				_next_god_command_id
			)
		)
		_next_god_command_id += 1
		var result: GodCommandResultScript = _apply_god_command(water_command)
		if result == null or not result.is_applied():
			return
		core.creatures.invalidate_navigation_index()
		world_3d.refresh_terrain()
		world_3d.update_resources()
		return

	if selected_tool == "Food":
		var food_command: FoodCommandScript = FoodCommandScript.add_at(
			grid_position,
			FoodCommandScript.DEFAULT_AMOUNT,
			_next_god_command_id
		)
		_next_god_command_id += 1
		var result: GodCommandResultScript = _apply_god_command(food_command)
		if result == null or not result.is_applied():
			return
		core.creatures.invalidate_navigation_index()
		world_3d.update_resources()
		return

	var brush_area: Rect2i = _terraform_brush_area(grid_position)
	var terraform_command: TerraformCommandScript = null
	match selected_tool:
		"Raise":
			terraform_command = TerraformCommandScript.raise_area(
				brush_area,
				TERRAFORM_BRUSH_INTENSITY,
				_next_god_command_id
			)
		"Lower":
			terraform_command = TerraformCommandScript.lower_area(
				brush_area,
				TERRAFORM_BRUSH_INTENSITY,
				_next_god_command_id
			)
		"Flatten":
			terraform_command = TerraformCommandScript.flatten_area(
				brush_area,
				null,
				_next_god_command_id
			)
	if terraform_command == null:
		return
	_next_god_command_id += 1
	var terraform_result: GodCommandResultScript = _apply_god_command(
		terraform_command
	)
	if terraform_result == null or not terraform_result.is_applied():
		return
	core.creatures.invalidate_navigation_index()
	world_3d.refresh_terrain()
	world_3d.update_resources()

func _terraform_brush_area(p_center: Vector2i) -> Rect2i:
	if core == null or core.world == null:
		return Rect2i()
	var min_x: int = maxi(p_center.x - TERRAFORM_BRUSH_RADIUS, 0)
	var min_y: int = maxi(p_center.y - TERRAFORM_BRUSH_RADIUS, 0)
	var max_x: int = mini(
		p_center.x + TERRAFORM_BRUSH_RADIUS,
		core.world.width - 1
	)
	var max_y: int = mini(
		p_center.y + TERRAFORM_BRUSH_RADIUS,
		core.world.height - 1
	)
	return Rect2i(
		min_x,
		min_y,
		max_x - min_x + 1,
		max_y - min_y + 1
	)


func _apply_god_command(p_command: GodCommandScript) -> GodCommandResultScript:
	if core == null or _god_command_executor == null:
		return null
	_last_god_command_result = _god_command_executor.apply(
		p_command,
		{
			"world": core.world,
			"creatures": core.creatures,
		}
	)
	return _last_god_command_result


func get_god_mode_audit_payload() -> Dictionary:
	if _god_command_executor == null:
		return {}
	return _god_command_executor.get_audit_payload()


func get_last_god_command_result() -> GodCommandResultScript:
	return _last_god_command_result


func select_creature_at_screen_position(p_screen_position: Vector2) -> int:
	clear_selection(false)
	selected_creature_id = get_creature_id_at_screen_position(p_screen_position)
	if selected_creature_id >= 0 and world_3d != null and camera_rig != null:
		var selected: CreatureStateScript = _get_selected_creature()
		if selected != null:
			camera_rig.start_following(
				_creature_visual_world_position(selected)
			)

	if world_3d != null:
		world_3d.set_selected_id(selected_creature_id)
	_refresh_hud(true)
	return selected_creature_id


func get_creature_id_at_screen_position(p_screen_position: Vector2) -> int:
	if core == null or world_3d == null or camera_rig == null:
		return -1
	var ray: Dictionary = camera_rig.screen_ray(p_screen_position)
	if ray.is_empty():
		return -1

	var ray_origin: Vector3 = ray.get("origin", Vector3.ZERO)
	var ray_direction: Vector3 = (ray.get("direction", Vector3.FORWARD) as Vector3).normalized()
	var best_creature_id: int = -1
	var best_ray_distance: float = INF
	for creature: CreatureStateScript in core.creatures.creatures:
		if not creature.alive:
			continue

		var world_position: Vector3 = _creature_visual_world_position(
			creature
		)
		var to_creature: Vector3 = world_position - ray_origin
		var ray_distance: float = to_creature.dot(ray_direction)
		if ray_distance < 0.0 or ray_distance >= best_ray_distance:
			continue

		var closest_point: Vector3 = ray_origin + ray_direction * ray_distance
		if closest_point.distance_squared_to(world_position) > SELECTION_RAY_RADIUS * SELECTION_RAY_RADIUS:
			continue

		best_ray_distance = ray_distance
		best_creature_id = creature.id

	return best_creature_id


func clear_selection(p_refresh_hud: bool = true) -> void:
	selected_creature_id = -1
	if camera_rig != null:
		camera_rig.stop_following()
	if world_3d != null:
		world_3d.set_selected_id(-1)
	if p_refresh_hud:
		_refresh_hud(true)


func _update_follow_camera() -> void:
	if (
		camera_rig == null
		or world_3d == null
		or not camera_rig.is_following()
	):
		return

	var selected: CreatureStateScript = _get_selected_creature()
	if selected == null:
		clear_selection(false)
		return
	camera_rig.update_follow_target(
		_creature_visual_world_position(selected)
	)

func _creature_visual_world_position(
	p_creature: CreatureStateScript
) -> Vector3:
	if p_creature == null or world_3d == null:
		return Vector3.ZERO
	var visual_world: Vector3 = (
		world_3d.get_creature_visual_world_position(p_creature.id)
	)
	return visual_world if is_finite(visual_world.x) else (
		world_3d.world_to_3d(p_creature.position)
	)


func _on_save_requested(p_slot: int = DEFAULT_SAVE_SLOT) -> void:
	save_world(p_slot)


func _on_load_requested(p_slot: int = DEFAULT_SAVE_SLOT) -> void:
	load_world(p_slot)


func save_world(p_slot: int = DEFAULT_SAVE_SLOT) -> bool:
	if core == null or save_system == null or _save_load_busy or _setup_open:
		return false

	_save_load_busy = true
	var slot: int = clampi(p_slot, 0, 4)
	var error: Error = save_system.save_slot(core, slot)
	_save_load_busy = false
	if error != OK:
		push_warning(
			"EvoWorld save failed: " + save_system.get_last_error()
		)
		return false

	print("EvoWorld save slot " + str(slot) + " written")
	return true


func load_world(p_slot: int = DEFAULT_SAVE_SLOT) -> bool:
	if core == null or save_system == null or _save_load_busy or _setup_open:
		return false

	_save_load_busy = true
	var slot: int = clampi(p_slot, 0, 4)
	var was_running: bool = core.is_running()
	core.set_running(false)

	var data: Dictionary = save_system.load_slot(slot)
	if data.is_empty():
		_restore_after_failed_load(was_running)
		return false

	var loaded_value: Variant = save_system.manager.create_core(data)
	var loaded_core: SimulationCoreScript = loaded_value as SimulationCoreScript
	if loaded_core == null:
		_restore_after_failed_load(was_running)
		return false

	_install_core(loaded_core)
	_setup_open = false
	_save_load_busy = false
	_refresh_hud(true)
	print("EvoWorld save slot " + str(slot) + " loaded")
	return true


func _restore_after_failed_load(p_was_running: bool) -> void:
	if core != null:
		core.set_running(p_was_running)
	_save_load_busy = false
	_refresh_hud(true)
	if save_system != null:
		push_warning(
			"EvoWorld load failed: " + save_system.get_last_error()
		)


func _connect_optional_save_signals() -> void:
	_connect_optional_hud_signal("save_requested", _on_save_requested)
	_connect_optional_hud_signal("load_requested", _on_load_requested)
	_connect_optional_hud_signal("save_slot_requested", _on_save_requested)
	_connect_optional_hud_signal("load_slot_requested", _on_load_requested)


func _connect_optional_hud_signal(
	p_signal_name: StringName,
	p_callback: Callable
) -> void:
	if hud == null or not hud.has_signal(p_signal_name):
		return
	if not hud.is_connected(p_signal_name, p_callback):
		hud.connect(p_signal_name, p_callback)


func _apply_tool_cursor() -> void:
	_set_world_cursor_shape(_get_tool_cursor_shape(selected_tool))
	if _tool_cursor != null:
		_tool_cursor.visible = false


func _get_tool_cursor_shape(p_tool_name: String) -> int:
	match p_tool_name:
		"Water", "Food", "Raise", "Lower", "Flatten":
			return Input.CURSOR_CROSS
		_:
			return Input.CURSOR_ARROW


func _is_pan_key(p_keycode: Key) -> bool:
	return p_keycode in [
		KEY_A,
		KEY_D,
		KEY_W,
		KEY_S,
		KEY_LEFT,
		KEY_RIGHT,
		KEY_UP,
		KEY_DOWN,
	]


func _create_tool_cursor() -> void:
	if _tool_cursor != null:
		return

	_tool_cursor_material = StandardMaterial3D.new()
	_tool_cursor_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tool_cursor_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tool_cursor_material.emission_enabled = true
	_tool_cursor_material.emission_energy_multiplier = 0.55

	var cursor_mesh: CylinderMesh = CylinderMesh.new()
	cursor_mesh.top_radius = 0.82
	cursor_mesh.bottom_radius = 0.82
	cursor_mesh.height = 0.025
	cursor_mesh.radial_segments = 24
	cursor_mesh.rings = 1

	_tool_cursor = MeshInstance3D.new()
	_tool_cursor.name = "ToolCursor"
	_tool_cursor.mesh = cursor_mesh
	_tool_cursor.material_override = _tool_cursor_material
	_tool_cursor.visible = false
	add_child(_tool_cursor)


func update_tool_cursor_at_screen_position(p_screen_position: Vector2) -> bool:
	if (
		_tool_cursor == null
		or core == null
		or world_3d == null
		or camera_rig == null
		or _setup_open
		or _neural_lab_open
		or selected_tool == "Select"
	):
		if _tool_cursor != null:
			_tool_cursor.visible = false
		return false

	var grid_position: Vector2i = world_3d.screen_to_grid(
		camera_rig.get_camera(),
		p_screen_position
	)
	if not core.world.in_bounds(grid_position.x, grid_position.y):
		_tool_cursor.visible = false
		return false

	var grid_center: Vector2 = Vector2(
		float(grid_position.x) + 0.5,
		float(grid_position.y) + 0.5
	)
	_tool_cursor.position = Vector3(
		grid_center.x * world_3d.cell_size,
		world_3d.world_to_3d(grid_center).y - 0.55 + TOOL_CURSOR_Y_OFFSET,
		grid_center.y * world_3d.cell_size
	)

	var valid_target: bool = not core.world.is_ocean_at_position(grid_center)
	if selected_tool == "Food":
		valid_target = valid_target and not core.world.is_fresh_water_at_position(grid_center)
	elif selected_tool in ["Raise", "Lower", "Flatten"]:
		var brush_area: Rect2i = _terraform_brush_area(grid_position)
		for y in range(brush_area.position.y, brush_area.end.y):
			for x in range(brush_area.position.x, brush_area.end.x):
				if core.world.is_ocean_at_position(
					Vector2(float(x) + 0.5, float(y) + 0.5)
				):
					valid_target = false
	_tool_cursor.scale = (
		Vector3(1.8, 1.0, 1.8)
		if selected_tool in ["Raise", "Lower", "Flatten"]
		else Vector3.ONE
	)
	_set_tool_cursor_color(valid_target)
	_tool_cursor.visible = true
	return valid_target


func _refresh_world_cursor(delta: float) -> void:
	if _tool_cursor == null:
		return

	var viewport: Viewport = get_viewport()
	var controls_hovered: bool = (
		viewport == null
		or viewport.gui_get_hovered_control() != null
	)
	if _setup_open or _save_load_busy or _neural_lab_open or controls_hovered:
		if _tool_cursor != null:
			_tool_cursor.visible = false
		_set_world_cursor_shape(Input.CURSOR_ARROW)
		return

	if selected_tool != "Select":
		_set_world_cursor_shape(_get_tool_cursor_shape(selected_tool))
		update_tool_cursor_at_screen_position(viewport.get_mouse_position())
		return

	_tool_cursor.visible = false
	var mouse_position: Vector2 = viewport.get_mouse_position()
	if (
		not _cursor_hover_dirty
		and mouse_position.distance_squared_to(_cursor_hover_position)
		< 1.0
	):
		return
	_cursor_hover_timer -= maxf(delta, 0.0)
	if _cursor_hover_timer > 0.0:
		return
	_cursor_hover_timer = CURSOR_HOVER_REFRESH_SECONDS
	var hovered_creature: int = get_creature_id_at_screen_position(
		mouse_position
	)
	_cursor_hover_position = mouse_position
	_cursor_hover_dirty = false
	_set_world_cursor_shape(
		Input.CURSOR_POINTING_HAND
		if hovered_creature >= 0
		else Input.CURSOR_ARROW
	)


func _set_tool_cursor_color(p_valid_target: bool) -> void:
	if _tool_cursor_material == null:
		return

	var base_color: Color = Color(0.25, 0.55, 0.95)
	if selected_tool == "Food":
		base_color = Color(0.40, 0.90, 0.32)
	elif selected_tool == "Raise":
		base_color = Color(0.98, 0.76, 0.30)
	elif selected_tool == "Lower":
		base_color = Color(0.34, 0.72, 0.96)
	elif selected_tool == "Flatten":
		base_color = Color(0.74, 0.64, 0.96)
	if not p_valid_target:
		base_color = Color(0.95, 0.28, 0.20)
	_tool_cursor_material.albedo_color = Color(
		base_color.r,
		base_color.g,
		base_color.b,
		0.42
	)
	_tool_cursor_material.emission = base_color


func _set_world_cursor_shape(p_shape: int) -> void:
	if p_shape == _last_cursor_shape:
		return
	_last_cursor_shape = p_shape
	Input.set_default_cursor_shape(p_shape)


func _exit_tree() -> void:
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
