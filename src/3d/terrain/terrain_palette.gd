extends RefCounted

# Cores e "estilos de material" por célula. Os valores por vértice são interpolados
# bilinearmente entre os centros das células, então as transições de bioma e as margens
# da água ficam suaves mesmo com a malha subdividida.

const WorldGridScript = preload("res://src/world/world_grid.gd")
const NoiseScript = preload("res://src/3d/terrain/terrain_noise.gd")
const Biome = preload("res://src/world/biomes/biome_classifier.gd").BiomeType

const BEACH_COLOR := Color("ffda8e")

# Resultado da última chamada a sample(): lido pelo construtor da malha.
var color: Color = Color.WHITE
## Pesos dos materiais: r = relva/serrapilheira, g = seco/rachado, b = rocha, a = neve/geada.
var style: Color = Color(1.0, 0.0, 0.0, 0.0)
var sand: float = 0.0
var moisture: float = 0.5
var temperature: float = 0.5

var _world: WorldGridScript = null
var _seed: int = 4242
var _cell_color: PackedColorArray = PackedColorArray()
var _cell_style: PackedColorArray = PackedColorArray()
var _cell_water: PackedByteArray = PackedByteArray()
var _cell_sand: PackedFloat32Array = PackedFloat32Array()


func configure(p_world: WorldGridScript, p_seed: int) -> void:
	_world = p_world
	_seed = p_seed
	refresh()


## Recalcula as tabelas por célula (barato: uma passada pelo mapa).
func refresh() -> void:
	if _world == null:
		return
	var count: int = _world.width * _world.height
	_cell_color.resize(count)
	_cell_style.resize(count)
	_cell_water.resize(count)
	_cell_sand.resize(count)
	for y: int in range(_world.height):
		for x: int in range(_world.width):
			var index: int = y * _world.width + x
			var terrain_type: int = _world.get_terrain_at(x, y)
			_cell_color[index] = terrain_color(_world, terrain_type, index)
			_cell_style[index] = style_for_cell(_world, terrain_type, index)
			_cell_sand[index] = 1.0 if terrain_type == WorldGridScript.TerrainType.BEACH else 0.0
			_cell_water[index] = (
				1
				if (
					terrain_type == WorldGridScript.TerrainType.OCEAN
					or terrain_type == WorldGridScript.TerrainType.FRESH_WATER
				)
				else 0
			)


## Amostra cor, estilo, areia, umidade e temperatura na posição de grade; devolve a fração de água.
func sample(p_grid_x: float, p_grid_y: float) -> float:
	var fx: float = p_grid_x - 0.5
	var fy: float = p_grid_y - 0.5
	var x0: int = floori(fx)
	var y0: int = floori(fy)
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	var land_color: Color = Color.BLACK
	var water_color: Color = Color.BLACK
	var land_style: Color = Color(0.0, 0.0, 0.0, 0.0)
	var land_sand: float = 0.0
	var land_weight: float = 0.0
	var water_weight: float = 0.0
	var moisture_sum: float = 0.0
	var temperature_sum: float = 0.0
	for corner: int in range(4):
		var cell_x: int = clampi(x0 + (corner & 1), 0, _world.width - 1)
		var cell_y: int = clampi(y0 + (corner >> 1), 0, _world.height - 1)
		var weight: float = (tx if (corner & 1) == 1 else 1.0 - tx)
		weight *= ty if (corner >> 1) == 1 else 1.0 - ty
		if weight <= 0.0:
			continue
		var index: int = cell_y * _world.width + cell_x
		moisture_sum += _world.moisture[index] * weight
		temperature_sum += _world.temperature[index] * weight
		if _cell_water[index] == 1:
			water_color += _cell_color[index] * weight
			water_weight += weight
		else:
			land_color += _cell_color[index] * weight
			land_style += _cell_style[index] * weight
			land_sand += _cell_sand[index] * weight
			land_weight += weight
	moisture = clampf(moisture_sum, 0.0, 1.0)
	temperature = clampf(temperature_sum, 0.0, 1.0)
	var wetness: float = clampf(water_weight, 0.0, 1.0)
	var base: Color
	if land_weight > 0.0001:
		base = land_color / land_weight
		style = land_style / land_weight
		sand = land_sand / land_weight
		if water_weight > 0.0:
			base = base.lerp(BEACH_COLOR, 0.32)
			sand = maxf(sand, smoothstep(0.0, 0.5, wetness) * 0.85)
	else:
		base = water_color / maxf(water_weight, 0.0001)
		style = Color(0.0, 0.0, 0.0, 0.0)
		sand = 0.0
	var broad: float = NoiseScript.smooth_noise2d(
		_seed, p_grid_x * 0.17, p_grid_y * 0.17, 0x7A1C93E5
	) - 0.5
	var fine: float = NoiseScript.smooth_noise2d(_seed, p_grid_x * 2.3, p_grid_y * 2.3, 475) - 0.5
	var variation: float = 0.9975 + broad * 0.21 + fine * 0.06
	color = Color(base.r * variation, base.g * variation, base.b * variation, 1.0)
	return wetness


static func terrain_color(p_world: WorldGridScript, p_terrain_type: int, p_index: int = -1) -> Color:
	if p_terrain_type == WorldGridScript.TerrainType.BEACH:
		return BEACH_COLOR
	if p_index >= 0:
		match p_world.biome_ids[p_index]:
			Biome.TEMPERATE_FOREST:
				return Color("5bb269")
			Biome.GRASSLAND:
				return Color("91d962")
			Biome.SAVANNA:
				return Color("edb653")
			Biome.MARSH, Biome.WETLAND:
				return Color("4ab99a")
			Biome.SEMIARID:
				return Color("e58951")
			Biome.TUNDRA:
				return Color("9cae9b")
			Biome.TAIGA:
				return Color("3c7e68")
			Biome.SWAMP:
				return Color("367a67")
			Biome.STONY_DESERT:
				return Color("bc7a57")
			Biome.TROPICAL_COAST:
				return Color("68bf69")
			Biome.ROCKY_HIGHLANDS:
				var high: float = smoothstep(0.28, 0.53, p_world.height_field[p_index])
				return Color("8ba868").lerp(Color("998391"), high)
			Biome.ALPINE, Biome.COLD:
				return Color("9fb9df").lerp(
					Color("eaf5ff"), smoothstep(0.54, 0.82, p_world.height_field[p_index])
				)
	match p_terrain_type:
		WorldGridScript.TerrainType.OCEAN:
			return Color(0.035, 0.20, 0.34)
		WorldGridScript.TerrainType.FOREST:
			return Color(0.14, 0.43, 0.18)
		WorldGridScript.TerrainType.DRYLAND:
			return Color(0.70, 0.49, 0.22)
		WorldGridScript.TerrainType.FRESH_WATER:
			return Color(0.045, 0.43, 0.61)
		_:
			return Color(0.38, 0.66, 0.26)


static func style_for_cell(p_world: WorldGridScript, p_terrain_type: int, p_index: int) -> Color:
	if p_terrain_type == WorldGridScript.TerrainType.BEACH:
		return Color(0.0, 0.0, 0.0, 0.0)
	var height: float = p_world.height_field[p_index]
	match p_world.biome_ids[p_index]:
		Biome.TEMPERATE_FOREST, Biome.TROPICAL_COAST, Biome.SWAMP:
			return Color(1.0, 0.0, 0.0, 0.0)
		Biome.GRASSLAND, Biome.WETLAND, Biome.MARSH:
			return Color(1.0, 0.1, 0.0, 0.0)
		Biome.SAVANNA:
			return Color(0.25, 0.75, 0.0, 0.0)
		Biome.SEMIARID:
			return Color(0.05, 0.85, 0.1, 0.0)
		Biome.STONY_DESERT:
			return Color(0.0, 0.55, 0.45, 0.0)
		Biome.ROCKY_HIGHLANDS:
			return Color(0.35, 0.0, 0.65, 0.0)
		Biome.TUNDRA:
			return Color(0.4, 0.3, 0.1, 0.2)
		Biome.TAIGA:
			return Color(0.85, 0.0, 0.05, 0.1)
		Biome.COLD:
			return Color(0.2, 0.0, 0.15, 0.65)
		Biome.ALPINE:
			var snow: float = smoothstep(0.5, 0.82, height)
			return Color(0.0, 0.0, 0.4 * (1.0 - snow), 0.6 + 0.4 * snow)
	return Color(1.0, 0.0, 0.0, 0.0)
