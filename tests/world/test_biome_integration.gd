extends SceneTree

const BiomeClassifierScript = preload("res://src/world/biomes/biome_classifier.gd")
const BiomeDefinitionScript = preload("res://src/world/biomes/biome_definition.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	print("EvoWorld biome integration tests")
	_test_land_cells_resolve_registered_biomes()
	_test_soil_and_slope_match_generated_fields()
	_test_same_seed_repeats_biome_domain_fields()
	_test_capacity_is_causally_modulated()
	_test_water_changes_reclassify_local_cell()
	_test_capacity_fields_stay_bounded()
	_test_200_seed_sweep()
	print("Biome integration tests: %d passed, %d failures" % [_passed, _failures])
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)

func _test_land_cells_resolve_registered_biomes() -> void:
	var world: WorldGridScript = WorldGridScript.new(32, 32, 4242, "temperate")
	var definitions: Array[BiomeDefinitionScript] = BiomeClassifierScript.get_all_definitions()
	var registered_ids: Dictionary = {}
	for definition: BiomeDefinitionScript in definitions:
		registered_ids[definition.id] = true

	var all_land_valid: bool = true
	var ocean_sentinel_valid: bool = true
	for i in range(world.terrain.size()):
		var biome_id: int = world.get_biome_id(i)
		if world.get_terrain(i) == WorldGridScript.TerrainType.OCEAN:
			if biome_id != WorldGridScript.OCEAN_BIOME_ID:
				ocean_sentinel_valid = false
			continue

		var definition: BiomeDefinitionScript = world.get_biome_definition(i)
		if (
			not registered_ids.has(biome_id)
			or definition == null
			or not definition.is_valid()
			or definition.id != biome_id
		):
			all_land_valid = false
			break

	_check(world.biome_ids.size() == world.terrain.size(), "biome ids cover every cell")
	_check(all_land_valid, "every land cell resolves one registered biome definition")
	_check(ocean_sentinel_valid, "ocean cells use the documented ignored-biome sentinel")

func _test_soil_and_slope_match_generated_fields() -> void:
	var world: WorldGridScript = WorldGridScript.new(32, 32, 8181, "temperate")
	var soil_valid: bool = true
	var slope_valid: bool = true

	for y in range(world.height):
		for x in range(world.width):
			var index: int = world.index_at(x, y)
			var expected_soil: float = _soil_for_terrain(world.get_terrain(index))
			var expected_slope: float = _slope_for_cell(world, x, y)
			if not is_equal_approx(world.soil[index], expected_soil):
				soil_valid = false
			if not is_equal_approx(world.slope[index], expected_slope):
				slope_valid = false

	_check(soil_valid, "soil fields match deterministic terrain-derived soil")
	_check(slope_valid, "slope fields match cardinal height-field gradients")

func _test_same_seed_repeats_biome_domain_fields() -> void:
	var world_one: WorldGridScript = WorldGridScript.new(40, 32, 99173, "rainy")
	var world_two: WorldGridScript = WorldGridScript.new(40, 32, 99173, "rainy")

	_check(
		_packed_int_equal(world_one.biome_ids, world_two.biome_ids),
		"same seed and preset repeat biome ids"
	)
	_check(
		_packed_float_equal(world_one.soil, world_two.soil)
		and _packed_float_equal(world_one.slope, world_two.slope),
		"same seed and preset repeat soil and slope"
	)
	_check(
		_packed_float_equal(world_one.capacity, world_two.capacity)
		and _packed_float_equal(world_one.food, world_two.food),
		"same seed and preset repeat capacities and stocks"
	)
	_check(
		_packed_float_equal(
			world_one.biome_resource_multiplier,
			world_two.biome_resource_multiplier
		)
		and _packed_float_equal(
			world_one.biome_vegetation_multiplier,
			world_two.biome_vegetation_multiplier
		)
		and _packed_float_equal(
			world_one.shelter_capacity,
			world_two.shelter_capacity
		),
		"same seed and preset repeat biome capacity factors"
	)
	_check(
		_packed_byte_equal(world_one.terrain, world_two.terrain)
		and _packed_float_equal(world_one.height_field, world_two.height_field)
		and _packed_float_equal(world_one.moisture, world_two.moisture)
		and _packed_float_equal(world_one.temperature, world_two.temperature),
		"biome integration preserves deterministic source terrain fields"
	)

func _test_capacity_is_causally_modulated() -> void:
	var generated: WorldGridScript = WorldGridScript.new(32, 32, 2026, "temperate")
	var generated_formula_valid: bool = true
	var shelter_valid: bool = true
	var modulated_cells: int = 0

	for i in range(generated.terrain.size()):
		var expected: float = _expected_capacity(generated, i)
		if not is_equal_approx(generated.capacity[i], expected):
			generated_formula_valid = false
		var definition: BiomeDefinitionScript = generated.get_biome_definition(i)
		if definition == null:
			if (
				generated.biome_resource_multiplier[i] != 0.0
				or generated.biome_vegetation_multiplier[i] != 0.0
				or generated.shelter_capacity[i] != 0.0
			):
				shelter_valid = false
		elif (
			not is_equal_approx(
				generated.biome_resource_multiplier[i],
				definition.resource_capacity_multiplier
			)
			or not is_equal_approx(
				generated.biome_vegetation_multiplier[i],
				definition.vegetation_capacity_multiplier
			)
			or not is_equal_approx(
				generated.shelter_capacity[i],
				definition.shelter_capacity_multiplier
			)
		):
			shelter_valid = false
		if absf(generated.capacity[i] - generated.base_capacity[i]) > 0.0001:
			modulated_cells += 1

	_check(generated_formula_valid, "renewable capacity follows biome resource and vegetation factors")
	_check(shelter_valid, "shelter domain capacity follows the biome definition")
	_check(modulated_cells > 0, "biome factors cause observable capacity changes")

	var controlled: WorldGridScript = _controlled_flat_world()
	var grass_index: int = controlled.index_at(5, 5)
	var dry_index: int = controlled.index_at(7, 5)
	controlled.terrain[dry_index] = WorldGridScript.TerrainType.DRYLAND
	controlled.moisture[dry_index] = 0.20
	controlled.base_capacity[grass_index] = 5.0
	controlled.base_capacity[dry_index] = 5.0
	controlled.food[grass_index] = 0.0
	controlled.food[dry_index] = 0.0
	controlled.recompute_biome_fields()

	_check(
		controlled.biome_ids[grass_index] == BiomeClassifierScript.BiomeType.GRASSLAND,
		"controlled baseline cell resolves as grassland"
	)
	_check(
		controlled.biome_ids[dry_index] == BiomeClassifierScript.BiomeType.SEMIARID,
		"controlled dry cell resolves as semiarid"
	)
	_check(
		controlled.capacity[grass_index] > controlled.capacity[dry_index],
		"equal base capacities diverge according to biome multipliers"
	)
	_check(
		is_equal_approx(
			controlled.capacity[grass_index],
			_expected_capacity(controlled, grass_index)
		)
		and is_equal_approx(
			controlled.capacity[dry_index],
			_expected_capacity(controlled, dry_index)
		),
		"controlled capacity differences exactly follow the multiplier formula"
	)

func _test_water_changes_reclassify_local_cell() -> void:
	var world: WorldGridScript = _controlled_flat_world()
	var target_index: int = world.index_at(5, 5)
	var distant_index: int = world.index_at(9, 9)
	var distant_biome: int = int(world.biome_ids[distant_index])
	var distant_capacity: float = world.capacity[distant_index]
	var original_revision: int = world.resource_revision

	world.set_water_at(5, 5, 100.0)
	_check(
		world.biome_ids[target_index] == BiomeClassifierScript.BiomeType.WETLAND,
		"adding fresh water reclassifies the local biome as wetland"
	)
	_check(
		is_equal_approx(world.soil[target_index], 0.60),
		"adding fresh water recomputes the local soil field"
	)
	_check(
		world.get_water(target_index) == 100.0
		and world.get_terrain(target_index) == WorldGridScript.TerrainType.FRESH_WATER,
		"fresh-water state records the applied amount and terrain"
	)
	_check(
		world.capacity[target_index] == 0.0 and world.food[target_index] == 0.0,
		"fresh-water cells clear renewable stock and capacity"
	)
	_check(
		world.biome_ids[distant_index] == distant_biome
		and world.capacity[distant_index] == distant_capacity,
		"water update remains local to the affected cell"
	)
	_check(
		world.resource_revision > original_revision,
		"water update invalidates the resource revision"
	)

	var added_revision: int = world.resource_revision
	_check(
		not world.recompute_biome_fields(),
		"idempotent biome recomputation reports no cache change"
	)
	_check(
		world.resource_revision == added_revision,
		"idempotent recomputation keeps the resource revision stable"
	)

	world.remove_water_at(5, 5)
	_check(
		world.biome_ids[target_index] == BiomeClassifierScript.BiomeType.GRASSLAND,
		"removing fresh water reclassifies the local cell as grassland"
	)
	_check(
		is_equal_approx(world.soil[target_index], 0.70),
		"removing fresh water restores grassland soil"
	)
	_check(
		world.get_terrain(target_index) == WorldGridScript.TerrainType.GRASS
		and world.get_water(target_index) == 0.0,
		"water removal restores dry grass terrain"
	)
	_check(
		world.capacity[target_index] > 0.0,
		"water removal restores a coherent renewable capacity"
	)
	_check(
		world.resource_revision > added_revision,
		"water removal invalidates the resource revision again"
	)

	var forest_world: WorldGridScript = _controlled_flat_world()
	var forest_index: int = forest_world.index_at(6, 6)
	forest_world.terrain[forest_index] = WorldGridScript.TerrainType.FOREST
	forest_world.moisture[forest_index] = 0.72
	forest_world.base_capacity[forest_index] = 7.0
	forest_world.recompute_biome_fields()
	var forest_biome: int = int(forest_world.biome_ids[forest_index])
	var forest_capacity: float = forest_world.capacity[forest_index]

	forest_world.set_water_at(6, 6, 100.0)
	_check(
		forest_world.get_previous_land_terrain(forest_index)
		== WorldGridScript.TerrainType.FOREST,
		"flooding records the previous land terrain"
	)
	forest_world.remove_water_at(6, 6)
	_check(
		int(forest_world.terrain[forest_index])
		== WorldGridScript.TerrainType.FOREST,
		"dewatering restores the previous forest terrain"
	)
	_check(
		int(forest_world.biome_ids[forest_index]) == forest_biome
		and is_equal_approx(forest_world.capacity[forest_index], forest_capacity),
		"dewatering restores coherent biome and renewable capacity"
	)
	_check(
		forest_world.get_previous_land_terrain(forest_index)
		== WorldGridScript.NO_PREVIOUS_LAND_TERRAIN,
		"restored land clears its submerged-terrain history"
	)

func _test_capacity_fields_stay_bounded() -> void:
	var world: WorldGridScript = WorldGridScript.new(32, 32, 73021, "desert")
	world.step(2.0)
	var fields_valid: bool = true

	for i in range(world.terrain.size()):
		var values: Array[float] = [
			world.base_capacity[i],
			world.capacity[i],
			world.food[i],
			world.soil[i],
			world.slope[i],
			world.biome_resource_multiplier[i],
			world.biome_vegetation_multiplier[i],
			world.biome_shelter_multiplier[i],
			world.shelter_capacity[i],
		]
		for value: float in values:
			if not is_finite(value):
				fields_valid = false
		if (
			world.base_capacity[i] < 0.0
			or world.base_capacity[i] > WorldGridScript.MAX_RESOURCE_CAPACITY
			or world.capacity[i] < 0.0
			or world.capacity[i] > WorldGridScript.MAX_RESOURCE_CAPACITY
			or world.food[i] < 0.0
			or world.food[i] > world.capacity[i] + 0.0001
			or world.soil[i] < 0.0
			or world.soil[i] > 1.0
			or world.slope[i] < 0.0
		):
			fields_valid = false

	_check(fields_valid, "biome and capacity fields remain finite and in range")

	var index: int = world.index_at(16, 16)
	if world.get_terrain(index) == WorldGridScript.TerrainType.OCEAN:
		index = world.index_at(10, 10)
	world.base_capacity[index] = NAN
	world.food[index] = INF
	world.recompute_biome_fields()
	_check(
		is_finite(world.capacity[index])
		and is_finite(world.food[index])
		and world.capacity[index] >= 0.0
		and world.capacity[index] <= WorldGridScript.MAX_RESOURCE_CAPACITY,
		"non-finite domain inputs normalize to bounded capacity and stock"
	)

func _test_200_seed_sweep() -> void:
	var seed_failures: int = 0
	var classified_land_cells: int = 0
	var totals: Array[int] = []
	totals.resize(BiomeClassifierScript.BiomeType.size())
	var digests: Dictionary = {}
	var observed_seeds: int = 0

	for seed in range(10000, 10200):
		var world_one: WorldGridScript = WorldGridScript.new(24, 24, seed, "temperate")
		var world_two: WorldGridScript = WorldGridScript.new(24, 24, seed, "temperate")
		observed_seeds += 1
		if (
			not _packed_int_equal(world_one.biome_ids, world_two.biome_ids)
			or not _packed_byte_equal(world_one.terrain, world_two.terrain)
			or not _packed_float_equal(world_one.height_field, world_two.height_field)
			or not _packed_float_equal(world_one.moisture, world_two.moisture)
			or not _packed_float_equal(world_one.temperature, world_two.temperature)
			or not _packed_float_equal(world_one.soil, world_two.soil)
			or not _packed_float_equal(world_one.slope, world_two.slope)
			or not _packed_float_equal(world_one.capacity, world_two.capacity)
			or not _packed_float_equal(world_one.shelter_capacity, world_two.shelter_capacity)
		):
			seed_failures += 1

		for i in range(world_one.terrain.size()):
			var biome_id: int = world_one.get_biome_id(i)
			if world_one.terrain[i] == WorldGridScript.TerrainType.OCEAN:
				if biome_id != WorldGridScript.OCEAN_BIOME_ID:
					seed_failures += 1
				continue

			classified_land_cells += 1
			var expected_biome: int = BiomeClassifierScript.classify(
				world_one.height_field[i],
				world_one.slope[i],
				world_one.moisture[i],
				world_one.temperature[i],
				world_one.soil[i],
				world_one.water[i] / 100.0
			)
			if biome_id != expected_biome:
				seed_failures += 1
			if biome_id < 0 or biome_id >= totals.size():
				seed_failures += 1
			else:
				totals[biome_id] += 1

			var expected_capacity: float = _expected_capacity(world_one, i)
			if (
				not is_finite(world_one.capacity[i])
				or world_one.capacity[i] < 0.0
				or world_one.capacity[i] > WorldGridScript.MAX_RESOURCE_CAPACITY
				or not is_equal_approx(world_one.capacity[i], expected_capacity)
				or world_one.food[i] < 0.0
				or world_one.food[i] > world_one.capacity[i] + 0.0001
			):
				seed_failures += 1

		digests[_world_domain_digest(world_one)] = true

	var nonzero_biomes: int = 0
	for count: int in totals:
		if count > 0:
			nonzero_biomes += 1
	var expected_coverage: bool = (
		totals[BiomeClassifierScript.BiomeType.TEMPERATE_FOREST] > 0
		and totals[BiomeClassifierScript.BiomeType.GRASSLAND] > 0
		and totals[BiomeClassifierScript.BiomeType.WETLAND] > 0
		and totals[BiomeClassifierScript.BiomeType.ROCKY_HIGHLANDS] > 0
		and totals[BiomeClassifierScript.BiomeType.SEMIARID] > 0
		and totals[BiomeClassifierScript.BiomeType.SAVANNA] > 0
		and totals[BiomeClassifierScript.BiomeType.ALPINE] > 0
		and totals[BiomeClassifierScript.BiomeType.MARSH] > 0
	)

	_check(observed_seeds == 200, "200-seed biome sweep visits exactly 200 maps")
	_check(classified_land_cells > 0, "200-seed biome sweep classifies generated land")
	_check(seed_failures == 0, "200-seed biome sweep reports zero failures")
	_check(digests.size() == 200, "200-seed biome sweep produces 200 deterministic domain maps")
	_check(
		expected_coverage and nonzero_biomes == 8,
		"200-seed sweep covers the original eight temperate outcomes"
	)
	_check(
		totals[BiomeClassifierScript.BiomeType.COLD] == 0,
		"temperate sweep does not introduce an unsupported climate system"
	)
	print(
		"BIOME_200_SEED_SWEEP seeds=%d land_cells=%d failures=%d distinct_maps=%d distribution=%s"
		% [
			observed_seeds,
			classified_land_cells,
			seed_failures,
			digests.size(),
			JSON.stringify(totals),
		]
	)

func _controlled_flat_world() -> WorldGridScript:
	var world: WorldGridScript = WorldGridScript.new(12, 12, 31337, "temperate")
	for i in range(world.terrain.size()):
		world.terrain[i] = WorldGridScript.TerrainType.GRASS
		world.water[i] = 0.0
		world.height_field[i] = 0.0
		world.moisture[i] = 0.45
		world.temperature[i] = 22.0
		world.base_capacity[i] = 5.0
		world.food[i] = 0.0
	world.recompute_biome_fields()
	return world

func _expected_capacity(p_world: WorldGridScript, p_index: int) -> float:
	var terrain_type: int = int(p_world.terrain[p_index])
	if (
		terrain_type == WorldGridScript.TerrainType.OCEAN
		or terrain_type == WorldGridScript.TerrainType.FRESH_WATER
	):
		return 0.0
	var resource_multiplier: float = p_world.biome_resource_multiplier[p_index]
	var vegetation_multiplier: float = p_world.biome_vegetation_multiplier[p_index]
	var blended_multiplier: float = lerpf(
		1.0,
		resource_multiplier * vegetation_multiplier,
		WorldGridScript.BIOME_CAPACITY_EFFECT_WEIGHT
	)
	return clampf(
		p_world.base_capacity[p_index] * blended_multiplier,
		0.0,
		WorldGridScript.MAX_RESOURCE_CAPACITY
	)

func _soil_for_terrain(p_terrain_type: int) -> float:
	match p_terrain_type:
		WorldGridScript.TerrainType.BEACH:
			return 0.25
		WorldGridScript.TerrainType.GRASS:
			return 0.70
		WorldGridScript.TerrainType.FOREST:
			return 0.85
		WorldGridScript.TerrainType.DRYLAND:
			return 0.20
		WorldGridScript.TerrainType.FRESH_WATER:
			return 0.60
		_:
			return 0.50

func _slope_for_cell(p_world: WorldGridScript, p_x: int, p_y: int) -> float:
	var index: int = p_world.index_at(p_x, p_y)
	var center_height: float = p_world.height_field[index]
	var maximum_delta: float = 0.0
	if p_x > 0:
		maximum_delta = maxf(
			maximum_delta,
			absf(p_world.height_field[index - 1] - center_height)
		)
	if p_x + 1 < p_world.width:
		maximum_delta = maxf(
			maximum_delta,
			absf(p_world.height_field[index + 1] - center_height)
		)
	if p_y > 0:
		maximum_delta = maxf(
			maximum_delta,
			absf(p_world.height_field[index - p_world.width] - center_height)
		)
	if p_y + 1 < p_world.height:
		maximum_delta = maxf(
			maximum_delta,
			absf(p_world.height_field[index + p_world.width] - center_height)
		)
	return maximum_delta

func _world_domain_digest(p_world: WorldGridScript) -> int:
	var digest: int = p_world.seed & 0x7FFFFFFF
	for i in range(p_world.terrain.size()):
		digest = (
			digest * 1103515245
			+ int(p_world.terrain[i]) * 12345
			+ int(p_world.biome_ids[i] + 1) * 7919
			+ floori(p_world.capacity[i] * 1000.0) * 193
			+ i
		) & 0x7FFFFFFF
	return digest

func _packed_byte_equal(
	p_left: PackedByteArray,
	p_right: PackedByteArray
) -> bool:
	if p_left.size() != p_right.size():
		return false
	for i in range(p_left.size()):
		if p_left[i] != p_right[i]:
			return false
	return true

func _packed_int_equal(
	p_left: PackedInt32Array,
	p_right: PackedInt32Array
) -> bool:
	if p_left.size() != p_right.size():
		return false
	for i in range(p_left.size()):
		if p_left[i] != p_right[i]:
			return false
	return true

func _packed_float_equal(
	p_left: PackedFloat32Array,
	p_right: PackedFloat32Array
) -> bool:
	if p_left.size() != p_right.size():
		return false
	for i in range(p_left.size()):
		if p_left[i] != p_right[i]:
			return false
	return true
