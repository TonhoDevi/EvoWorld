extends RefCounted

# Clima da ilha: campos de umidade e temperatura e a divisão da terra em grama, mata e terra seca.

const FieldUtils = preload("res://src/world/recipes/terrain_field_utils.gd")
const BiomeClassifierScript = preload("res://src/world/biomes/biome_classifier.gd")

# Preenche umidade e temperatura; a umidade costeira da receita só age em terra firme.
static func fill(
	p_width: int,
	p_grid_height: int,
	p_seed: int,
	p_inland: PackedFloat32Array,
	p_moisture: PackedFloat32Array,
	p_temperature: PackedFloat32Array,
	p_recipe: Dictionary
) -> void:
	var humidity := FieldUtils.noise(p_seed ^ 0x1A2B3C4D, 0.047)
	var warmth := FieldUtils.noise(p_seed ^ 0x68BC21EC, 0.040)
	var moisture_bias: float = float(p_recipe["moisture_bias"])
	var moisture_amplitude: float = float(p_recipe["moisture_amplitude"])
	var coastal_moisture: float = float(p_recipe["coastal_moisture"])
	var coastal_reach: float = maxf(2.0, 0.22 * float(mini(p_width, p_grid_height)))
	var temperature_base: float = float(p_recipe["temperature_base"])
	var temperature_gradient: float = float(p_recipe["temperature_gradient"])
	var temperature_noise: float = float(p_recipe["temperature_noise"])
	for y in range(p_grid_height):
		var normalized_y: float = float(y) / float(maxi(p_grid_height - 1, 1))
		for x in range(p_width):
			var index: int = y * p_width + x
			var wetness: float = 0.50 + moisture_bias + moisture_amplitude * humidity.get_noise_2d(x, y)
			if coastal_moisture != 0.0 and p_inland[index] > 0.0:
				wetness += coastal_moisture * (1.0 - smoothstep(1.0, coastal_reach, p_inland[index]))
			p_moisture[index] = clampf(wetness, 0.0, 1.0)
			p_temperature[index] = (
				temperature_base
				+ (0.5 - normalized_y) * temperature_gradient
				+ warmth.get_noise_2d(x, y) * temperature_noise
			)

# Esfria por altitude e converte GRASS em DRYLAND/FOREST conforme a umidade.
static func settle_land(
	p_terrain: PackedByteArray,
	p_moisture: PackedFloat32Array,
	p_temperature: PackedFloat32Array,
	p_height_field: PackedFloat32Array,
	p_recipe: Dictionary
) -> void:
	# Small islands can sample only a humid patch of the noise field.
	# Stretch its dry tail without drying lake banks or changing the forest threshold.
	var driest: float = 1.0
	for i in range(p_terrain.size()):
		if p_terrain[i] == TerrainGenerator.TerrainType.GRASS:
			driest = minf(driest, p_moisture[i])
	var dry_limit: float = BiomeClassifierScript.SEMIARID_MOISTURE_MAX
	var forest_limit: float = BiomeClassifierScript.FOREST_MOISTURE_MIN
	var stretch_dry_tail: bool = bool(p_recipe["dry_tail_stretch"])
	var lapse: float = float(p_recipe["temperature_lapse"])
	for i in range(p_terrain.size()):
		if p_terrain[i] != TerrainGenerator.TerrainType.GRASS:
			continue
		if stretch_dry_tail and driest > dry_limit and p_moisture[i] < forest_limit:
			p_moisture[i] = remap(p_moisture[i], driest, forest_limit, dry_limit * 0.8, forest_limit)
		p_temperature[i] -= lapse * maxf(p_height_field[i] - 0.10, 0.0)
		if p_moisture[i] <= dry_limit:
			p_terrain[i] = TerrainGenerator.TerrainType.DRYLAND
		elif p_moisture[i] >= forest_limit:
			p_terrain[i] = TerrainGenerator.TerrainType.FOREST
