extends RefCounted

# Silhueta da ilha: distância à costa de cada célula, com raio e irregularidade vindos da receita.

const FieldUtils = preload("res://src/world/recipes/terrain_field_utils.gd")

# Preenche o relevo do oceano em p_height_field e devolve a distância à costa (0 no mar).
static func distances(
	p_width: int,
	p_grid_height: int,
	p_height_field: PackedFloat32Array,
	p_seed: int,
	p_ocean_margin: int,
	p_recipe: Dictionary
) -> PackedFloat32Array:
	var center := Vector2(p_width - 1, p_grid_height - 1) * 0.5
	var radii := Vector2(p_width, p_grid_height) * 0.5 - Vector2.ONE * p_ocean_margin
	var inland := PackedFloat32Array()
	inland.resize(p_height_field.size())
	if radii.x <= 0.0 or radii.y <= 0.0:
		p_height_field.fill(TerrainGenerator.OCEAN_SURFACE_HEIGHT)
		return inland
	# O raio da costa nunca passa de 1.0, então a terra mantém distância da borda.
	var coast_radius: float = float(p_recipe["coast_radius"])
	var coast_irregularity: float = float(p_recipe["coast_irregularity"])
	var coast := FieldUtils.noise(p_seed ^ 0x165667B1, float(p_recipe["coast_frequency"]))
	coast.fractal_octaves = 2
	for y in range(p_grid_height):
		for x in range(p_width):
			var index: int = y * p_width + x
			var offset: Vector2 = (Vector2(x, y) - center) / radii
			var radius: float = coast_radius + coast_irregularity * tanh(3.5 * coast.get_noise_2dv(offset))
			var depth: float = offset.length() - radius
			if depth >= 0.0:
				p_height_field[index] = (
					TerrainGenerator.OCEAN_SURFACE_HEIGHT
					- TerrainGenerator.OCEAN_DEPTH_HEIGHT * smoothstep(0.0, 0.65, depth)
				)
	# A narrow headland can be cut off by rasterization. Keep only land
	# connected to the core by cardinal steps, just like ground navigation.
	var pending: Array[int] = [(p_grid_height / 2) * p_width + p_width / 2]
	var neighbors: Array[int] = [-1, 1, -p_width, p_width]
	while not pending.is_empty():
		var index: int = pending.pop_back()
		if inland[index] != 0.0 or p_height_field[index] < TerrainGenerator.SEA_LEVEL:
			continue
		inland[index] = INF
		for step: int in neighbors:
			pending.append(index + step)
	FieldUtils.limit_steps(inland, p_width, 1.0)
	return inland
