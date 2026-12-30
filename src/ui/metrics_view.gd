class_name EvoWorldMetricsView
extends Control

var population_history: PackedFloat32Array = PackedFloat32Array()
var energy_history: PackedFloat32Array = PackedFloat32Array()
var _panel: StyleBoxFlat = null
var _history_limit: int = 60
var _font: Font = null

func _ready() -> void:
	custom_minimum_size = Vector2(270.0, 86.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load("res://assets/fonts/JetBrainsMono.ttf") as Font

func clear() -> void:
	population_history.clear()
	energy_history.clear()
	queue_redraw()

func update_snapshot(p_snapshot: Dictionary) -> void:
	population_history.append(float(p_snapshot.get("population", 0)))
	energy_history.append(float(p_snapshot.get("average_energy", 0.0)))
	while population_history.size() > _history_limit:
		population_history.remove_at(0)
	while energy_history.size() > _history_limit:
		energy_history.remove_at(0)
	queue_redraw()

func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	if _panel == null:
		_panel = StyleBoxFlat.new()
		_panel.bg_color = Color(0.012, 0.042, 0.054, 0.99)
		_panel.border_color = Color(0.18, 0.38, 0.40, 0.94)
		_panel.set_border_width_all(1)
		_panel.set_corner_radius_all(8)
	draw_style_box(_panel, rect)

	var font: Font = _font if _font != null else ThemeDB.fallback_font
	var plot := Rect2(
		12.0,
		28.0,
		maxf(size.x - 24.0, 80.0),
		maxf(size.y - 40.0, 36.0)
	)

	for i in range(4):
		var ratio: float = float(i) / 3.0
		var y: float = plot.position.y + plot.size.y * ratio
		draw_line(
			Vector2(plot.position.x, y),
			Vector2(plot.position.x + plot.size.x, y),
			Color(0.38, 0.52, 0.53, 0.23),
			1.0,
			true
		)

	draw_circle(Vector2(13.0, 14.0), 3.0, Color(0.56, 0.96, 0.85, 1.0))
	draw_string(
		font,
		Vector2(21.0, 18.0),
		"POP",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		Color(0.74, 0.86, 0.84, 1.0)
	)
	draw_circle(Vector2(57.0, 14.0), 3.0, Color(1.0, 0.76, 0.30, 1.0))
	draw_string(
		font,
		Vector2(65.0, 18.0),
		"ENERGY",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		10,
		Color(0.74, 0.86, 0.84, 1.0)
	)

	if population_history.size() < 2:
		draw_string(
			font,
			plot.position + Vector2(0.0, plot.size.y * 0.60),
			"Waiting for live samples",
			HORIZONTAL_ALIGNMENT_CENTER,
			plot.size.x,
			12,
			Color(0.66, 0.79, 0.79, 1.0)
		)
		return

	var population_max: float = 100.0
	for value: float in population_history:
		population_max = maxf(population_max, value)

	for i in range(1, population_history.size()):
		var denominator: float = float(population_history.size() - 1)
		var x_previous: float = plot.position.x + (float(i - 1) / denominator) * plot.size.x
		var x_current: float = plot.position.x + (float(i) / denominator) * plot.size.x
		var population_previous: float = plot.position.y + plot.size.y * (
			1.0 - clampf(population_history[i - 1] / population_max, 0.0, 1.0)
		)
		var population_current: float = plot.position.y + plot.size.y * (
			1.0 - clampf(population_history[i] / population_max, 0.0, 1.0)
		)
		draw_line(
			Vector2(x_previous, population_previous),
			Vector2(x_current, population_current),
			Color(0.48, 0.96, 0.82, 0.98),
			2.2,
			true
		)

	for i in range(1, energy_history.size()):
		var denominator: float = float(energy_history.size() - 1)
		var x_previous: float = plot.position.x + (float(i - 1) / denominator) * plot.size.x
		var x_current: float = plot.position.x + (float(i) / denominator) * plot.size.x
		var energy_previous: float = plot.position.y + plot.size.y * (
			1.0 - clampf(energy_history[i - 1] / 100.0, 0.0, 1.0)
		)
		var energy_current: float = plot.position.y + plot.size.y * (
			1.0 - clampf(energy_history[i] / 100.0, 0.0, 1.0)
		)
		draw_line(
			Vector2(x_previous, energy_previous),
			Vector2(x_current, energy_current),
			Color(1.0, 0.76, 0.30, 0.98),
			2.0,
			true
		)

	draw_circle(
		Vector2(plot.end.x, plot.position.y + plot.size.y * (
			1.0 - clampf(population_history[-1] / population_max, 0.0, 1.0)
		)),
		3.0,
		Color(0.64, 1.0, 0.87, 1.0)
	)
	draw_circle(
		Vector2(plot.end.x, plot.position.y + plot.size.y * (
			1.0 - clampf(energy_history[-1] / 100.0, 0.0, 1.0)
		)),
		2.8,
		Color(1.0, 0.82, 0.40, 1.0)
	)
