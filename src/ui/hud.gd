class_name EvoWorldHUD
extends CanvasLayer

signal pause_requested
signal speed_changed(time_scale: float)
signal tool_changed(tool_name: String)

var _status_label: Label = null
var _inspector_label: Label = null

func _ready() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(12.0, 12.0)
	panel.custom_minimum_size = Vector2(260.0, 190.0)
	add_child(panel)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_bottom", 8)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	_status_label = Label.new()
	_status_label.text = "EvoWorld"
	vbox.add_child(_status_label)

	var pause_button: Button = Button.new()
	pause_button.text = "Pause"
	pause_button.pressed.connect(_on_pause_pressed)
	vbox.add_child(pause_button)

	var speed_row: HBoxContainer = HBoxContainer.new()
	vbox.add_child(speed_row)
	for speed in [0.25, 1.0, 4.0]:
		var speed_button: Button = Button.new()
		speed_button.text = str(speed) + "x"
		speed_button.pressed.connect(_on_speed_pressed.bind(speed))
		speed_row.add_child(speed_button)

	var tool_row: HBoxContainer = HBoxContainer.new()
	vbox.add_child(tool_row)
	for tool in ["Select", "Water", "Food"]:
		var tool_button: Button = Button.new()
		tool_button.text = tool
		tool_button.pressed.connect(_on_tool_pressed.bind(tool))
		tool_row.add_child(tool_button)

	_inspector_label = Label.new()
	_inspector_label.text = "No creature selected"
	vbox.add_child(_inspector_label)

func _on_pause_pressed() -> void:
	pause_requested.emit()

func _on_speed_pressed(p_time_scale: float) -> void:
	speed_changed.emit(p_time_scale)

func _on_tool_pressed(p_tool_name: String) -> void:
	tool_changed.emit(p_tool_name)

func update_status(p_snapshot: Dictionary, p_running: bool, p_time_scale: float) -> void:
	if _status_label == null:
		return
	var running_text: String = "yes" if p_running else "no"
	_status_label.text = (
		"Running: " + running_text
		+ " | " + str(snapped(p_time_scale, 0.01)) + "x\n"
		+ "Population: " + str(p_snapshot.get("population", 0))
		+ " | Step: " + str(p_snapshot.get("step_count", 0)) + "\n"
		+ "Births: " + str(p_snapshot.get("births", 0))
		+ " | Deaths: " + str(p_snapshot.get("deaths", 0)) + "\n"
		+ "Avg energy: " + str(snapped(p_snapshot.get("average_energy", 0.0), 0.1))
		+ " | Avg thirst: " + str(snapped(p_snapshot.get("average_thirst", 0.0), 0.1))
		+ "\nDay: " + str(snapped(p_snapshot.get("day_phase", 0.0), 0.01))
		+ " | Temp: " + str(snapped(p_snapshot.get("temperature", 22.0), 0.1)) + " C"
		+ " | Rain: " + str(snapped(p_snapshot.get("rainfall", 1.0), 0.1))
	)

func update_inspector(p_text: String) -> void:
	if _inspector_label != null:
		_inspector_label.text = p_text
