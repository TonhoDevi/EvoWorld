class_name TerrainGenerator
extends RefCounted

enum TerrainType {
	OCEAN,
	BEACH,
	GRASS,
	FOREST,
	DRYLAND,
	FRESH_WATER,
	WATER = FRESH_WATER,
}

const SOIL_OCEAN: float = 0.50
const SOIL_BEACH: float = 0.25
const SOIL_GRASS: float = 0.70
const SOIL_FOREST: float = 0.85
const SOIL_DRYLAND: float = 0.20
const SOIL_FRESH_WATER: float = 0.60

const MIN_HEIGHT: float = -1.0
const MAX_HEIGHT: float = 1.0
const SEA_LEVEL: float = 0.0
const DEFAULT_RELIEF_SCALE: float = 1.0
const LOW_RELIEF_SCALE: float = 0.65
const HIGH_RELIEF_SCALE: float = 1.35
const MIN_RELIEF_SCALE: float = 0.35
const MAX_RELIEF_SCALE: float = 1.75
const OCEAN_SURFACE_HEIGHT: float = -0.07
const OCEAN_DEPTH_HEIGHT: float = 0.42
const BEACH_MIN_HEIGHT: float = -0.055
const BEACH_RELIEF_HEIGHT: float = 0.07
const LAND_BASE_HEIGHT: float = 0.025
const LAND_CORE_HEIGHT: float = 0.11
const LAND_MACRO_AMPLITUDE: float = 0.34
const LAND_DETAIL_AMPLITUDE: float = 0.08
const LAND_HILL_AMPLITUDE: float = 0.34
const MACRO_NOISE_FREQUENCY: float = 0.055
const DETAIL_NOISE_FREQUENCY: float = 0.17
const HILL_RADIUS_FACTOR: float = 0.30
const FRESH_WATER_BASIN_HEIGHT_MAX: float = 0.075
const FRESH_WATER_BASIN_SLOPE_MAX: float = 0.18

var width: int = 48
var height: int = 48
var _rng: SeededRandom = SeededRandom.new()

static func derive_soil(p_terrain_type: int) -> float:
	match p_terrain_type:
		TerrainType.BEACH:
			return SOIL_BEACH
		TerrainType.GRASS:
			return SOIL_GRASS
		TerrainType.FOREST:
			return SOIL_FOREST
		TerrainType.DRYLAND:
			return SOIL_DRYLAND
		TerrainType.FRESH_WATER:
			return SOIL_FRESH_WATER
		_:
			return SOIL_OCEAN

static func derive_slope(
	p_height_field: PackedFloat32Array,
	p_width: int,
	p_height: int,
	p_x: int,
	p_y: int
) -> float:
	if (
		p_width <= 0
		or p_height <= 0
		or p_x < 0
		or p_x >= p_width
		or p_y < 0
		or p_y >= p_height
		or p_height_field.size() != p_width * p_height
	):
		return 0.0

	var index: int = p_y * p_width + p_x
	var center_height: float = p_height_field[index]
	if not is_finite(center_height):
		return 0.0

	var maximum_delta: float = 0.0
	if p_x > 0:
		var left_height: float = p_height_field[index - 1]
		if is_finite(left_height):
			maximum_delta = maxf(
				maximum_delta,
				absf(left_height - center_height)
			)
	if p_x + 1 < p_width:
		var right_height: float = p_height_field[index + 1]
		if is_finite(right_height):
			maximum_delta = maxf(
				maximum_delta,
				absf(right_height - center_height)
			)
	if p_y > 0:
		var top_height: float = p_height_field[index - p_width]
		if is_finite(top_height):
			maximum_delta = maxf(
				maximum_delta,
				absf(top_height - center_height)
			)
	if p_y + 1 < p_height:
		var bottom_height: float = p_height_field[index + p_width]
		if is_finite(bottom_height):
			maximum_delta = maxf(
				maximum_delta,
				absf(bottom_height - center_height)
			)
	return maximum_delta

func generate(
	p_width: int,
	p_height: int,
	p_seed: int,
	p_preset: String,
	p_relief_scale: float = DEFAULT_RELIEF_SCALE
) -> Dictionary:
	width = maxi(p_width, 1)
	height = maxi(p_height, 1)

	var relief_scale: float = (
		clampf(p_relief_scale, MIN_RELIEF_SCALE, MAX_RELIEF_SCALE)
		if is_finite(p_relief_scale)
		else DEFAULT_RELIEF_SCALE
	)
	var size: int = width * height
	var terrain: PackedByteArray = PackedByteArray()
	var water: PackedFloat32Array = PackedFloat32Array()
	var food: PackedFloat32Array = PackedFloat32Array()
	var capacity: PackedFloat32Array = PackedFloat32Array()
	var height_field: PackedFloat32Array = PackedFloat32Array()
	var moisture_field: PackedFloat32Array = PackedFloat32Array()
	var temperature_field: PackedFloat32Array = PackedFloat32Array()

	terrain.resize(size)
	water.resize(size)
	food.resize(size)
	capacity.resize(size)
	height_field.resize(size)
	moisture_field.resize(size)
	temperature_field.resize(size)

	for i in range(size):
		terrain[i] = TerrainType.OCEAN
		water[i] = 0.0
		food[i] = 0.0
		capacity[i] = 0.0
		height_field[i] = -0.5
		moisture_field[i] = 0.5
		temperature_field[i] = 22.0

	var ocean_margin: int = clampi(mini(width, height) / 10, 2, 4)
	var field_seed: int = p_seed ^ 0x5DEECE66
	_seed_macro_height_field(
		height_field,
		p_seed,
		ocean_margin,
		relief_scale
	)

	for y in range(height):
		for x in range(width):
			var index: int = y * width + x
			var edge_distance: int = mini(
				mini(x, y),
				mini(width - 1 - x, height - 1 - y)
			)

			var normalized_y: float = float(y) / float(maxi(height - 1, 1))
			var moisture: float = _fbm(
				float(x) * 0.075,
				float(y) * 0.075,
				field_seed ^ 0x1A2B3C4D
			)
			var temperature_variation: float = _fbm(
				float(x) * 0.055 + 41.0,
				float(y) * 0.055 + 17.0,
				field_seed ^ 0x68BC21EC
			)

			moisture_field[index] = moisture
			temperature_field[index] = _get_temperature(
				p_preset,
				normalized_y,
				temperature_variation
			)

			terrain[index] = _classify_base_terrain(
				edge_distance,
				ocean_margin,
				height_field[index],
				derive_slope(height_field, width, height, x, y),
				moisture,
				p_preset
			)

	_paint_forest_regions(terrain, p_seed, p_preset)
	_paint_dryland_regions(terrain, p_seed, p_preset)
	_paint_freshwater_regions(
		terrain,
		water,
		height_field,
		p_seed,
		p_preset
	)
	_ensure_biome_presence(terrain)
	_seed_resources(terrain, capacity, food, p_seed, p_preset)

	return {
		"terrain": terrain,
		"water": water,
		"food": food,
		"capacity": capacity,
		"height": height_field,
		"moisture": moisture_field,
		"temperature": temperature_field,
		"ocean_margin": ocean_margin,
		"relief_scale": relief_scale,
	}

func _classify_base_terrain(
	p_edge_distance: int,
	p_ocean_margin: int,
	p_altitude: float,
	p_slope: float,
	p_moisture: float,
	p_preset: String
) -> int:
	if p_edge_distance < p_ocean_margin:
		return TerrainType.OCEAN
	if p_edge_distance < p_ocean_margin + 2:
		return TerrainType.BEACH

	var altitude: float = _finite_or(p_altitude, SEA_LEVEL)
	var slope_value: float = maxf(_finite_or(p_slope, 0.0), 0.0)
	var dry_threshold: float = 0.38 if p_preset == "desert" else 0.30
	var forest_threshold: float = 0.50 if p_preset == "desert" else 0.58
	var elevation_bias: float = clampf((altitude - 0.12) * 0.15, -0.03, 0.05)
	dry_threshold += elevation_bias
	forest_threshold += maxf(elevation_bias, 0.0)
	forest_threshold += clampf(slope_value * 0.08, 0.0, 0.025)
	if p_moisture < dry_threshold:
		return TerrainType.DRYLAND
	if p_moisture > forest_threshold:
		return TerrainType.FOREST
	return TerrainType.GRASS

func _paint_forest_regions(p_terrain: PackedByteArray, p_seed: int, p_preset: String) -> void:
	_rng = SeededRandom.new(p_seed ^ 0x27D4EB2D)
	var forest_count: int = 1 if p_preset == "desert" else 3
	if p_preset == "rainy":
		forest_count = 4

	var painted: bool = false
	for center_index in range(forest_count):
		var center_x: int = _rng.randi_range(1, maxi(width - 2, 1))
		var center_y: int = _rng.randi_range(1, maxi(height - 2, 1))
		var radius: float = _rng.randf_range(
			float(mini(width, height)) * 0.10,
			float(mini(width, height)) * 0.18
		)

		for y in range(center_y - ceili(radius), center_y + ceili(radius) + 1):
			for x in range(center_x - ceili(radius), center_x + ceili(radius) + 1):
				if not _in_bounds(x, y):
					continue
				var index: int = y * width + x
				if p_terrain[index] == TerrainType.OCEAN or p_terrain[index] == TerrainType.BEACH or p_terrain[index] == TerrainType.FRESH_WATER:
					continue
				if Vector2(x - center_x, y - center_y).length() <= radius:
					if p_terrain[index] == TerrainType.GRASS or p_terrain[index] == TerrainType.DRYLAND:
						p_terrain[index] = TerrainType.FOREST
						painted = true

	if not painted:
		var center_x: int = width / 2
		var center_y: int = height / 2
		for y in range(center_y - 2, center_y + 3):
			for x in range(center_x - 2, center_x + 3):
				if not _in_bounds(x, y):
					continue
				var index: int = y * width + x
				if p_terrain[index] != TerrainType.OCEAN and p_terrain[index] != TerrainType.BEACH:
					p_terrain[index] = TerrainType.FOREST

func _paint_dryland_regions(p_terrain: PackedByteArray, p_seed: int, p_preset: String) -> void:
	_rng = SeededRandom.new(p_seed ^ 0x165667B1)
	var dryland_count: int = 3 if p_preset == "desert" else 1
	for zone_index in range(dryland_count):
		var center_x: int = _rng.randi_range(1, maxi(width - 2, 1))
		var center_y: int = _rng.randi_range(1, maxi(height - 2, 1))
		var radius: float = _rng.randf_range(
			maxf(float(mini(width, height)) * 0.07, 2.5),
			maxf(float(mini(width, height)) * 0.13, 4.0)
		)
		for y in range(center_y - ceili(radius), center_y + ceili(radius) + 1):
			for x in range(center_x - ceili(radius), center_x + ceili(radius) + 1):
				if not _in_bounds(x, y):
					continue
				var index: int = y * width + x
				if p_terrain[index] == TerrainType.GRASS:
					if Vector2(x - center_x, y - center_y).length() <= radius:
						p_terrain[index] = TerrainType.DRYLAND

	for y in range(height):
		for x in range(width):
			var index: int = y * width + x
			if p_terrain[index] == TerrainType.DRYLAND:
				return

	for y in range(height):
		for x in range(width):
			var index: int = y * width + x
			if p_terrain[index] != TerrainType.OCEAN and p_terrain[index] != TerrainType.BEACH and p_terrain[index] != TerrainType.FRESH_WATER:
				for fallback_y in range(maxi(y - 1, 0), mini(y + 2, height)):
					for fallback_x in range(maxi(x - 1, 0), mini(x + 2, width)):
						var fallback_index: int = fallback_y * width + fallback_x
						if p_terrain[fallback_index] != TerrainType.OCEAN and p_terrain[fallback_index] != TerrainType.BEACH and p_terrain[fallback_index] != TerrainType.FRESH_WATER:
							p_terrain[fallback_index] = TerrainType.DRYLAND
				return

func _paint_freshwater_regions(
	p_terrain: PackedByteArray,
	p_water: PackedFloat32Array,
	p_height_field: PackedFloat32Array,
	p_seed: int,
	p_preset: String
) -> void:
	_rng = SeededRandom.new(p_seed ^ 0xD1B54A32)
	var lake_count: int = 2 if p_preset == "desert" else 3
	if p_preset == "rainy":
		lake_count = 4

	var freshwater_painted: bool = false
	var basin_cells: Array[int] = []
	for index in range(p_terrain.size()):
		var terrain_type: int = int(p_terrain[index])
		var x: int = index % width
		var y: int = index / width
		if (
			terrain_type != TerrainType.OCEAN
			and terrain_type != TerrainType.BEACH
			and p_height_field[index] <= FRESH_WATER_BASIN_HEIGHT_MAX
			and derive_slope(
				p_height_field,
				width,
				height,
				x,
				y
			) <= FRESH_WATER_BASIN_SLOPE_MAX
		):
			basin_cells.append(index)

	for lake_index in range(lake_count):
		var min_x: int = clampi(width / 5, 1, maxi(width - 2, 1))
		var max_x: int = clampi(width - width / 5, min_x, maxi(width - 2, 1))
		var min_y: int = clampi(height / 5, 1, maxi(height - 2, 1))
		var max_y: int = clampi(height - height / 5, min_y, maxi(height - 2, 1))
		var center_x: int = _rng.randi_range(min_x, max_x)
		var center_y: int = _rng.randi_range(min_y, max_y)
		if lake_index == 0 and not basin_cells.is_empty():
			var basin_index: int = basin_cells[_rng.randi_range(0, basin_cells.size() - 1)]
			center_x = basin_index % width
			center_y = basin_index / width
		var radius: float = _rng.randf_range(
			maxf(float(mini(width, height)) * 0.055, 2.0),
			maxf(float(mini(width, height)) * 0.105, 3.8)
		)

		for y in range(center_y - ceili(radius), center_y + ceili(radius) + 1):
			for x in range(center_x - ceili(radius), center_x + ceili(radius) + 1):
				if not _in_bounds(x, y):
					continue
				var index: int = y * width + x
				if p_terrain[index] == TerrainType.OCEAN or p_terrain[index] == TerrainType.BEACH:
					continue
				if Vector2(x - center_x, y - center_y).length() <= radius:
					p_terrain[index] = TerrainType.FRESH_WATER
					p_water[index] = 100.0
					freshwater_painted = true

	if not freshwater_painted:
		for y in range(height):
			for x in range(width):
				var index: int = y * width + x
				if p_terrain[index] != TerrainType.OCEAN and p_terrain[index] != TerrainType.BEACH:
					p_terrain[index] = TerrainType.FRESH_WATER
					p_water[index] = 100.0
					return

func _ensure_biome_presence(p_terrain: PackedByteArray) -> void:
	var has_grass: bool = false
	var has_forest: bool = false
	var has_dryland: bool = false
	for value in p_terrain:
		if value == TerrainType.GRASS:
			has_grass = true
		elif value == TerrainType.FOREST:
			has_forest = true
		elif value == TerrainType.DRYLAND:
			has_dryland = true

	if not has_grass:
		_paint_fallback_biome(p_terrain, TerrainType.GRASS)
	if not has_forest:
		_paint_fallback_biome(p_terrain, TerrainType.FOREST)
	if not has_dryland:
		_paint_fallback_biome(p_terrain, TerrainType.DRYLAND)

func _paint_fallback_biome(p_terrain: PackedByteArray, p_biome: int) -> void:
	for y in range(height):
		for x in range(width):
			var index: int = y * width + x
			if p_terrain[index] == TerrainType.OCEAN or p_terrain[index] == TerrainType.BEACH or p_terrain[index] == TerrainType.FRESH_WATER:
				continue
			for fallback_y in range(maxi(y - 1, 0), mini(y + 2, height)):
				for fallback_x in range(maxi(x - 1, 0), mini(x + 2, width)):
					var fallback_index: int = fallback_y * width + fallback_x
					if p_terrain[fallback_index] != TerrainType.OCEAN and p_terrain[fallback_index] != TerrainType.BEACH and p_terrain[fallback_index] != TerrainType.FRESH_WATER:
						p_terrain[fallback_index] = p_biome
			return

func _seed_macro_height_field(
	p_height: PackedFloat32Array,
	p_seed: int,
	p_ocean_margin: int,
	p_relief_scale: float
) -> void:
	var minimum_edge_span: float = float(maxi(mini(width, height) / 2 - p_ocean_margin, 1))
	var hill_center_x: float = float(p_ocean_margin + 2)
	hill_center_x += _hash2(41, 73, p_seed ^ 0xA53A9D5B) * float(
		maxi(width - 2 * (p_ocean_margin + 2), 0)
	)
	var hill_center_y: float = float(p_ocean_margin + 2)
	hill_center_y += _hash2(83, 29, p_seed ^ 0xC13FA9A9) * float(
		maxi(height - 2 * (p_ocean_margin + 2), 0)
	)
	var hill_radius: float = maxf(
		float(mini(width, height)) * HILL_RADIUS_FACTOR,
		4.0
	)
	var field_seed: int = p_seed ^ 0x4D2C8B71

	for y in range(height):
		for x in range(width):
			var index: int = y * width + x
			var edge_distance: int = mini(
				mini(x, y),
				mini(width - 1 - x, height - 1 - y)
			)
			var macro_noise: float = _fbm(
				float(x) * MACRO_NOISE_FREQUENCY + 11.7,
				float(y) * MACRO_NOISE_FREQUENCY - 23.1,
				field_seed
			)
			var detail_noise: float = _fbm(
				float(x) * DETAIL_NOISE_FREQUENCY - 37.0,
				float(y) * DETAIL_NOISE_FREQUENCY + 19.0,
				field_seed ^ 0x7F4A7C15
			)
			var altitude: float = SEA_LEVEL

			if edge_distance < p_ocean_margin:
				var ocean_depth: float = float(p_ocean_margin - edge_distance) / float(
					maxi(p_ocean_margin, 1)
				)
				altitude = (
					OCEAN_SURFACE_HEIGHT
					- ocean_depth * OCEAN_DEPTH_HEIGHT
					+ (detail_noise - 0.5) * 0.025 * p_relief_scale
				)
			elif edge_distance < p_ocean_margin + 2:
				var beach_progress: float = float(
					edge_distance - p_ocean_margin + 1
				) / 2.0
				altitude = (
					BEACH_MIN_HEIGHT
					+ beach_progress * BEACH_RELIEF_HEIGHT
					+ (detail_noise - 0.5) * 0.025 * p_relief_scale
				)
			else:
				var inland_distance: float = float(
					edge_distance - p_ocean_margin - 1
				) / minimum_edge_span
				var island_shape: float = _smooth_unit(
					clampf(inland_distance, 0.0, 1.0)
				)
				var hill_distance: float = Vector2(
					float(x) - hill_center_x,
					float(y) - hill_center_y
				).length()
				var hill_factor: float = clampf(
					1.0 - hill_distance / hill_radius,
					0.0,
					1.0
				)
				hill_factor *= hill_factor
				altitude = LAND_BASE_HEIGHT + p_relief_scale * (
					island_shape * (
						LAND_CORE_HEIGHT
						+ (macro_noise - 0.5) * LAND_MACRO_AMPLITUDE
						+ (detail_noise - 0.5) * LAND_DETAIL_AMPLITUDE
					)
					+ hill_factor * LAND_HILL_AMPLITUDE
				)

			p_height[index] = clampf(altitude, MIN_HEIGHT, MAX_HEIGHT)

func _seed_resources(p_terrain: PackedByteArray, p_capacity: PackedFloat32Array, p_food: PackedFloat32Array, p_seed: int, p_preset: String) -> void:
	_rng = SeededRandom.new(p_seed ^ 0x94D049BB)
	for i in range(p_terrain.size()):
		var density: float = 0.0
		var capacity_value: float = 0.0
		match p_terrain[i]:
			TerrainType.GRASS:
				density = _rng.randf_range(0.15, 0.45)
				capacity_value = _rng.randf_range(4.5, 6.5)
			TerrainType.FOREST:
				density = _rng.randf_range(0.35, 0.75)
				capacity_value = _rng.randf_range(6.5, 9.0)
				if p_preset == "desert":
					capacity_value *= 0.90
			TerrainType.BEACH:
				density = _rng.randf_range(0.02, 0.12)
				capacity_value = _rng.randf_range(0.8, 1.5)
			TerrainType.DRYLAND:
				density = _rng.randf_range(0.02, 0.18)
				capacity_value = _rng.randf_range(1.5, 2.8)
				if p_preset == "desert":
					capacity_value *= 0.85
			TerrainType.FRESH_WATER, TerrainType.OCEAN:
				density = 0.0
				capacity_value = 0.0

		p_capacity[i] = capacity_value
		p_food[i] = clampf(density * capacity_value, 0.0, capacity_value)

func _get_temperature(p_preset: String, p_normalized_y: float, p_variation: float) -> float:
	var baseline: float = 22.0
	if p_preset == "desert":
		baseline = 31.0
	elif p_preset == "rainy":
		baseline = 18.0
	var latitude_effect: float = (0.5 - p_normalized_y) * 4.0
	return baseline + latitude_effect + (p_variation - 0.5) * 3.0

func _fbm(p_x: float, p_y: float, p_seed: int) -> float:
	var value: float = 0.0
	value += _value_noise(p_x, p_y, p_seed) * 0.55
	value += _value_noise(p_x * 2.03 + 9.1, p_y * 2.03 - 7.7, p_seed ^ 0x7F4A7C15) * 0.27
	value += _value_noise(p_x * 4.11 - 4.3, p_y * 4.11 + 12.1, p_seed ^ 0x9E3779B9) * 0.13
	value += _value_noise(p_x * 8.17 + 21.0, p_y * 8.17 - 18.0, p_seed ^ 0x85EBCA77) * 0.05
	return clampf(value, 0.0, 1.0)

func _value_noise(p_x: float, p_y: float, p_seed: int) -> float:
	var x0: int = floori(p_x)
	var y0: int = floori(p_y)
	var tx: float = p_x - float(x0)
	var ty: float = p_y - float(y0)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)

	var top_left: float = _hash2(x0, y0, p_seed)
	var top_right: float = _hash2(x0 + 1, y0, p_seed)
	var bottom_left: float = _hash2(x0, y0 + 1, p_seed)
	var bottom_right: float = _hash2(x0 + 1, y0 + 1, p_seed)

	var top: float = lerpf(top_left, top_right, tx)
	var bottom: float = lerpf(bottom_left, bottom_right, tx)
	return lerpf(top, bottom, ty)

func _hash2(p_x: int, p_y: int, p_seed: int) -> float:
	var hash_value: int = p_seed & 0x7FFFFFFF
	hash_value = (hash_value ^ ((p_x * 374761393) & 0x7FFFFFFF)) & 0x7FFFFFFF
	hash_value = (hash_value ^ ((p_y * 668265263) & 0x7FFFFFFF)) & 0x7FFFFFFF
	hash_value = (hash_value * 1274126177 + 0x5F356495) & 0x7FFFFFFF
	hash_value = (hash_value ^ (hash_value >> 16)) & 0x7FFFFFFF
	return float(hash_value) / 2147483647.0

func _smooth_unit(p_value: float) -> float:
	var value: float = clampf(p_value, 0.0, 1.0)
	return value * value * (3.0 - 2.0 * value)

func _finite_or(p_value: float, p_fallback: float) -> float:
	return p_value if is_finite(p_value) else p_fallback

func _in_bounds(p_x: int, p_y: int) -> bool:
	return p_x >= 0 and p_x < width and p_y >= 0 and p_y < height
