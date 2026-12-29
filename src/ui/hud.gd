class_name EvoWorldHUD
extends CanvasLayer

const EvoWorldBrainViewScript = preload("res://src/ui/brain_view.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

signal pause_requested
signal speed_changed(time_scale: float)
signal tool_changed(tool_name: String)

var _status_label: Label = null
var _inspector_label: Label = null
var _display_font: FontFile = null
var _mono_font: FontFile = null
var _brain_view: EvoWorldBrainViewScript = null

func _ready() -> void:
	_display_font = load("res://assets/fonts/SpaceGrotesk.ttf") as FontFile
	_mono_font = load("res://assets/fonts/JetBrainsMono.ttf") as FontFile

	var panel: PanelContainer = PanelContainer.new()
	panel.position = Vector2(12.0, 12.0)
	panel.custom_minimum_size = Vector2(330.0, 250.0)
	panel.add_theme_stylebox_override("panel", _panel_style())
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
	_status_label.add_theme_font_override("font", _mono_font)
	_status_label.add_theme_font_size_override("font_size", 11)
	vbox.add_child(_status_label)

	var pause_button: Button = Button.new()
	pause_button.text = "Pause"
	_style_button(pause_button)
	pause_button.pressed.connect(_on_pause_pressed)
	vbox.add_child(pause_button)

	var speed_row: HBoxContainer = HBoxContainer.new()
	vbox.add_child(speed_row)
	for speed in [0.25, 1.0, 4.0]:
		var speed_button: Button = Button.new()
		speed_button.text = str(speed) + "x"
		_style_button(speed_button)
		speed_button.pressed.connect(_on_speed_pressed.bind(speed))
		speed_row.add_child(speed_button)

	var tool_row: HBoxContainer = HBoxContainer.new()
	vbox.add_child(tool_row)
	for tool in ["Select", "Water", "Food"]:
		var tool_button: Button = Button.new()
		tool_button.text = tool
		_style_button(tool_button)
		tool_button.pressed.connect(_on_tool_pressed.bind(tool))
		tool_row.add_child(tool_button)

	_inspector_label = Label.new()
	_inspector_label.text = "No creature selected"
	_inspector_label.add_theme_font_override("font", _display_font)
	_inspector_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_inspector_label)

	_brain_view = EvoWorldBrainViewScript.new()
	vbox.add_child(_brain_view)

func _panel_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.025, 0.055, 0.075, 0.92)
	style.border_color = Color(0.18, 0.33, 0.38, 0.95)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 10
	style.shadow_offset = Vector2(0, 3)
	style.content_margin_left = 12.0
	style.content_margin_top = 10.0
	style.content_margin_right = 12.0
	style.content_margin_bottom = 10.0
	return style

func _style_button(p_button: Button) -> void:
	p_button.custom_minimum_size = Vector2(58.0, 28.0)
	p_button.add_theme_font_override("font", _display_font)
	p_button.add_theme_font_size_override("font_size", 11)

	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.055, 0.125, 0.155, 0.95)
	normal.border_color = Color(0.20, 0.39, 0.44, 0.90)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(7)
	p_button.add_theme_stylebox_override("normal", normal)

	var hover: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.075, 0.180, 0.205, 0.98)
	hover.border_color = Color(0.37, 0.72, 0.68, 0.95)
	p_button.add_theme_stylebox_override("hover", hover)

	var pressed: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.37, 0.78, 0.70, 0.95)
	pressed.border_color = Color(0.55, 0.95, 0.88, 1.0)
	p_button.add_theme_stylebox_override("pressed", pressed)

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
		+ "\nHungry: " + str(snapped(p_snapshot.get("average_hunger", 0.0), 0.1))
		+ " | Tired: " + str(snapped(p_snapshot.get("average_tiredness", 0.0), 0.1))
		+ "\nMood: " + str(snapped(p_snapshot.get("average_mood", 0.0), 0.01))
		+ " | Anxiety: " + str(snapped(p_snapshot.get("average_anxiety", 0.0), 0.01))
	)

func update_inspector(p_text: String) -> void:
	if _inspector_label != null:
		_inspector_label.text = p_text

func update_brain(p_creature: CreatureStateScript) -> void:
	if _brain_view == null:
		return
	if p_creature == null:
		_brain_view.clear()
		return
	_brain_view.set_creature(p_creature)
