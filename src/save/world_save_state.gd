class_name WorldSaveState
extends RefCounted

static func capture(p_world: Variant) -> Dictionary:
	if p_world == null:
		return {}

	var terrain: Array = []
	for value in p_world.terrain:
		terrain.append(int(value))
	var previous_land_terrain: Array = _capture_int_array(
		p_world,
		"previous_land_terrain"
	)

	var water: Array = _capture_float_array(p_world.water)
	var food: Array = _capture_float_array(p_world.food)
	var capacity: Array = _capture_float_array(p_world.capacity)
	var base_capacity: Array = _capture_optional_float_array(p_world, "base_capacity")
	var height_field: Array = _capture_optional_float_array(p_world, "height_field")
	var moisture: Array = _capture_optional_float_array(p_world, "moisture")
	var temperature: Array = _capture_optional_float_array(p_world, "temperature")

	var seed_value: Variant = p_world.get("seed")
	var seed_text: String = str(seed_value) if seed_value != null else "0"
	var state: Dictionary = {
		"width": int(p_world.width),
		"height": int(p_world.height),
		"preset": str(p_world.preset_name),
		"seed": seed_text,
		"terrain": terrain,
		"previous_land_terrain": previous_land_terrain,
		"water": water,
		"food": food,
		"capacity": capacity,
		"base_capacity": base_capacity,
		"rainfall": float(p_world.rainfall),
		"ambient_temperature": float(p_world.ambient_temperature),
		"ocean_margin": int(p_world.ocean_margin),
		"bloom_timer": float(p_world.bloom_timer),
		"resource_revision": int(p_world.resource_revision),
		"height_field": height_field,
		"moisture": moisture,
		"temperature": temperature,
	}
	state["rng"] = _capture_rng(p_world._rng, seed_text)
	return state

static func capture_world(p_world: Variant) -> Dictionary:
	return capture(p_world)

static func restore(p_world: Variant, p_data: Dictionary) -> bool:
	if p_world == null or p_data.is_empty():
		return false

	var width: int = _variant_int(p_data.get("width", p_world.width), p_world.width)
	var height: int = _variant_int(p_data.get("height", p_world.height), p_world.height)
	width = maxi(width, 1)
	height = maxi(height, 1)
	var expected_size: int = width * height
	var terrain_data: Array = p_data.get("terrain", [])
	var water_data: Array = p_data.get("water", [])
	var food_data: Array = p_data.get("food", [])
	var capacity_data: Array = p_data.get("capacity", [])
	var previous_land_terrain_data: Array = p_data.get(
		"previous_land_terrain",
		[]
	)
	if terrain_data.size() != expected_size:
		return false
	if water_data.size() != expected_size:
		return false
	if food_data.size() != expected_size:
		return false
	if capacity_data.size() != expected_size:
		return false
	if previous_land_terrain_data.size() != expected_size:
		return false

	p_world.width = width
	p_world.height = height
	p_world.preset_name = str(p_data.get("preset", "temperate"))
	p_world.rainfall = float(p_data.get("rainfall", 1.0))
	p_world.ambient_temperature = float(p_data.get("ambient_temperature", 22.0))
	p_world.ocean_margin = _variant_int(p_data.get("ocean_margin", p_world.ocean_margin), p_world.ocean_margin)
	p_world.bloom_timer = float(p_data.get("bloom_timer", 12.0))
	p_world.resource_revision = maxi(
		maxi(_variant_int(p_data.get("resource_revision", 0), 0), p_world.resource_revision) + 1,
		1
	)
	p_world.terrain_revision = maxi(int(p_world.terrain_revision), 0) + 1
	p_world.water_revision = maxi(int(p_world.water_revision), 0) + 1
	p_world.food_revision = maxi(int(p_world.food_revision), 0) + 1
	var world_seed_value: Variant = p_world.get("seed")
	if world_seed_value != null:
		p_world.set("seed", _variant_int(p_data.get("seed", world_seed_value), int(world_seed_value)))

	p_world.terrain.resize(expected_size)
	p_world.previous_land_terrain.resize(expected_size)
	p_world.water.resize(expected_size)
	p_world.food.resize(expected_size)
	p_world.capacity.resize(expected_size)
	p_world._tmp_food.resize(expected_size)
	if p_world.get("height_field") != null:
		p_world.height_field.resize(expected_size)
	if p_world.get("moisture") != null:
		p_world.moisture.resize(expected_size)
	if p_world.get("temperature") != null:
		p_world.temperature.resize(expected_size)

	for i in range(expected_size):
		p_world.terrain[i] = int(terrain_data[i])
		p_world.previous_land_terrain[i] = int(previous_land_terrain_data[i])
		p_world.water[i] = float(water_data[i])
		p_world.food[i] = float(food_data[i])
		p_world.capacity[i] = float(capacity_data[i])
	if p_world.has_method("get_index_at_position"):
		_restore_optional_float_array(p_world, "height_field", p_data.get("height_field", []), expected_size)
		_restore_optional_float_array(p_world, "moisture", p_data.get("moisture", []), expected_size)
		_restore_optional_float_array(p_world, "temperature", p_data.get("temperature", []), expected_size)

	p_world._tmp_food.fill(0.0)
	_restore_optional_float_array(
		p_world,
		"base_capacity",
		p_data.get("base_capacity", capacity_data),
		expected_size
	)
	if p_world.has_method("recompute_biome_fields"):
		p_world.call("recompute_biome_fields")
	_restore_rng(p_world._rng, p_data.get("rng", {}))
	return true

static func restore_world(p_world: Variant, p_data: Dictionary) -> bool:
	return restore(p_world, p_data)

static func _capture_float_array(p_values: Variant) -> Array:
	var result: Array = []
	for value in p_values:
		result.append(float(value))
	return result

static func _capture_int_array(p_world: Variant, p_name: String) -> Array:
	var values: Variant = p_world.get(p_name)
	var result: Array = []
	if values == null:
		return result
	for value in values:
		result.append(int(value))
	return result

static func _capture_rng(p_rng: Variant, p_default_seed: String = "0") -> Dictionary:
	var seed_text: String = p_default_seed
	var state_text: String = "0"
	if p_rng != null:
		if not p_rng.has_method("reseed"):
			var seed_value: Variant = p_rng.get("seed")
			if seed_value != null:
				seed_text = str(seed_value)
		var state_value: Variant = p_rng.get("state")
		if state_value != null:
			state_text = str(state_value)
	return {
		"seed": seed_text,
		"state": state_text,
	}

static func _restore_rng(p_rng: Variant, p_data: Dictionary) -> void:
	if p_rng == null:
		return
	var seed: int = _variant_int(p_data.get("seed", 0), 0)
	var state: int = _variant_int(p_data.get("state", 0), 0)
	if p_rng.has_method("reseed"):
		p_rng.reseed(seed)
	p_rng.set("state", state)
	if not p_rng.has_method("reseed"):
		p_rng.set("seed", seed)

static func _capture_optional_float_array(p_world: Variant, p_name: String) -> Array:
	var values: Variant = p_world.get(p_name)
	if values == null:
		return []
	var result: Array = []
	for value in values:
		result.append(float(value))
	return result

static func _restore_optional_float_array(p_world: Variant, p_name: String, p_data: Array, p_expected_size: int) -> void:
	if p_world.get(p_name) == null:
		return
	var values: PackedFloat32Array = PackedFloat32Array()
	values.resize(p_expected_size)
	values.fill(0.0)
	for i in range(mini(p_data.size(), p_expected_size)):
		values[i] = float(p_data[i])
	p_world.set(p_name, values)

static func _variant_int(p_value: Variant, p_default: int) -> int:
	match typeof(p_value):
		TYPE_INT:
			return int(p_value)
		TYPE_FLOAT:
			return int(p_value)
		TYPE_STRING:
			var text: String = str(p_value)
			if text.is_valid_int():
				return int(text)
	return p_default
