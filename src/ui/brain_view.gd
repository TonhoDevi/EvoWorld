class_name EvoWorldBrainView
extends Control

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

var creature: CreatureStateScript = null
var _panel: StyleBoxFlat = null

func _ready() -> void:
	custom_minimum_size = Vector2(300.0, 145.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func set_creature(p_creature: CreatureStateScript) -> void:
	creature = p_creature
	queue_redraw()

func clear() -> void:
	creature = null
	queue_redraw()

func _draw() -> void:
	var rect: Rect2 = Rect2(Vector2.ZERO, size)
	if _panel == null:
		_panel = StyleBoxFlat.new()
		_panel.bg_color = Color(0.018, 0.048, 0.065, 0.98)
		_panel.border_color = Color(0.16, 0.33, 0.38, 0.95)
		_panel.set_border_width_all(1)
		_panel.set_corner_radius_all(8)
	draw_style_box(_panel, rect)

	if creature == null or creature.genome == null:
		draw_string(ThemeDB.fallback_font, Vector2(12.0, 24.0), "No neural data", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.56, 0.66, 0.68))
		return

	var input_count: int = creature.genome.INPUT_COUNT
	var hidden_count: int = creature.genome.HIDDEN_COUNT
	var output_count: int = creature.genome.OUTPUT_COUNT
	var input_x: float = 48.0
	var hidden_x: float = size.x * 0.5
	var output_x: float = size.x - 48.0
	var top: float = 22.0
	var bottom: float = size.y - 22.0

	var input_positions: PackedVector2Array = PackedVector2Array()
	var hidden_positions: PackedVector2Array = PackedVector2Array()
	var output_positions: PackedVector2Array = PackedVector2Array()

	input_positions.resize(input_count)
	hidden_positions.resize(hidden_count)
	output_positions.resize(output_count)

	for i in range(input_count):
		input_positions[i] = Vector2(input_x, lerpf(top, bottom, float(i) / float(input_count - 1)))
	for i in range(hidden_count):
		hidden_positions[i] = Vector2(hidden_x, lerpf(top + 8.0, bottom - 8.0, float(i) / float(hidden_count - 1)))
	for i in range(output_count):
		output_positions[i] = Vector2(output_x, lerpf(top + 12.0, bottom - 12.0, float(i) / float(output_count - 1)))

	for hidden_index in range(hidden_count):
		var hidden_activity: float = 0.0
		if creature.hidden_state.size() == hidden_count:
			hidden_activity = absf(creature.hidden_state[hidden_index])
		for input_index in range(input_count):
			var weight_index: int = input_index * hidden_count + hidden_index
			if weight_index >= creature.genome.input_weights.size():
				continue
			var weight: float = creature.genome.input_weights[weight_index]
			var edge_color: Color = (
				Color(0.37, 0.95, 0.84, clampf(absf(weight) * 0.18, 0.05, 0.42))
				if weight >= 0.0
				else Color(1.0, 0.36, 0.54, clampf(absf(weight) * 0.18, 0.05, 0.42))
			)
			draw_line(input_positions[input_index], hidden_positions[hidden_index], edge_color, 0.45, true)

	for hidden_index in range(hidden_count):
		var hidden_activity: float = 0.0
		if creature.hidden_state.size() == hidden_count:
			hidden_activity = absf(creature.hidden_state[hidden_index])
		for output_index in range(output_count):
			var weight_index: int = hidden_index * output_count + output_index
			if weight_index >= creature.genome.output_weights.size():
				continue
			var weight: float = creature.genome.output_weights[weight_index]
			var edge_color: Color = (
				Color(0.37, 0.95, 0.84, clampf(absf(weight) * 0.18, 0.05, 0.42))
				if weight >= 0.0
				else Color(1.0, 0.36, 0.54, clampf(absf(weight) * 0.18, 0.05, 0.42))
			)
			draw_line(hidden_positions[hidden_index], output_positions[output_index], edge_color, 0.45, true)

	for i in range(input_count):
		draw_circle(input_positions[i], 2.2, Color(0.55, 0.78, 0.75, 0.95))
	for i in range(hidden_count):
		var activity: float = absf(creature.hidden_state[i]) if creature.hidden_state.size() == hidden_count else 0.0
		draw_circle(hidden_positions[i], 3.2 + activity * 1.8, Color(0.37, 0.95, 0.84, 0.45 + activity * 0.45))
	for i in range(output_count):
		draw_circle(output_positions[i], 3.8, Color(0.65, 0.78, 0.80, 0.95))

	draw_string(ThemeDB.fallback_font, Vector2(8.0, 12.0), "IN 16", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0.48, 0.62, 0.64))
	draw_string(ThemeDB.fallback_font, Vector2(hidden_x - 24.0, 12.0), "H 6", HORIZONTAL_ALIGNMENT_CENTER, 48.0, 8, Color(0.48, 0.62, 0.64))
	draw_string(ThemeDB.fallback_font, Vector2(output_x - 36.0, 12.0), "OUT 4", HORIZONTAL_ALIGNMENT_RIGHT, 72.0, 8, Color(0.48, 0.62, 0.64))
