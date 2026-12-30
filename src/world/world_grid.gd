class_name WorldGrid
extends RefCounted

const TerrainGeneratorScript = preload("res://src/world/terrain_generator.gd")
const SeededRandomScript = preload("res://src/world/seeded_random.gd")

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
var height_field: PackedFloat32Array = PackedFloat32Array()
var moisture: PackedFloat32Array = PackedFloat32Array()
var temperature: PackedFloat32Array = PackedFloat32Array()
var _tmp_food: PackedFloat32Array = PackedFloat32Array()
var preset_name: String = "temperate"
var seed: int = 1
var rainfall: float = 1.0
var ambient_temperature: float = 22.0
var ocean_margin: int = 3
var bloom_timer: float = 12.0
var resource_revision: int = 0
var _rng: SeededRandomScript = SeededRandomScript.new()

func _init(p_width: int = 48, p_height: int = 48, p_seed: int = 1, p_preset: String = "temperate") -> void:
	width = maxi(p_width, 1)
	height = maxi(p_height, 1)
	seed = p_seed & 0x7FFFFFFF
	_rng = SeededRandomScript.new(seed ^ 0x6D2B79F5)
	preset_name = p_preset
	ocean_margin = clampi(mini(width, height) / 10, 2, 4)

	var size: int = width * height
	terrain.resize(size)
	water.resize(size)
	food.resize(size)
	capacity.resize(size)
	height_field.resize(size)
	moisture.resize(size)
	temperature.resize(size)
	_tmp_food.resize(size)

	for i in range(size):
		terrain[i] = TerrainType.OCEAN
		water[i] = 0.0
		food[i] = 0.0
		capacity[i] = 0.0
		height_field[i] = -0.5
		moisture[i] = 0.5
		temperature[i] = 22.0
		_tmp_food[i] = 0.0

	_generate_seeded_world()
	resource_revision = 1

func _generate_seeded_world() -> void:
	var generator: TerrainGeneratorScript = TerrainGeneratorScript.new()
	var generated: Dictionary = generator.generate(width, height, seed, preset_name)
	terrain = generated["terrain"] as PackedByteArray
	water = generated["water"] as PackedFloat32Array
	food = generated["food"] as PackedFloat32Array
	capacity = generated["capacity"] as PackedFloat32Array
	height_field = generated["height"] as PackedFloat32Array
	moisture = generated["moisture"] as PackedFloat32Array
	temperature = generated["temperature"] as PackedFloat32Array
	ocean_margin = int(generated["ocean_margin"])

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

func get_capacity(index: int) -> float:
	if index < 0 or index >= capacity.size():
		return 0.0
	return capacity[index]

func get_capacity_at(x: int, y: int) -> float:
	if not in_bounds(x, y):
		return 0.0
	return capacity[index_at(x, y)]

func get_resource_capacity_at_position(position: Vector2) -> float:
	var index: int = get_index_at_position(position)
	return get_capacity(index)

func get_height_at_position(position: Vector2) -> float:
	if position.x < 0.0 or position.y < 0.0 or position.x > float(width) or position.y > float(height):
		return -0.52
	if height_field.is_empty():
		return -0.52

	var x0: int = clampi(floori(position.x), 0, width - 1)
	var y0: int = clampi(floori(position.y), 0, height - 1)
	var x1: int = mini(x0 + 1, width - 1)
	var y1: int = mini(y0 + 1, height - 1)
	var tx: float = clampf(position.x - float(x0), 0.0, 1.0)
	var ty: float = clampf(position.y - float(y0), 0.0, 1.0)

	var top_left: float = height_field[index_at(x0, y0)]
	var top_right: float = height_field[index_at(x1, y0)]
	var bottom_left: float = height_field[index_at(x0, y1)]
	var bottom_right: float = height_field[index_at(x1, y1)]
	var top: float = lerpf(top_left, top_right, tx)
	var bottom: float = lerpf(bottom_left, bottom_right, tx)
	return lerpf(top, bottom, ty)

func get_moisture_at_position(position: Vector2) -> float:
	var index: int = get_index_at_position(position)
	if index < 0:
		return 0.0
	return moisture[index]

func get_temperature_at_position(position: Vector2) -> float:
	var index: int = get_index_at_position(position)
	if index < 0:
		return ambient_temperature
	return temperature[index]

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
	var previous_terrain: int = terrain[index]
	water[index] = clamped_amount

	if clamped_amount > 0.0:
		terrain[index] = TerrainType.FRESH_WATER
	else:
		terrain[index] = TerrainType.GRASS
		if capacity[index] <= 0.0:
			capacity[index] = 5.0
	if previous_terrain != terrain[index]:
		resource_revision += 1

func remove_water_at(x: int, y: int) -> void:
	set_water_at(x, y, 0.0)

func add_food_at(x: int, y: int, amount: float) -> void:
	if not in_bounds(x, y):
		return
	var index: int = index_at(x, y)
	if terrain[index] == TerrainType.OCEAN or terrain[index] == TerrainType.FRESH_WATER:
		return
	var was_available: bool = food[index] > 0.3
	food[index] = clampf(food[index] + maxf(amount, 0.0), 0.0, capacity[index])
	if was_available != (food[index] > 0.3):
		resource_revision += 1

func consume_food_at_position(position: Vector2, requested_amount: float) -> float:
	var index: int = get_index_at_position(position)
	if index < 0:
		return 0.0

	var amount: float = minf(food[index], maxf(requested_amount, 0.0))
	var was_available: bool = food[index] > 0.3
	food[index] -= amount
	if was_available != (food[index] > 0.3):
		resource_revision += 1
	return amount

func step(delta: float) -> void:
	var effective_delta: float = maxf(delta, 0.0)
	if effective_delta <= 0.0:
		return

	var revision_changes: int = 0

	for y in range(height):
		for x in range(width):
			var index: int = index_at(x, y)
			if terrain[index] == TerrainType.OCEAN or terrain[index] == TerrainType.FRESH_WATER:
				if food[index] > 0.3:
					revision_changes += 1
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
			if x > 0:
				var left_index: int = index - 1
				if terrain[left_index] != TerrainType.OCEAN and terrain[left_index] != TerrainType.FRESH_WATER:
					neighbor_sum += food[left_index]
					neighbor_count += 1.0
			if x + 1 < width:
				var right_index: int = index + 1
				if terrain[right_index] != TerrainType.OCEAN and terrain[right_index] != TerrainType.FRESH_WATER:
					neighbor_sum += food[right_index]
					neighbor_count += 1.0
			if y > 0:
				var top_index: int = index - width
				if terrain[top_index] != TerrainType.OCEAN and terrain[top_index] != TerrainType.FRESH_WATER:
					neighbor_sum += food[top_index]
					neighbor_count += 1.0
			if y + 1 < height:
				var bottom_index: int = index + width
				if terrain[bottom_index] != TerrainType.OCEAN and terrain[bottom_index] != TerrainType.FRESH_WATER:
					neighbor_sum += food[bottom_index]
					neighbor_count += 1.0

			if neighbor_count > 0.0:
				var neighbor_average: float = neighbor_sum / neighbor_count
				next_food = clampf(
					next_food + (neighbor_average - next_food) * 0.025 * effective_delta,
					0.0,
					capacity[index]
				)

			if (food[index] > 0.3) != (next_food > 0.3):
				revision_changes += 1
			_tmp_food[index] = next_food

	var previous_food: PackedFloat32Array = food
	food = _tmp_food
	_tmp_food = previous_food
	resource_revision += revision_changes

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
				var was_available: bool = food[index] > 0.3
				food[index] = clampf(food[index] + _rng.randf_range(0.8, 1.8), 0.0, capacity[index])
				if was_available != (food[index] > 0.3):
					resource_revision += 1
