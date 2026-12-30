class_name EvoWorldBrainView
extends Control

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

var creature: CreatureStateScript = null
var _panel: StyleBoxFlat = null
var _font: Font = null

func _ready() -> void:
	custom_minimum_size = Vector2(220.0, 230.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load("res://assets/fonts/JetBrainsMono.ttf") as Font

func set_creature(p_creature: CreatureStateScript) -> void:
	creature = p_creature
	queue_redraw()

func clear() -> void:
	creature = null
	queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if _panel == null:
		_panel = StyleBoxFlat.new()
		_panel.bg_color = Color(0.010, 0.038, 0.050, 0.99)
		_panel.border_color = Color(0.17, 0.38, 0.41, 0.94)
		_panel.set_border_width_all(1)
		_panel.set_corner_radius_all(8)
	draw_style_box(_panel, rect)

	var font: Font = _font if _font != null else ThemeDB.fallback_font
	if creature == null or creature.genome == null:
		_draw_empty_state(font)
		return

	var input_count: int = creature.genome.INPUT_COUNT
	var hidden_count: int = creature.genome.HIDDEN_COUNT
	var output_count: int = creature.genome.OUTPUT_COUNT
	var input_x: float = 38.0
	var hidden_x: float = size.x * 0.5
	var output_x: float = maxf(size.x - 38.0, hidden_x + 24.0)
	var top: float = 38.0
	var bottom: float = maxf(size.y - 42.0, top + 20.0)

	var input_positions := PackedVector2Array()
	var hidden_positions := PackedVector2Array()
	var output_positions := PackedVector2Array()
	input_positions.resize(input_count)
	hidden_positions.resize(hidden_count)
	output_positions.resize(output_count)

	for i in range(input_count):
		var ratio: float = 0.0 if input_count <= 1 else float(i) / float(input_count - 1)
		input_positions[i] = Vector2(input_x, lerpf(top, bottom, ratio))
	for i in range(hidden_count):
		var ratio: float = 0.0 if hidden_count <= 1 else float(i) / float(hidden_count - 1)
		hidden_positions[i] = Vector2(hidden_x, lerpf(top + 6.0, bottom - 6.0, ratio))
	for i in range(output_count):
		var ratio: float = 0.0 if output_count <= 1 else float(i) / float(output_count - 1)
		output_positions[i] = Vector2(output_x, lerpf(top + 10.0, bottom - 10.0, ratio))

	for hidden_index in range(hidden_count):
		for input_index in range(input_count):
			var weight_index: int = input_index * hidden_count + hidden_index
			if weight_index >= creature.genome.input_weights.size():
				continue
			var weight: float = creature.genome.input_weights[weight_index]
			var edge_color: Color = (
				Color(0.35, 0.95, 0.83, clampf(absf(weight) * 0.28, 0.10, 0.52))
				if weight >= 0.0
				else Color(1.0, 0.39, 0.50, clampf(absf(weight) * 0.28, 0.10, 0.52))
			)
			draw_line(
				input_positions[input_index],
				hidden_positions[hidden_index],
				edge_color,
				0.9,
				true
			)

	for hidden_index in range(hidden_count):
		for output_index in range(output_count):
			var weight_index: int = hidden_index * output_count + output_index
			if weight_index >= creature.genome.output_weights.size():
				continue
			var weight: float = creature.genome.output_weights[weight_index]
			var edge_color: Color = (
				Color(0.35, 0.95, 0.83, clampf(absf(weight) * 0.30, 0.12, 0.56))
				if weight >= 0.0
				else Color(1.0, 0.39, 0.50, clampf(absf(weight) * 0.30, 0.12, 0.56))
			)
			draw_line(
				hidden_positions[hidden_index],
				output_positions[output_index],
				edge_color,
				1.0,
				true
			)

	for i in range(input_count):
		draw_circle(input_positions[i], 2.8, Color(0.58, 0.82, 0.79, 0.96))
		draw_arc(input_positions[i], 5.0, 0.0, TAU, 12, Color(0.50, 0.82, 0.76, 0.22), 1.0, true)
	for i in range(hidden_count):
		var activity: float = absf(creature.hidden_state[i]) if creature.hidden_state.size() == hidden_count else 0.0
		draw_circle(
			hidden_positions[i],
			3.4 + activity * 2.2,
			Color(0.39, 0.96, 0.84, 0.58 + activity * 0.38)
		)
		draw_arc(
			hidden_positions[i],
			6.2 + activity * 1.6,
			0.0,
			TAU,
			16,
			Color(0.45, 0.96, 0.84, 0.28),
			1.0,
			true
		)
	for i in range(output_count):
		draw_circle(output_positions[i], 4.2, Color(0.84, 0.91, 0.90, 0.98))

	_draw_layer_label(font, Vector2(8.0, 20.0), "IN " + str(input_count), HORIZONTAL_ALIGNMENT_LEFT, 72.0)
	_draw_layer_label(
		font,
		Vector2(hidden_x - 42.0, 20.0),
		"HIDDEN " + str(hidden_count),
		HORIZONTAL_ALIGNMENT_CENTER,
		84.0
	)
	_draw_layer_label(
		font,
		Vector2(maxf(output_x - 66.0, hidden_x + 18.0), 20.0),
		"OUT " + str(output_count),
		HORIZONTAL_ALIGNMENT_RIGHT,
		58.0
	)

	draw_circle(Vector2(12.0, size.y - 15.0), 3.0, Color(0.35, 0.95, 0.83, 0.95))
	draw_string(
		font,
		Vector2(20.0, size.y - 11.0),
		"positive",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		Color(0.65, 0.79, 0.78, 1.0)
	)
	draw_circle(Vector2(83.0, size.y - 15.0), 3.0, Color(1.0, 0.39, 0.50, 0.95))
	draw_string(
		font,
		Vector2(91.0, size.y - 11.0),
		"inhibitory",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		Color(0.65, 0.79, 0.78, 1.0)
	)
	draw_string(
		font,
		Vector2(size.x - 112.0, size.y - 11.0),
		"ACT " + str(snapped(creature.brain_activity, 0.01)),
		HORIZONTAL_ALIGNMENT_RIGHT,
		100.0,
		11,
		Color(0.94, 0.98, 0.97, 1.0)
	)

func _draw_empty_state(p_font: Font) -> void:
	var center := size * 0.5
	var input_x: float = maxf(center.x - 72.0, 30.0)
	var hidden_x: float = center.x
	var output_x: float = minf(center.x + 72.0, size.x - 30.0)
	var ys := PackedFloat32Array([center.y - 30.0, center.y, center.y + 30.0])
	for y: float in ys:
		draw_line(Vector2(input_x, y), Vector2(hidden_x, center.y - 18.0), Color(0.37, 0.78, 0.70, 0.22), 1.0, true)
		draw_line(Vector2(input_x, y), Vector2(hidden_x, center.y + 18.0), Color(0.37, 0.78, 0.70, 0.22), 1.0, true)
	for y: float in [center.y - 18.0, center.y + 18.0]:
		draw_line(Vector2(hidden_x, y), Vector2(output_x, center.y), Color(0.37, 0.78, 0.70, 0.28), 1.0, true)
		draw_circle(Vector2(hidden_x, y), 5.0, Color(0.42, 0.90, 0.78, 0.46))
	for y: float in ys:
		draw_circle(Vector2(input_x, y), 3.5, Color(0.59, 0.82, 0.78, 0.54))
	draw_circle(Vector2(output_x, center.y), 5.5, Color(0.96, 0.99, 0.98, 0.54))
	draw_string(
		p_font,
		Vector2(12.0, center.y + 66.0),
		"NO CREATURE SELECTED",
		HORIZONTAL_ALIGNMENT_CENTER,
		maxf(size.x - 24.0, 1.0),
		13,
		Color(0.81, 0.91, 0.89, 1.0)
	)
	draw_string(
		p_font,
		Vector2(12.0, center.y + 86.0),
		"Select a creature to inspect its network.",
		HORIZONTAL_ALIGNMENT_CENTER,
		maxf(size.x - 24.0, 1.0),
		11,
		Color(0.58, 0.72, 0.72, 1.0)
	)

func _draw_layer_label(
	p_font: Font,
	p_position: Vector2,
	p_text: String,
	p_alignment: HorizontalAlignment,
	p_width: float
) -> void:
	draw_string(
		p_font,
		p_position,
		p_text,
		p_alignment,
		p_width,
		10,
		Color(0.63, 0.77, 0.77, 1.0)
	)
