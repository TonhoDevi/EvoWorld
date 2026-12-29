class_name SensorSystem
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")

func build_observations(
	p_creature: CreatureStateScript,
	p_world: WorldGridScript
) -> PackedFloat32Array:
	var sensors: PackedFloat32Array = PackedFloat32Array()
	sensors.resize(16)

	sensors[0] = clampf(p_creature.energy / 100.0, 0.0, 1.0)
	sensors[1] = clampf(p_creature.hunger / 100.0, 0.0, 1.0)
	sensors[2] = clampf(p_creature.thirst / 100.0, 0.0, 1.0)
	sensors[3] = clampf(p_creature.tiredness / 100.0, 0.0, 1.0)
	sensors[4] = clampf(p_creature.mood, 0.0, 1.0)
	sensors[5] = clampf(p_creature.anxiety, 0.0, 1.0)
	sensors[6] = clampf(p_creature.disease_remaining / 60.0, 0.0, 1.0)
	sensors[7] = clampf(p_creature.age / maxf(p_creature.genome.lifespan, 1.0), 0.0, 1.0)

	var radius: float = 12.0 * p_creature.genome.perception
	var food: Dictionary = _find_nearest_resource(p_creature.position, p_world, radius, false)
	var water: Dictionary = _find_nearest_resource(p_creature.position, p_world, radius, true)

	sensors[8] = clampf(food.get("dx", 0.0), -1.0, 1.0)
	sensors[9] = clampf(food.get("dy", 0.0), -1.0, 1.0)
	sensors[10] = clampf(food.get("distance", 0.0), 0.0, 1.0)
	sensors[11] = clampf(water.get("dx", 0.0), -1.0, 1.0)
	sensors[12] = clampf(water.get("dy", 0.0), -1.0, 1.0)
	sensors[13] = clampf(water.get("distance", 0.0), 0.0, 1.0)
	sensors[14] = clampf(p_creature.shelter, 0.0, 1.0)
	sensors[15] = 1.0 if p_creature.partner_id >= 0 else 0.0
	return sensors

func _find_nearest_resource(
	p_position: Vector2,
	p_world: WorldGridScript,
	p_radius: float,
	p_find_water: bool
) -> Dictionary:
	var nearest_distance: float = INF
	var nearest_delta: Vector2 = Vector2.ZERO

	var min_x: int = maxi(floori(p_position.x - p_radius), 0)
	var max_x: int = mini(floori(p_position.x + p_radius), p_world.width - 1)
	var min_y: int = maxi(floori(p_position.y - p_radius), 0)
	var max_y: int = mini(floori(p_position.y + p_radius), p_world.height - 1)

	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			var index: int = p_world.index_at(x, y)
			var is_match: bool
			if p_find_water:
				is_match = p_world.get_terrain(index) == WorldGridScript.TerrainType.FRESH_WATER
			else:
				is_match = (
					p_world.get_terrain(index) != WorldGridScript.TerrainType.OCEAN
					and p_world.get_terrain(index) != WorldGridScript.TerrainType.FRESH_WATER
					and p_world.get_food(index) > 0.3
				)

			if not is_match:
				continue

			var delta: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5) - p_position
			var distance: float = delta.length()
			if distance < nearest_distance:
				nearest_distance = distance
				nearest_delta = delta

	if nearest_distance == INF:
		return {
			"dx": 0.0,
			"dy": 0.0,
			"distance": 0.0,
		}

	var normalized: Vector2 = (nearest_delta / maxf(p_radius, 1.0)).limit_length(1.0)
	return {
		"dx": normalized.x,
		"dy": normalized.y,
		"distance": clampf(1.0 - nearest_distance / maxf(p_radius, 1.0), 0.0, 1.0),
	}
