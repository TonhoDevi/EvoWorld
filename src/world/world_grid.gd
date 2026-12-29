class_name WorldGrid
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
var terrain: PackedByteArray = PackedByteArray()
var water: PackedFloat32Array = PackedFloat32Array()
var food: PackedFloat32Array = PackedFloat32Array()
var capacity: PackedFloat32Array = PackedFloat32Array()
var _tmp_food: PackedFloat32Array = PackedFloat32Array()
var preset_name: String = "temperate"
var rainfall: float = 1.0
var ambient_temperature: float = 22.0
var ocean_margin: int = 3
var bloom_timer: float = 12.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init(p_width: int = 48, p_height: int = 48, p_seed: int = 1, p_preset: String = "temperate") -> void:
	width = maxi(p_width, 1)
	height = maxi(p_height, 1)
	_rng.seed = p_seed
	preset_name = p_preset
	ocean_margin = clampi(mini(width, height) / 10, 2, 4)

	var size: int = width * height
	terrain.resize(size)
	water.resize(size)
	food.resize(size)
	capacity.resize(size)
	_tmp_food.resize(size)

	for i in range(size):
		terrain[i] = TerrainType.OCEAN
		water[i] = 0.0
		food[i] = 0.0
		capacity[i] = 0.0
		_tmp_food[i] = 0.0

	_generate_seeded_world()

func _generate_seeded_world() -> void:
	for y in range(height):
		for x in range(width):
			var edge_distance: int = mini(
				mini(x, y),
				mini(width - 1 - x, height - 1 - y)
			)
			var index: int = index_at(x, y)

			if edge_distance < ocean_margin:
				terrain[index] = TerrainType.OCEAN
			elif edge_distance < ocean_margin + 2:
				terrain[index] = TerrainType.BEACH
			else:
				terrain[index] = TerrainType.GRASS

	var forest_centers: int = 3 if preset_name != "desert" else 1
	for center_index in range(forest_centers):
		var center_x: int = _rng.randi_range(ocean_margin + 6, width - ocean_margin - 7)
		var center_y: int = _rng.randi_range(ocean_margin + 6, height - ocean_margin - 7)
		var radius: float = _rng.randf_range(mini(width, height) * 0.12, mini(width, height) * 0.20)
		for y in range(center_y - ceili(radius), center_y + ceili(radius) + 1):
			for x in range(center_x - ceili(radius), center_x + ceili(radius) + 1):
				if not in_bounds(x, y):
					continue
				var index: int = index_at(x, y)
				if terrain[index] == TerrainType.GRASS:
					var distance: float = Vector2(x - center_x, y - center_y).length()
					if distance <= radius and _rng.randf() < 0.82:
						terrain[index] = TerrainType.FOREST

	var dryland_count: int = 2 if preset_name == "desert" else 1
	for zone_index in range(dryland_count):
		var center_x: int = _rng.randi_range(ocean_margin + 5, width - ocean_margin - 6)
		var center_y: int = _rng.randi_range(ocean_margin + 5, height - ocean_margin - 6)
		var radius: float = _rng.randf_range(4.0, 7.5)
		for y in range(center_y - ceili(radius), center_y + ceili(radius) + 1):
			for x in range(center_x - ceili(radius), center_x + ceili(radius) + 1):
				if not in_bounds(x, y):
					continue
				var index: int = index_at(x, y)
				if terrain[index] == TerrainType.GRASS:
					if Vector2(x - center_x, y - center_y).length() <= radius:
						terrain[index] = TerrainType.DRYLAND

	_create_freshwater_regions()
	_seed_resources()

func _create_freshwater_regions() -> void:
	var lake_count: int = 3 if preset_name == "temperate" else 2
	for lake_index in range(lake_count):
		var center_x: int = _rng.randi_range(ocean_margin + 5, width - ocean_margin - 6)
		var center_y: int = _rng.randi_range(ocean_margin + 5, height - ocean_margin - 6)
		var radius: float = _rng.randf_range(2.2, 4.2)
		for y in range(center_y - ceili(radius), center_y + ceili(radius) + 1):
			for x in range(center_x - ceili(radius), center_x + ceili(radius) + 1):
				if not in_bounds(x, y):
					continue
				var index: int = index_at(x, y)
				if terrain[index] == TerrainType.OCEAN or terrain[index] == TerrainType.BEACH:
					continue
				if Vector2(x - center_x, y - center_y).length() <= radius:
					terrain[index] = TerrainType.FRESH_WATER
					water[index] = 100.0

func _seed_resources() -> void:
	for i in range(width * height):
		var density: float = 0.0
		var capacity_value: float = 0.0
		match get_terrain(i):
			TerrainType.GRASS:
				density = _rng.randf_range(0.15, 0.45)
				capacity_value = _rng.randf_range(4.5, 6.5)
			TerrainType.FOREST:
				density = _rng.randf_range(0.35, 0.75)
				capacity_value = _rng.randf_range(6.5, 9.0)
			TerrainType.BEACH:
				density = _rng.randf_range(0.02, 0.12)
				capacity_value = _rng.randf_range(0.8, 1.5)
			TerrainType.DRYLAND:
				density = _rng.randf_range(0.02, 0.18)
				capacity_value = _rng.randf_range(1.5, 2.8)
			TerrainType.FRESH_WATER, TerrainType.OCEAN:
				density = 0.0
				capacity_value = 0.0
		capacity[i] = capacity_value
		food[i] = clampf(density * capacity_value, 0.0, capacity_value)

func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < width and y >= 0 and y < height

func index_at(x: int, y: int) -> int:
	return y * width + x

func get_index_at_position(position: Vector2) -> int:
	var x: int = floori(position.x)
	var y: int = floori(position.y)
	if not in_bounds(x, y):
		return -1
	return index_at(x, y)

func get_terrain(index: int) -> int:
	if index < 0 or index >= terrain.size():
		return TerrainType.GRASS
	return terrain[index]

func get_terrain_at(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return TerrainType.GRASS
	return terrain[index_at(x, y)]

func get_water(index: int) -> float:
	if index < 0 or index >= water.size():
		return 0.0
	return water[index]

func get_food(index: int) -> float:
	if index < 0 or index >= food.size():
		return 0.0
	return food[index]

func is_water_at_position(position: Vector2) -> bool:
	var index: int = get_index_at_position(position)
	return index >= 0 and (
		get_terrain(index) == TerrainType.FRESH_WATER
		or get_terrain(index) == TerrainType.OCEAN
	)

func is_ocean_at_position(position: Vector2) -> bool:
	var index: int = get_index_at_position(position)
	return index >= 0 and get_terrain(index) == TerrainType.OCEAN

func is_fresh_water_at_position(position: Vector2) -> bool:
	var index: int = get_index_at_position(position)
	return index >= 0 and get_terrain(index) == TerrainType.FRESH_WATER

func is_walkable_at_position(position: Vector2) -> bool:
	var index: int = get_index_at_position(position)
	if index < 0:
		return false
	return get_terrain(index) != TerrainType.OCEAN and get_terrain(index) != TerrainType.FRESH_WATER

func set_water_at(x: int, y: int, amount: float) -> void:
	if not in_bounds(x, y):
		return

	var index: int = index_at(x, y)
	var clamped_amount: float = clampf(amount, 0.0, 100.0)
	water[index] = clamped_amount

	if clamped_amount > 0.0:
		terrain[index] = TerrainType.FRESH_WATER
	else:
		terrain[index] = TerrainType.GRASS

func remove_water_at(x: int, y: int) -> void:
	set_water_at(x, y, 0.0)

func add_food_at(x: int, y: int, amount: float) -> void:
	if not in_bounds(x, y):
		return
	var index: int = index_at(x, y)
	if terrain[index] == TerrainType.OCEAN or terrain[index] == TerrainType.FRESH_WATER:
		return
	food[index] = clampf(food[index] + maxf(amount, 0.0), 0.0, 10.0)

func consume_food_at_position(position: Vector2, requested_amount: float) -> float:
	var index: int = get_index_at_position(position)
	if index < 0:
		return 0.0

	var amount: float = minf(food[index], maxf(requested_amount, 0.0))
	food[index] -= amount
	return amount

func step(delta: float) -> void:
	var effective_delta: float = maxf(delta, 0.0)
	if effective_delta <= 0.0:
		return

	_tmp_food.fill(0.0)

	for y in range(height):
		for x in range(width):
			var index: int = index_at(x, y)
			if terrain[index] == TerrainType.OCEAN or terrain[index] == TerrainType.FRESH_WATER:
				_tmp_food[index] = 0.0
				continue

			var growth_rate: float = 0.012
			match terrain[index]:
				TerrainType.FOREST:
					growth_rate = 0.020
				TerrainType.GRASS:
					growth_rate = 0.018
				TerrainType.BEACH:
					growth_rate = 0.004
				TerrainType.DRYLAND:
					growth_rate = 0.004

			var regrowth: float = growth_rate * rainfall * effective_delta
			var next_food: float = clampf(food[index] + regrowth * (capacity[index] - food[index]), 0.0, capacity[index])

			var neighbor_sum: float = 0.0
			var neighbor_count: float = 0.0
			for offset in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
				var nx: int = x + offset.x
				var ny: int = y + offset.y
				if not in_bounds(nx, ny):
					continue
				var neighbor_index: int = index_at(nx, ny)
				if terrain[neighbor_index] == TerrainType.OCEAN or terrain[neighbor_index] == TerrainType.FRESH_WATER:
					continue
				neighbor_sum += food[neighbor_index]
				neighbor_count += 1.0

			if neighbor_count > 0.0:
				var neighbor_average: float = neighbor_sum / neighbor_count
				next_food = clampf(
					next_food + (neighbor_average - next_food) * 0.025 * effective_delta,
					0.0,
					capacity[index]
				)

			_tmp_food[index] = next_food

	for i in range(food.size()):
		food[i] = _tmp_food[i]

	bloom_timer -= effective_delta
	if bloom_timer <= 0.0:
		_add_resource_bloom()
		bloom_timer = _rng.randf_range(10.0, 18.0)

func _add_resource_bloom() -> void:
	var center_x: int = _rng.randi_range(ocean_margin + 4, width - ocean_margin - 5)
	var center_y: int = _rng.randi_range(ocean_margin + 4, height - ocean_margin - 5)
	var radius: int = 2
	for y in range(center_y - radius, center_y + radius + 1):
		for x in range(center_x - radius, center_x + radius + 1):
			if not in_bounds(x, y):
				continue
			var index: int = index_at(x, y)
			if terrain[index] == TerrainType.OCEAN or terrain[index] == TerrainType.FRESH_WATER:
				continue
			var distance: float = Vector2(x - center_x, y - center_y).length()
			if distance <= float(radius):
				food[index] = clampf(food[index] + _rng.randf_range(0.8, 1.8), 0.0, capacity[index])
