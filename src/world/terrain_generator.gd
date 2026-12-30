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

var width: int = 48
var height: int = 48
var _rng: SeededRandom = SeededRandom.new()

func generate(p_width: int, p_height: int, p_seed: int, p_preset: String) -> Dictionary:
	width = maxi(p_width, 1)
	height = maxi(p_height, 1)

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

	for y in range(height):
		for x in range(width):
			var index: int = y * width + x
			var edge_distance: int = mini(
				mini(x, y),
				mini(width - 1 - x, height - 1 - y)
			)

			var normalized_x: float = float(x) / float(maxi(width - 1, 1))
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

			if edge_distance < ocean_margin:
				terrain[index] = TerrainType.OCEAN
			elif edge_distance < ocean_margin + 2:
				terrain[index] = TerrainType.BEACH
			else:
				var dry_threshold: float = 0.38 if p_preset == "desert" else 0.30
				var forest_threshold: float = 0.50 if p_preset == "desert" else 0.58
				if moisture < dry_threshold:
					terrain[index] = TerrainType.DRYLAND
				elif moisture > forest_threshold:
					terrain[index] = TerrainType.FOREST
				else:
					terrain[index] = TerrainType.GRASS

	_paint_forest_regions(terrain, p_seed, p_preset)
	_paint_dryland_regions(terrain, p_seed, p_preset)
	_paint_freshwater_regions(terrain, water, p_seed, p_preset)
	_ensure_biome_presence(terrain)
	_seed_height_field(terrain, height_field, p_seed)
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
	}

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

func _paint_freshwater_regions(p_terrain: PackedByteArray, p_water: PackedFloat32Array, p_seed: int, p_preset: String) -> void:
	_rng = SeededRandom.new(p_seed ^ 0xD1B54A32)
	var lake_count: int = 2 if p_preset == "desert" else 3
	if p_preset == "rainy":
		lake_count = 4

	var freshwater_painted: bool = false
	for lake_index in range(lake_count):
		var min_x: int = clampi(width / 5, 1, maxi(width - 2, 1))
		var max_x: int = clampi(width - width / 5, min_x, maxi(width - 2, 1))
		var min_y: int = clampi(height / 5, 1, maxi(height - 2, 1))
		var max_y: int = clampi(height - height / 5, min_y, maxi(height - 2, 1))
		var center_x: int = _rng.randi_range(min_x, max_x)
		var center_y: int = _rng.randi_range(min_y, max_y)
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

func _seed_height_field(p_terrain: PackedByteArray, p_height: PackedFloat32Array, p_seed: int) -> void:
	for y in range(height):
		for x in range(width):
			var index: int = y * width + x
			var micro_height: float = _value_noise(
				float(x) * 0.19 + 13.0,
				float(y) * 0.19 + 29.0,
				p_seed ^ 0xA4093822
			) - 0.5
			match p_terrain[index]:
				TerrainType.OCEAN:
					p_height[index] = -0.52 + micro_height * 0.035
				TerrainType.BEACH:
					p_height[index] = 0.02 + micro_height * 0.055
				TerrainType.FRESH_WATER:
					p_height[index] = -0.06 + micro_height * 0.025
				TerrainType.FOREST:
					p_height[index] = 0.24 + micro_height * 0.16
				TerrainType.DRYLAND:
					p_height[index] = 0.13 + micro_height * 0.14
				TerrainType.GRASS:
					p_height[index] = 0.18 + micro_height * 0.15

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

func _in_bounds(p_x: int, p_y: int) -> bool:
	return p_x >= 0 and p_x < width and p_y >= 0 and p_y < height
