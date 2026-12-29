class_name WorldView
extends Node2D

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

var cell_size: float = 12.0
var _world: WorldGridScript = null
var _creatures: CreatureSystemScript = null
var _selected_id: int = -1
var daylight: float = 1.0

func set_world(p_world: WorldGridScript, p_creatures: CreatureSystemScript) -> void:
	_world = p_world
	_creatures = p_creatures
	queue_redraw()

func set_selected_id(p_id: int) -> void:
	_selected_id = p_id
	queue_redraw()

func set_daylight(p_daylight: float) -> void:
	daylight = clampf(p_daylight, 0.12, 1.0)
	queue_redraw()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if _world == null:
		return

	var time: float = float(Time.get_ticks_msec()) * 0.001
	for y in range(_world.height):
		for x in range(_world.width):
			var index: int = _world.index_at(x, y)
			var rect: Rect2 = Rect2(
				Vector2(float(x), float(y)) * cell_size,
				Vector2(cell_size, cell_size)
			)
			var color: Color
			var terrain_value: int = _world.get_terrain(index)

			match terrain_value:
				WorldGridScript.TerrainType.OCEAN:
					color = Color(0.10, 0.36, 0.58)
				WorldGridScript.TerrainType.BEACH:
					color = Color(0.78, 0.70, 0.48)
				WorldGridScript.TerrainType.FOREST:
					color = Color(0.20, 0.43, 0.24)
				WorldGridScript.TerrainType.DRYLAND:
					color = Color(0.66, 0.58, 0.38)
				WorldGridScript.TerrainType.FRESH_WATER:
					color = Color(0.16, 0.50, 0.68)
				_:
					color = Color(0.55, 0.68, 0.38)

			if daylight < 0.55:
				color = color.lerp(Color(0.08, 0.10, 0.20), 1.0 - daylight)

			draw_rect(rect, color)

			var top_left: Vector2 = Vector2(float(x), float(y)) * cell_size
			var hash_value: float = fposmod(sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453, 1.0)
			match terrain_value:
				WorldGridScript.TerrainType.OCEAN:
					var wave_offset: float = fmod(time * 8.0 + hash_value * 6.0 + float(x) * 2.0, cell_size)
					draw_line(
						top_left + Vector2(wave_offset - 4.0, 4.0),
						top_left + Vector2(wave_offset + 3.0, 4.0),
						Color(0.48, 0.76, 0.88, 0.65),
						0.8,
						true
					)
				WorldGridScript.TerrainType.BEACH:
					draw_circle(top_left + Vector2(3.0 + hash_value * 6.0, 4.0 + fmod(hash_value * 7.0, 5.0)), 0.55, Color(0.92, 0.86, 0.62, 0.75))
				WorldGridScript.TerrainType.FOREST:
					draw_circle(top_left + Vector2(4.2, 5.8), 3.0, Color(0.14, 0.34, 0.18))
					draw_circle(top_left + Vector2(8.0 + hash_value * 2.0, 4.6), 2.1, Color(0.28, 0.52, 0.27))
					draw_line(top_left + Vector2(4.2, 7.0), top_left + Vector2(4.2, 10.5), Color(0.32, 0.24, 0.16), 1.1, true)
				WorldGridScript.TerrainType.DRYLAND:
					draw_line(top_left + Vector2(2.0, 3.0), top_left + Vector2(5.0, 6.0), Color(0.48, 0.39, 0.24, 0.65), 0.7, true)
					draw_line(top_left + Vector2(5.0, 6.0), top_left + Vector2(9.0, 8.0), Color(0.48, 0.39, 0.24, 0.65), 0.7, true)
				WorldGridScript.TerrainType.FRESH_WATER:
					var ripple: float = fmod(time * 5.0 + hash_value * 5.0, 6.0)
					draw_arc(top_left + Vector2(6.0, 6.0), 2.0 + ripple * 0.3, 0.15, PI * 1.7, 8, Color(0.58, 0.86, 0.92, 0.55), 0.7, true)
				_:
					draw_line(top_left + Vector2(2.5, 9.0), top_left + Vector2(3.5, 4.0 + hash_value * 3.0), Color(0.42, 0.58, 0.29), 0.8, true)
					draw_line(top_left + Vector2(8.5, 9.0), top_left + Vector2(7.5, 5.0 + fmod(hash_value * 4.0, 3.0)), Color(0.42, 0.58, 0.29), 0.8, true)

			var food_amount: float = _world.get_food(index)
			if terrain_value != WorldGridScript.TerrainType.OCEAN and terrain_value != WorldGridScript.TerrainType.FRESH_WATER and food_amount > 0.35:
				var food_scale: float = clampf(food_amount / 4.0, 0.35, 1.0)
				var food_center: Vector2 = top_left + Vector2(6.0, 6.5)
				draw_circle(food_center + Vector2(-2.0 * food_scale, 0.0), 1.2 * food_scale, Color(0.96, 0.68, 0.22))
				draw_circle(food_center + Vector2(2.0 * food_scale, -0.8), 1.2 * food_scale, Color(0.90, 0.55, 0.18))
				draw_circle(food_center + Vector2(0.5, 2.1 * food_scale), 1.0 * food_scale, Color(0.98, 0.77, 0.28))

	if _creatures == null:
		return

	for creature in _creatures.creatures:
		if not creature.alive:
			continue
		var center: Vector2 = creature.position * cell_size
		_draw_creature(creature, center)

		if creature.id == _selected_id:
			draw_arc(center, 8.0, 0.0, TAU, 20, Color(0.95, 0.98, 1.0), 1.2)

func _draw_creature(creature: CreatureStateScript, center: Vector2) -> void:
	var size_scale: float = clampf(creature.genome.speed, 0.65, 1.5)
	var body_radius: Vector2 = Vector2(3.4 * size_scale, 4.3 * size_scale)
	var hue: float = fposmod(creature.genome.sex * 0.18 + creature.genome.disease_resistance * 0.31, 1.0)
	var body_color: Color = Color.from_hsv(hue, 0.52, 0.72)
	if creature.disease_remaining > 0.0:
		body_color = body_color.lerp(Color(0.68, 0.58, 0.48), 0.55)

	var body: PackedVector2Array = PackedVector2Array()
	for i in range(24):
		var angle: float = TAU * float(i) / 24.0
		body.append(center + Vector2(cos(angle) * body_radius.x, sin(angle) * body_radius.y))
	draw_colored_polygon(body, body_color)
	draw_polyline(body + PackedVector2Array([body[0]]), body_color.darkened(0.30), 0.7, true)

	var belly: PackedVector2Array = PackedVector2Array()
	for i in range(16):
		var angle: float = TAU * float(i) / 16.0
		belly.append(center + Vector2(cos(angle) * body_radius.x * 0.42, sin(angle) * body_radius.y * 0.48) + Vector2(0.8, 1.1))
	draw_colored_polygon(belly, body_color.lightened(0.28))

	var ear_left: PackedVector2Array = PackedVector2Array([
		center + Vector2(-2.2, -3.0),
		center + Vector2(-5.0, -5.8),
		center + Vector2(-1.2, -5.0),
	])
	var ear_right: PackedVector2Array = PackedVector2Array([
		center + Vector2(2.2, -3.0),
		center + Vector2(5.0, -5.8),
		center + Vector2(1.2, -5.0),
	])
	draw_colored_polygon(ear_left, body_color.darkened(0.12))
	draw_colored_polygon(ear_right, body_color.darkened(0.12))

	var eye_y: float = center.y - 1.0
	draw_circle(center + Vector2(-1.5, eye_y - center.y), 0.65, Color(0.12, 0.10, 0.09))
	draw_circle(center + Vector2(1.5, eye_y - center.y), 0.65, Color(0.12, 0.10, 0.09))

	if creature.mood < 0.35:
		draw_arc(center + Vector2(0.0, 1.4), 1.5, 0.15, PI - 0.15, 6, Color(0.18, 0.12, 0.10), 0.55)
	else:
		draw_arc(center + Vector2(0.0, 1.0), 1.4, PI + 0.15, TAU - 0.15, 6, Color(0.18, 0.12, 0.10), 0.55)

	if creature.resting:
		draw_arc(center + Vector2(0.0, 5.8), 2.2, 0.0, PI, 8, Color(0.95, 0.95, 0.82, 0.75), 0.8)

	if creature.disease_remaining > 0.0:
		draw_arc(center, 6.5, 0.0, TAU, 16, Color(0.58, 0.75, 0.38, 0.85), 0.7)
