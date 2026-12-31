class_name WorldGrid
extends RefCounted

const TerrainGeneratorScript = preload("res://src/world/terrain_generator.gd")
const SeededRandomScript = preload("res://src/world/seeded_random.gd")
const BiomeClassifierScript = preload("res://src/world/biomes/biome_classifier.gd")
const BiomeDefinitionScript = preload("res://src/world/biomes/biome_definition.gd")
const HabitatLayoutScript = preload("res://src/world/habitat_layout.gd")
const WorldRecipeScript = preload("res://src/world/world_recipe.gd")

# Ocean cells are deliberately ignored by the biome registry and use this sentinel.
const OCEAN_BIOME_ID: int = -1
const NO_PREVIOUS_LAND_TERRAIN: int = -1
const MAX_RESOURCE_CAPACITY: float = 9.0
const DEFAULT_RESTORED_LAND_CAPACITY: float = 5.0
const MIN_TERRAIN_HEIGHT: float = -1.0
const MAX_TERRAIN_HEIGHT: float = 1.0
const MAX_WALKABLE_SLOPE: float = 0.28
const TERRAIN_HEIGHT_EPSILON: float = 0.000001
# Preserve terrain density as the baseline while allowing a bounded biome correction.
const BIOME_CAPACITY_EFFECT_WEIGHT: float = 0.25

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
var previous_land_terrain: PackedInt32Array = PackedInt32Array()
var water: PackedFloat32Array = PackedFloat32Array()
var food: PackedFloat32Array = PackedFloat32Array()
var capacity: PackedFloat32Array = PackedFloat32Array()
var base_capacity: PackedFloat32Array = PackedFloat32Array()
var height_field: PackedFloat32Array = PackedFloat32Array()
var moisture: PackedFloat32Array = PackedFloat32Array()
var temperature: PackedFloat32Array = PackedFloat32Array()
var biome_ids: PackedInt32Array = PackedInt32Array()
var soil: PackedFloat32Array = PackedFloat32Array()
var slope: PackedFloat32Array = PackedFloat32Array()
var biome_resource_multiplier: PackedFloat32Array = PackedFloat32Array()
var biome_vegetation_multiplier: PackedFloat32Array = PackedFloat32Array()
var biome_shelter_multiplier: PackedFloat32Array = PackedFloat32Array()
# Shelter remains a world-domain capacity factor until creature behavior consumes it.
var shelter_capacity: PackedFloat32Array = PackedFloat32Array()
var walkability: PackedFloat32Array = PackedFloat32Array()
var habitat_layout: HabitatLayoutScript = HabitatLayoutScript.new()
var _tmp_food: PackedFloat32Array = PackedFloat32Array()
var preset_name: String = "temperate"
var seed: int = 1
var rainfall: float = 1.0
var ambient_temperature: float = 22.0
var ocean_margin: int = 3
var relief_scale: float = TerrainGeneratorScript.DEFAULT_RELIEF_SCALE
var bloom_timer: float = 12.0
var resource_revision: int = 0
var terrain_revision: int = 0
var water_revision: int = 0
var food_revision: int = 0
var _rng: SeededRandomScript = SeededRandomScript.new()

func _init(
	p_width: int = 48,
	p_height: int = 48,
	p_seed: int = 1,
	p_preset: String = "temperate",
	p_relief_scale: float = TerrainGeneratorScript.DEFAULT_RELIEF_SCALE
) -> void:
	width = maxi(p_width, 1)
	height = maxi(p_height, 1)
	seed = p_seed & 0x7FFFFFFF
	_rng = SeededRandomScript.new(seed ^ 0x6D2B79F5)
	preset_name = p_preset
	ocean_margin = clampi(mini(width, height) / 10, 2, 4)
	relief_scale = (
		clampf(
			p_relief_scale,
			TerrainGeneratorScript.MIN_RELIEF_SCALE,
			TerrainGeneratorScript.MAX_RELIEF_SCALE
		)
		if is_finite(p_relief_scale)
		else TerrainGeneratorScript.DEFAULT_RELIEF_SCALE
	)

	var size: int = width * height
	terrain.resize(size)
	previous_land_terrain.resize(size)
	water.resize(size)
	food.resize(size)
	capacity.resize(size)
	base_capacity.resize(size)
	height_field.resize(size)
	moisture.resize(size)
	temperature.resize(size)
	biome_ids.resize(size)
	soil.resize(size)
	slope.resize(size)
	biome_resource_multiplier.resize(size)
	biome_vegetation_multiplier.resize(size)
	biome_shelter_multiplier.resize(size)
	shelter_capacity.resize(size)
	walkability.resize(size)
	_tmp_food.resize(size)

	for i in range(size):
		terrain[i] = TerrainType.OCEAN
		previous_land_terrain[i] = NO_PREVIOUS_LAND_TERRAIN
		water[i] = 0.0
		food[i] = 0.0
		capacity[i] = 0.0
		base_capacity[i] = 0.0
		height_field[i] = -0.5
		moisture[i] = 0.5
		temperature[i] = 22.0
		biome_ids[i] = OCEAN_BIOME_ID
		soil[i] = TerrainGeneratorScript.SOIL_OCEAN
		slope[i] = 0.0
		biome_resource_multiplier[i] = 0.0
		biome_vegetation_multiplier[i] = 0.0
		biome_shelter_multiplier[i] = 0.0
		shelter_capacity[i] = 0.0
		walkability[i] = 0.0
		_tmp_food[i] = 0.0

	_generate_seeded_world()
	habitat_layout.rebuild(self)
	resource_revision = 1
	terrain_revision = 1
	water_revision = 1
	food_revision = 1

func _generate_seeded_world() -> void:
	var generator: TerrainGeneratorScript = TerrainGeneratorScript.new()
	var generated: Dictionary = generator.generate(
		width,
		height,
		seed,
		preset_name,
		relief_scale
	)
	var generated_capacity: PackedFloat32Array = generated["capacity"] as PackedFloat32Array
	terrain = generated["terrain"] as PackedByteArray
	water = generated["water"] as PackedFloat32Array
	food = generated["food"] as PackedFloat32Array
	base_capacity = generated_capacity.duplicate()
	capacity = generated_capacity.duplicate()
	height_field = generated["height"] as PackedFloat32Array
	moisture = generated["moisture"] as PackedFloat32Array
	temperature = generated["temperature"] as PackedFloat32Array
	ocean_margin = int(generated["ocean_margin"])
	previous_land_terrain.resize(width * height)
	previous_land_terrain.fill(NO_PREVIOUS_LAND_TERRAIN)
	for index in range(terrain.size()):
		if terrain[index] == TerrainType.FRESH_WATER:
			previous_land_terrain[index] = TerrainType.GRASS
	_tmp_food.resize(width * height)
	_tmp_food.fill(0.0)
	_rebuild_biome_fields()

func recompute_biome_fields() -> bool:
	var changed: bool = _rebuild_biome_fields()
	if changed:
		resource_revision += 1
		terrain_revision += 1
		habitat_layout.rebuild(self)
	return changed

func _rebuild_biome_fields() -> bool:
	var expected_size: int = width * height
	var changed: bool = _resize_biome_fields(expected_size)
	for index in range(expected_size):
		changed = _recompute_biome_cell(index) or changed
	return changed

func _resize_biome_fields(p_expected_size: int) -> bool:
	var changed: bool = false
	if previous_land_terrain.size() != p_expected_size:
		previous_land_terrain.resize(p_expected_size)
		previous_land_terrain.fill(NO_PREVIOUS_LAND_TERRAIN)
		changed = true
	if base_capacity.size() != p_expected_size:
		base_capacity.resize(p_expected_size)
		changed = true
	if biome_ids.size() != p_expected_size:
		biome_ids.resize(p_expected_size)
		changed = true
	if soil.size() != p_expected_size:
		soil.resize(p_expected_size)
		changed = true
	if slope.size() != p_expected_size:
		slope.resize(p_expected_size)
		changed = true
	if biome_resource_multiplier.size() != p_expected_size:
		biome_resource_multiplier.resize(p_expected_size)
		changed = true
	if biome_vegetation_multiplier.size() != p_expected_size:
		biome_vegetation_multiplier.resize(p_expected_size)
		changed = true
	if biome_shelter_multiplier.size() != p_expected_size:
		biome_shelter_multiplier.resize(p_expected_size)
		changed = true
	if shelter_capacity.size() != p_expected_size:
		shelter_capacity.resize(p_expected_size)
		changed = true
	if walkability.size() != p_expected_size:
		walkability.resize(p_expected_size)
		changed = true
	return changed

func _recompute_biome_cell(p_index: int) -> bool:
	if p_index < 0 or p_index >= terrain.size():
		return false

	var x: int = p_index % width
	var y: int = p_index / width
	var terrain_type: int = int(terrain[p_index])
	var new_biome_id: int = OCEAN_BIOME_ID
	var new_soil: float = TerrainGeneratorScript.derive_soil(terrain_type)
	var new_slope: float = TerrainGeneratorScript.derive_slope(
		height_field,
		width,
		height,
		x,
		y
	)
	var new_resource_multiplier: float = 0.0
	var new_vegetation_multiplier: float = 0.0
	var new_shelter_multiplier: float = 0.0
	var new_walkability: float = derive_walkability(
		terrain_type,
		new_slope
	)

	if terrain_type != TerrainType.OCEAN:
		new_biome_id = BiomeClassifierScript.classify(
			height_field[p_index],
			new_slope,
			moisture[p_index],
			temperature[p_index],
			new_soil,
			clampf(water[p_index] / 100.0, 0.0, 1.0)
		)
		var definition: BiomeDefinitionScript = BiomeClassifierScript.get_definition(new_biome_id)
		new_resource_multiplier = definition.resource_capacity_multiplier
		new_vegetation_multiplier = definition.vegetation_capacity_multiplier
		new_shelter_multiplier = definition.shelter_capacity_multiplier

	var safe_base_capacity: float = (
		clampf(base_capacity[p_index], 0.0, MAX_RESOURCE_CAPACITY)
		if is_finite(base_capacity[p_index])
		else 0.0
	)
	var new_capacity: float = 0.0
	if (
		terrain_type != TerrainType.OCEAN
		and terrain_type != TerrainType.FRESH_WATER
	):
		var biome_capacity_multiplier: float = lerpf(
			1.0,
			new_resource_multiplier * new_vegetation_multiplier,
			BIOME_CAPACITY_EFFECT_WEIGHT
		)
		new_capacity = clampf(
			safe_base_capacity * biome_capacity_multiplier,
			0.0,
			MAX_RESOURCE_CAPACITY
		)
	var new_food: float = (
		clampf(food[p_index], 0.0, new_capacity)
		if is_finite(food[p_index])
		else 0.0
	)

	var changed: bool = false
	changed = _set_biome_int_value(biome_ids, p_index, new_biome_id) or changed
	changed = _set_biome_float_value(soil, p_index, new_soil) or changed
	changed = _set_biome_float_value(slope, p_index, new_slope) or changed
	changed = _set_biome_float_value(
		biome_resource_multiplier,
		p_index,
		new_resource_multiplier
	) or changed
	changed = _set_biome_float_value(
		biome_vegetation_multiplier,
		p_index,
		new_vegetation_multiplier
	) or changed
	changed = _set_biome_float_value(
		biome_shelter_multiplier,
		p_index,
		new_shelter_multiplier
	) or changed
	changed = _set_biome_float_value(
		shelter_capacity,
		p_index,
		new_shelter_multiplier * WorldRecipeScript.shelter_multiplier(preset_name)
	) or changed
	changed = _set_biome_float_value(
		walkability,
		p_index,
		new_walkability
	) or changed
	changed = _set_biome_float_value(
		base_capacity,
		p_index,
		safe_base_capacity
	) or changed
	changed = _set_biome_float_value(capacity, p_index, new_capacity) or changed
	changed = _set_biome_float_value(food, p_index, new_food) or changed
	return changed

static func derive_walkability(
	p_terrain_type: int,
	p_slope: float
) -> float:
	if (
		p_terrain_type == TerrainType.OCEAN
		or p_terrain_type == TerrainType.FRESH_WATER
		or not is_finite(p_slope)
		or p_slope < 0.0
		or p_slope >= MAX_WALKABLE_SLOPE
	):
		return 0.0
	return clampf(1.0 - p_slope / MAX_WALKABLE_SLOPE, 0.0, 1.0)

func _set_biome_int_value(p_values: PackedInt32Array, p_index: int, p_value: int) -> bool:
	if p_values[p_index] == p_value:
		return false
	p_values[p_index] = p_value
	return true

func _set_biome_float_value(p_values: PackedFloat32Array, p_index: int, p_value: float) -> bool:
	if is_equal_approx(p_values[p_index], p_value):
		return false
	p_values[p_index] = p_value
	return true

func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and x < width and y >= 0 and y < height

func index_at(x: int, y: int) -> int:
	return y * width + x

func get_index_at_position(position: Vector2) -> int:
	if not is_finite(position.x) or not is_finite(position.y):
		return -1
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

func get_base_capacity(index: int) -> float:
	if index < 0 or index >= base_capacity.size():
		return 0.0
	return base_capacity[index]

func get_previous_land_terrain(index: int) -> int:
	if index < 0 or index >= previous_land_terrain.size():
		return NO_PREVIOUS_LAND_TERRAIN
	return int(previous_land_terrain[index])

func get_biome_id(index: int) -> int:
	if index < 0 or index >= biome_ids.size():
		return OCEAN_BIOME_ID
	return int(biome_ids[index])

func get_biome_at(x: int, y: int) -> int:
	if not in_bounds(x, y):
		return OCEAN_BIOME_ID
	return get_biome_id(index_at(x, y))

func get_biome_id_at_position(position: Vector2) -> int:
	return get_biome_id(get_index_at_position(position))

func get_biome_definition(index: int) -> BiomeDefinitionScript:
	var biome_id: int = get_biome_id(index)
	if biome_id == OCEAN_BIOME_ID:
		return null
	return BiomeClassifierScript.get_definition(biome_id)

func get_biome_definition_at_position(position: Vector2) -> BiomeDefinitionScript:
	return get_biome_definition(get_index_at_position(position))

func get_soil(index: int) -> float:
	if index < 0 or index >= soil.size():
		return 0.0
	return soil[index]

func get_slope(index: int) -> float:
	if index < 0 or index >= slope.size():
		return 0.0
	return slope[index]

func get_walkability(index: int) -> float:
	if index < 0 or index >= walkability.size():
		return 0.0
	return 0.0 if is_habitat_blocked(index) else walkability[index]

func get_biome_resource_multiplier(index: int) -> float:
	if index < 0 or index >= biome_resource_multiplier.size():
		return 0.0
	return biome_resource_multiplier[index]

func get_biome_vegetation_multiplier(index: int) -> float:
	if index < 0 or index >= biome_vegetation_multiplier.size():
		return 0.0
	return biome_vegetation_multiplier[index]

func get_biome_shelter_multiplier(index: int) -> float:
	if index < 0 or index >= biome_shelter_multiplier.size():
		return 0.0
	return biome_shelter_multiplier[index]

func get_shelter_capacity(index: int) -> float:
	if index < 0 or index >= shelter_capacity.size():
		return 0.0
	return shelter_capacity[index]

func get_shelter_capacity_at_position(position: Vector2) -> float:
	return get_shelter_capacity(get_index_at_position(position))

func get_capacity_at(x: int, y: int) -> float:
	if not in_bounds(x, y):
		return 0.0
	return capacity[index_at(x, y)]

func get_resource_capacity_at_position(position: Vector2) -> float:
	var index: int = get_index_at_position(position)
	return get_capacity(index)

func get_height(index: int) -> float:
	if index < 0 or index >= height_field.size():
		return -0.52
	return height_field[index]

func get_height_at(x: int, y: int) -> float:
	if not in_bounds(x, y):
		return -0.52
	return height_field[index_at(x, y)]

func get_height_at_position(position: Vector2) -> float:
	if (
		not is_finite(position.x)
		or not is_finite(position.y)
		or position.x < 0.0
		or position.y < 0.0
		or position.x > float(width)
		or position.y > float(height)
	):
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

func get_normalized_height_at_position(position: Vector2) -> float:
	var raw_height: float = get_height_at_position(position)
	return clampf(
		(raw_height - MIN_TERRAIN_HEIGHT)
		/ (MAX_TERRAIN_HEIGHT - MIN_TERRAIN_HEIGHT),
		0.0,
		1.0
	)

func get_slope_at_position(position: Vector2) -> float:
	var index: int = get_index_at_position(position)
	return get_slope(index)

func get_normalized_slope_at_position(position: Vector2) -> float:
	return clampf(
		get_slope_at_position(position) / MAX_WALKABLE_SLOPE,
		0.0,
		1.0
	)

func get_water_depth(index: int) -> float:
	if index < 0 or index >= terrain.size() or index >= water.size():
		return 0.0
	if terrain[index] == TerrainType.OCEAN:
		return 1.0
	return clampf(water[index] / 100.0, 0.0, 1.0) if is_finite(water[index]) else 0.0

func get_water_depth_at_position(position: Vector2) -> float:
	return get_water_depth(get_index_at_position(position))

func get_normalized_water_depth_at_position(position: Vector2) -> float:
	return get_water_depth_at_position(position)

func get_walkability_at(x: int, y: int) -> float:
	if not in_bounds(x, y):
		return 0.0
	return get_walkability(index_at(x, y))

func get_walkability_at_position(position: Vector2) -> float:
	return get_walkability(get_index_at_position(position))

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
	return get_walkability_at_position(position) > 0.0

func is_walkable_at(x: int, y: int) -> bool:
	return get_walkability_at(x, y) > 0.0

func is_habitat_blocked(p_index: int) -> bool:
	return (
		p_index >= 0
		and p_index < walkability.size()
		and habitat_layout.is_blocked_at(
			p_index % width,
			p_index / width,
			width
		)
	)

func refresh_habitat_layout(p_max_instances: int = HabitatLayoutScript.DEFAULT_MAX_INSTANCES) -> void:
	habitat_layout.rebuild(self, p_max_instances)

func apply_height_edits(p_edits: Array) -> Dictionary:
	return apply_terrain_edits(p_edits)

func apply_height_field_edits(p_edits: Array) -> Dictionary:
	return apply_terrain_edits(p_edits)

func apply_terrain_edits(p_edits: Array) -> Dictionary:
	var revision_before: int = resource_revision
	var errors: Array[String] = []
	var expected_size: int = width * height
	var required_sizes_valid: bool = (
		terrain.size() == expected_size
		and water.size() == expected_size
		and food.size() == expected_size
		and capacity.size() == expected_size
		and base_capacity.size() == expected_size
		and height_field.size() == expected_size
		and moisture.size() == expected_size
		and temperature.size() == expected_size
		and biome_ids.size() == expected_size
		and soil.size() == expected_size
		and slope.size() == expected_size
		and walkability.size() == expected_size
		and biome_resource_multiplier.size() == expected_size
		and biome_vegetation_multiplier.size() == expected_size
		and biome_shelter_multiplier.size() == expected_size
		and shelter_capacity.size() == expected_size
	)
	if not required_sizes_valid:
		errors.append("terrain_edit_domain_fields_invalid")
		return {
			"applied": false,
			"changed": false,
			"errors": errors,
			"changed_cells": 0,
			"recomputed_cells": 0,
			"resource_revision_before": revision_before,
			"resource_revision_after": revision_before,
		}

	var prepared: Array[Dictionary] = []
	var seen_indices: Dictionary = {}
	for operation_index in range(p_edits.size()):
		var raw_edit: Variant = p_edits[operation_index]
		if typeof(raw_edit) != TYPE_DICTIONARY:
			errors.append("terrain_edit_not_dictionary_%d" % operation_index)
			continue
		var edit: Dictionary = raw_edit
		if typeof(edit.get("x", null)) != TYPE_INT or typeof(edit.get("y", null)) != TYPE_INT:
			errors.append("terrain_edit_coordinates_invalid_%d" % operation_index)
			continue
		var x: int = int(edit["x"])
		var y: int = int(edit["y"])
		if not in_bounds(x, y):
			errors.append("terrain_edit_out_of_bounds_%d_%d" % [x, y])
			continue
		var index: int = index_at(x, y)
		if seen_indices.has(index):
			errors.append("terrain_edit_duplicate_cell_%d" % index)
			continue
		seen_indices[index] = true
		var raw_height: Variant = edit.get(
			"height_after",
			edit.get("height", edit.get("target_height", null))
		)
		if typeof(raw_height) != TYPE_FLOAT and typeof(raw_height) != TYPE_INT:
			errors.append("terrain_edit_height_invalid_%d" % index)
			continue
		var target_height: float = float(raw_height)
		if not is_finite(target_height):
			errors.append("terrain_edit_height_not_finite_%d" % index)
			continue
		if (
			target_height < MIN_TERRAIN_HEIGHT
			or target_height > MAX_TERRAIN_HEIGHT
		):
			errors.append("terrain_edit_height_out_of_range_%d" % index)
			continue
		if terrain[index] == TerrainType.OCEAN:
			errors.append("terrain_edit_target_is_ocean_%d_%d" % [x, y])
			continue
		prepared.append({
			"x": x,
			"y": y,
			"index": index,
			"height_before": height_field[index],
			"height_after": target_height,
		})

	if not errors.is_empty():
		return {
			"applied": false,
			"changed": false,
			"errors": errors,
			"changed_cells": 0,
			"recomputed_cells": 0,
			"resource_revision_before": revision_before,
			"resource_revision_after": revision_before,
		}

	var changed_indices: Dictionary = {}
	for prepared_edit: Dictionary in prepared:
		var index: int = int(prepared_edit["index"])
		var before: float = float(prepared_edit["height_before"])
		var after: float = float(prepared_edit["height_after"])
		if absf(after - before) <= TERRAIN_HEIGHT_EPSILON:
			continue
		height_field[index] = after
		changed_indices[index] = true

	if changed_indices.is_empty():
		return {
			"applied": true,
			"changed": false,
			"errors": [],
			"changed_cells": 0,
			"recomputed_cells": 0,
			"resource_revision_before": revision_before,
			"resource_revision_after": revision_before,
		}

	var affected_indices: Dictionary = {}
	for raw_index: Variant in changed_indices:
		var changed_index: int = int(raw_index)
		var x: int = changed_index % width
		var y: int = changed_index / width
		affected_indices[changed_index] = true
		if x > 0:
			affected_indices[changed_index - 1] = true
		if x + 1 < width:
			affected_indices[changed_index + 1] = true
		if y > 0:
			affected_indices[changed_index - width] = true
		if y + 1 < height:
			affected_indices[changed_index + width] = true

	var ordered_affected: Array[int] = []
	for raw_index: Variant in affected_indices:
		ordered_affected.append(int(raw_index))
	ordered_affected.sort()
	for affected_index: int in ordered_affected:
		_recompute_biome_cell(affected_index)

	resource_revision += 1
	terrain_revision += 1
	return {
		"applied": true,
		"changed": true,
		"errors": [],
		"changed_cells": changed_indices.size(),
		"recomputed_cells": ordered_affected.size(),
		"resource_revision_before": revision_before,
		"resource_revision_after": resource_revision,
	}

func set_water_at(x: int, y: int, amount: float) -> void:
	if not in_bounds(x, y):
		return

	var index: int = index_at(x, y)
	if terrain[index] == TerrainType.OCEAN:
		return

	var clamped_amount: float = clampf(amount, 0.0, 100.0) if is_finite(amount) else 0.0
	var previous_terrain: int = terrain[index]
	var previous_water: float = water[index]
	var previous_base_capacity: float = base_capacity[index]
	var previous_dry_terrain: int = previous_land_terrain[index]
	water[index] = clamped_amount

	if clamped_amount > 0.0:
		if (
			previous_terrain != TerrainType.FRESH_WATER
			and previous_terrain != TerrainType.OCEAN
		):
			previous_land_terrain[index] = previous_terrain
		terrain[index] = TerrainType.FRESH_WATER
	else:
		if previous_terrain == TerrainType.FRESH_WATER:
			var restored_terrain: int = int(previous_land_terrain[index])
			terrain[index] = (
				restored_terrain
				if _is_restorable_land_terrain(restored_terrain)
				else TerrainType.GRASS
			)
			previous_land_terrain[index] = NO_PREVIOUS_LAND_TERRAIN
			if base_capacity[index] <= 0.0:
				base_capacity[index] = DEFAULT_RESTORED_LAND_CAPACITY

	var biome_changed: bool = _recompute_biome_cell(index)
	if (
		previous_terrain != terrain[index]
		or previous_water != water[index]
		or previous_base_capacity != base_capacity[index]
		or previous_dry_terrain != previous_land_terrain[index]
		or biome_changed
	):
		resource_revision += 1
		if previous_water != water[index]:
			water_revision += 1
		if (
			previous_terrain != terrain[index]
			or previous_base_capacity != base_capacity[index]
			or previous_dry_terrain != previous_land_terrain[index]
			or biome_changed
		):
			terrain_revision += 1

func remove_water_at(x: int, y: int) -> void:
	set_water_at(x, y, 0.0)

func _is_restorable_land_terrain(p_terrain_type: int) -> bool:
	return p_terrain_type in [
		TerrainType.BEACH,
		TerrainType.GRASS,
		TerrainType.FOREST,
		TerrainType.DRYLAND,
	]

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
		food_revision += 1

func consume_food_at_position(position: Vector2, requested_amount: float) -> float:
	var index: int = get_index_at_position(position)
	if index < 0:
		return 0.0

	var amount: float = minf(food[index], maxf(requested_amount, 0.0))
	var was_available: bool = food[index] > 0.3
	food[index] -= amount
	if was_available != (food[index] > 0.3):
		resource_revision += 1
		food_revision += 1
	return amount

func step(delta: float) -> void:
	var effective_delta: float = maxf(delta, 0.0)
	if effective_delta <= 0.0:
		return

	var revision_changes: int = 0
	var renewal: float = WorldRecipeScript.food_renewal(preset_name)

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

			var regrowth: float = growth_rate * rainfall * renewal * effective_delta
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
	if revision_changes > 0:
		food_revision += 1

	bloom_timer -= effective_delta
	if bloom_timer <= 0.0:
		_add_resource_bloom()
		bloom_timer = _rng.randf_range(10.0, 18.0)

func _add_resource_bloom() -> void:
	var center_x: int = _rng.randi_range(ocean_margin + 4, width - ocean_margin - 5)
	var center_y: int = _rng.randi_range(ocean_margin + 4, height - ocean_margin - 5)
	var radius: int = 2
	var domain_changed: bool = false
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
					domain_changed = true
	if domain_changed:
		food_revision += 1
