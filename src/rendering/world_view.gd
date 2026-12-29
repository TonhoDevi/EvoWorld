class_name WorldView
extends Node2D

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")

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

	for y in range(_world.height):
		for x in range(_world.width):
			var index: int = _world.index_at(x, y)
			var rect: Rect2 = Rect2(
				Vector2(float(x), float(y)) * cell_size,
				Vector2(cell_size, cell_size)
			)
			var color: Color

			match _world.get_terrain(index):
				WorldGridScript.TerrainType.OCEAN:
					color = Color(0.10, 0.36, 0.58)
				WorldGridScript.TerrainType.BEACH:
					color = Color(0.78, 0.70, 0.48)
				WorldGridScript.TerrainType.FOREST:
					color = Color(0.25, 0.48, 0.24)
				WorldGridScript.TerrainType.DRYLAND:
					color = Color(0.66, 0.58, 0.38)
				WorldGridScript.TerrainType.FRESH_WATER:
					color = Color(0.16, 0.50, 0.68)
				_:
					color = Color(0.55, 0.68, 0.38)

			if daylight < 0.55:
				color = color.lerp(Color(0.08, 0.10, 0.20), 1.0 - daylight)

			draw_rect(rect, color)

			if _world.get_terrain(index) != WorldGridScript.TerrainType.WATER:
				var food_amount: float = _world.get_food(index)
				if food_amount > 0.3:
					var food_radius: float = clampf(cell_size * 0.12 * food_amount, 1.0, 3.5)
					draw_circle(
						Vector2(float(x) + 0.5, float(y) + 0.5) * cell_size,
						food_radius,
						Color(0.95, 0.78, 0.25)
					)

			if _world.get_terrain(index) == WorldGridScript.TerrainType.WATER:
				var water_amount: float = _world.get_water(index)
				if water_amount > 0.0:
					draw_rect(
						Rect2(
							Vector2(float(x) * cell_size + 2.0, float(y) * cell_size + 8.0),
							Vector2(cell_size - 4.0, 1.5)
						),
						Color(0.55, 0.78, 0.95, 0.55)
					)

	if _creatures == null:
		return

	for creature in _creatures.creatures:
		if not creature.alive:
			continue
		var center: Vector2 = creature.position * cell_size
		var creature_radius: float = 4.2
		var body_color: Color = Color(0.72, 0.32, 0.18)
		draw_circle(center, creature_radius, body_color)
		draw_circle(center + Vector2(-1.5, -1.5), 1.2, Color(0.95, 0.82, 0.55))

		if creature.id == _selected_id:
			draw_arc(center, 7.0, 0.0, TAU, 20, Color.WHITE, 1.5)
