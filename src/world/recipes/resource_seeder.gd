extends RefCounted

# Alimento: capacidade por terreno e estoque inicial, escalados pelos fatores da receita.

# Capacidade de cada célula de terra e comida inicial (densidade × capacidade).
static func seed_resources(
	p_terrain: PackedByteArray,
	p_capacity: PackedFloat32Array,
	p_food: PackedFloat32Array,
	p_seed: int,
	p_recipe: Dictionary
) -> void:
	var rng := SeededRandom.new(p_seed ^ 0x94D049BB)
	var food_density: float = float(p_recipe["food_density"])
	var grass_factor: float = float(p_recipe["capacity_grass"])
	var forest_factor: float = float(p_recipe["capacity_forest"])
	var beach_factor: float = float(p_recipe["capacity_beach"])
	var dryland_factor: float = float(p_recipe["capacity_dryland"])
	for i in range(p_terrain.size()):
		var density: float = 0.0
		var capacity_value: float = 0.0
		match p_terrain[i]:
			TerrainGenerator.TerrainType.GRASS:
				density = rng.randf_range(0.15, 0.45)
				capacity_value = rng.randf_range(4.5, 6.5)
				if grass_factor != 1.0:
					capacity_value *= grass_factor
			TerrainGenerator.TerrainType.FOREST:
				density = rng.randf_range(0.35, 0.75)
				capacity_value = rng.randf_range(6.5, 9.0)
				if forest_factor != 1.0:
					capacity_value *= forest_factor
			TerrainGenerator.TerrainType.BEACH:
				density = rng.randf_range(0.02, 0.12)
				capacity_value = rng.randf_range(0.8, 1.5)
				if beach_factor != 1.0:
					capacity_value *= beach_factor
			TerrainGenerator.TerrainType.DRYLAND:
				density = rng.randf_range(0.02, 0.18)
				capacity_value = rng.randf_range(1.5, 2.8)
				if dryland_factor != 1.0:
					capacity_value *= dryland_factor

		capacity_value = minf(capacity_value, TerrainGenerator.MAX_RESOURCE_CAPACITY)
		if food_density != 1.0:
			density *= food_density
		p_capacity[i] = capacity_value
		p_food[i] = clampf(density * capacity_value, 0.0, capacity_value)
