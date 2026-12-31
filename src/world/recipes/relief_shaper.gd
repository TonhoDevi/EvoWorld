extends RefCounted

# Relevo da ilha: praia, planície costeira, maciços e cristas, moldados pelos parâmetros da receita.

const FieldUtils = preload("res://src/world/recipes/terrain_field_utils.gd")

# Marca praia/grama em p_terrain e preenche p_height_field nas células de terra.
static func seed_relief(
	p_width: int,
	p_grid_height: int,
	p_terrain: PackedByteArray,
	p_height_field: PackedFloat32Array,
	p_inland: PackedFloat32Array,
	p_seed: int,
	p_relief_scale: float,
	p_recipe: Dictionary
) -> void:
	var center := Vector2(p_width - 1, p_grid_height - 1) * 0.5
	var span: float = float(mini(p_width, p_grid_height))
	var uplift := FieldUtils.noise(p_seed ^ 0x4D2C8B71, 1.75 / span)
	var folds := FieldUtils.noise(p_seed ^ 0x7F4A7C15, 2.7 / span)
	var coastal_rise: float = float(p_recipe["coastal_rise"])
	var coastal_plain: float = float(p_recipe["coastal_plain"])
	var massif_exponent: float = float(p_recipe["massif_exponent"])
	var ridge_floor: float = float(p_recipe["ridge_floor"])
	var ridge_gain: float = float(p_recipe["ridge_gain"])
	var basin: float = float(p_recipe["basin"])
	var highest: float = 0.001
	for i in range(p_inland.size()):
		if p_inland[i] == 0.0:
			p_height_field[i] = minf(p_height_field[i], TerrainGenerator.OCEAN_SURFACE_HEIGHT)
			continue
		if p_inland[i] == 1.0:
			p_terrain[i] = TerrainGenerator.TerrainType.BEACH
			p_height_field[i] = TerrainGenerator.BEACH_HEIGHT
			continue
		p_terrain[i] = TerrainGenerator.TerrainType.GRASS
		var point := Vector2(i % p_width, i / p_width)
		var massif: float = 0.50 + 0.65 * uplift.get_noise_2dv(point)
		var ridge: float = 1.0 - absf(folds.get_noise_2dv(point))
		# A coastal plain keeps the first land cells flat and at the base height.
		var rise: float = smoothstep(
			1.0 + coastal_plain,
			maxf(6.0, coastal_rise * span) + coastal_plain,
			p_inland[i]
		)
		var massif_weight: float = (
			massif * massif
			if massif_exponent == 2.0
			else pow(absf(massif), massif_exponent)
		)
		p_height_field[i] = rise * (0.04 + massif_weight * (ridge_floor + ridge_gain * ridge * ridge))
		if basin > 0.0:
			# A shallow bowl in the middle with a raised rim keeps water scarce and rock exposed.
			var radial: float = (point - center).length() / (0.5 * span)
			p_height_field[i] *= lerpf(1.0 - basin, 1.0 + 0.5 * basin, smoothstep(0.15, 0.85, radial))
		highest = maxf(highest, p_height_field[i])

	var land_base: float = TerrainGenerator.LAND_BASE_HEIGHT
	var peak: float = 0.90 + 0.10 * uplift.get_noise_2dv(center)
	var ridges := PackedFloat32Array()
	ridges.resize(p_height_field.size())
	for i in range(p_inland.size()):
		if p_terrain[i] == TerrainGenerator.TerrainType.GRASS:
			var relief: float = p_height_field[i] / highest * (peak - land_base)
			ridges[i] = -minf(TerrainGenerator.MAX_HEIGHT, land_base + p_relief_scale * relief)
	# Widen the ridges before carving lakes so narrow summits are not clipped.
	FieldUtils.limit_steps(ridges, p_width, TerrainGenerator.MAX_GENERATED_STEP)
	for i in range(p_height_field.size()):
		if p_terrain[i] == TerrainGenerator.TerrainType.GRASS:
			p_height_field[i] = -ridges[i]
