extends Node2D

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const WorldViewScript = preload("res://src/rendering/world_view.gd")
const HUDScript = preload("res://src/ui/hud.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

var core: SimulationCoreScript = null
var world_view: WorldViewScript = null
var hud: HUDScript = null
var camera: Camera2D = null
var selected_creature_id: int = -1
var selected_tool: String = "Select"
var hud_update_timer: float = 0.0

func _ready() -> void:
	core = SimulationCoreScript.new(4242, 48, 48, 45, 180)

	camera = Camera2D.new()
	camera.position = Vector2(288.0, 288.0)
	camera.zoom = Vector2(1.0, 1.0)
	add_child(camera)

	world_view = WorldViewScript.new()
	world_view.set_world(core.world, core.creatures)
	add_child(world_view)

	hud = HUDScript.new()
	hud.pause_requested.connect(_on_pause_requested)
	hud.speed_changed.connect(_on_speed_changed)
	hud.tool_changed.connect(_on_tool_changed)
	add_child(hud)

func _process(delta: float) -> void:
	core.advance(delta)
	world_view.queue_redraw()

	hud_update_timer -= delta
	if hud_update_timer <= 0.0:
		hud_update_timer = 0.20
		world_view.set_daylight(core.day_cycle.get_daylight())
		hud.update_status(
			core.get_population_snapshot(),
			core.is_running(),
			core.get_time_scale()
		)
		_update_inspector()

func _on_pause_requested() -> void:
	core.set_running(not core.is_running())

func _on_speed_changed(p_time_scale: float) -> void:
	core.set_time_scale(p_time_scale)

func _on_tool_changed(p_tool_name: String) -> void:
	selected_tool = p_tool_name

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_SPACE:
				_on_pause_requested()
			KEY_1:
				_on_speed_changed(0.25)
			KEY_2:
				_on_speed_changed(1.0)
			KEY_3:
				_on_speed_changed(4.0)

	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		camera.position -= event.relative / camera.zoom

	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera.zoom = Vector2(
				clampf(camera.zoom.x * 1.10, 0.5, 3.0),
				clampf(camera.zoom.y * 1.10, 0.5, 3.0)
			)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera.zoom = Vector2(
				clampf(camera.zoom.x / 1.10, 0.5, 3.0),
				clampf(camera.zoom.y / 1.10, 0.5, 3.0)
			)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_handle_left_click(event.position)

func _handle_left_click(p_screen_position: Vector2) -> void:
	var local_position: Vector2 = world_view.make_canvas_position_local(p_screen_position)
	var grid_x: int = floori(local_position.x / world_view.cell_size)
	var grid_y: int = floori(local_position.y / world_view.cell_size)

	if selected_tool == "Water":
		if core.world.in_bounds(grid_x, grid_y):
			var clicked_position: Vector2 = Vector2(grid_x + 0.5, grid_y + 0.5)
			if core.world.is_ocean_at_position(clicked_position):
				return
			if core.world.is_fresh_water_at_position(clicked_position):
				core.world.remove_water_at(grid_x, grid_y)
			else:
				core.world.set_water_at(grid_x, grid_y, 100.0)
		return

	if selected_tool == "Food":
		if core.world.in_bounds(grid_x, grid_y):
			core.world.add_food_at(grid_x, grid_y, 4.0)
		return

	selected_creature_id = -1
	var nearest: CreatureStateScript = null
	var nearest_distance: float = INF
	for creature in core.creatures.creatures:
		var screen_position: Vector2 = creature.position * world_view.cell_size
		var distance: float = screen_position.distance_to(local_position)
		if distance < nearest_distance:
			nearest = creature
			nearest_distance = distance
	if nearest != null and nearest_distance <= 10.0:
		selected_creature_id = nearest.id
	world_view.set_selected_id(selected_creature_id)

func _update_inspector() -> void:
	var selected: CreatureStateScript = null
	for creature in core.creatures.creatures:
		if creature.id == selected_creature_id:
			selected = creature
			break

	if selected == null:
		hud.update_inspector("No creature selected")
		hud.update_brain(null)
		return

	hud.update_inspector(
		"ID: " + str(selected.id)
		+ " | Generation: " + str(selected.generation) + "\n"
		+ "Life: " + core.creatures.get_life_stage(selected) + "\n"
		+ "Age: " + str(snapped(selected.age, 0.1))
		+ " | Energy: " + str(snapped(selected.energy, 0.1)) + "\n"
		+ "Thirst: " + str(snapped(selected.thirst, 0.1))
		+ " | Hunger: " + str(snapped(selected.hunger, 0.1)) + "\n"
		+ "Tired: " + str(snapped(selected.tiredness, 0.1))
		+ " | Mood: " + str(snapped(selected.mood, 0.01))
		+ " | Anxiety: " + str(snapped(selected.anxiety, 0.01)) + "\n"
		+ "Disease: " + str(snapped(selected.disease_remaining, 0.1))
		+ " | Shelter: " + str(snapped(selected.shelter, 0.01))
		+ "\nBrain: " + str(snapped(selected.brain_activity, 0.01))
		+ " | Sex: " + ("F" if selected.genome.sex < 0.5 else "M")
		+ " | Resistance: " + str(snapped(selected.genome.disease_resistance, 0.01))
		+ " | Food: " + str(snapped(selected.food_obtained, 0.1))
	)
	hud.update_brain(selected)
