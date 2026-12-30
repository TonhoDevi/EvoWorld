extends SceneTree

const TerrainGeneratorScript = preload("res://src/world/terrain_generator.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	print("EvoWorld terrain domain tests")
	var tests: Array[String] = [
		"test_same_seed_repeats_domain_fields",
		"test_medium_relief_and_accessors_are_measurable",
		"test_height_edits_recompute_only_dirty_neighborhood",
		"test_invalid_edits_are_atomic",
		"test_finite_bounds_and_repeat_application",
		"test_height_edits_preserve_water_and_reject_ocean",
		"test_200_seed_domain_sweep",
	]
	for test_name: String in tests:
		var completed: Variant = call(test_name)
		if completed != true:
			_failures += 1
			push_error("FAIL: %s did not complete" % test_name)

	print(
		"Terrain domain tests: %d assertions passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func test_same_seed_repeats_domain_fields() -> bool:
	var world_one: WorldGridScript = WorldGridScript.new(
		48,
		48,
		7331,
		"temperate"
	)
	var world_two: WorldGridScript = WorldGridScript.new(
		48,
		48,
		7331,
		"temperate"
	)
	_expect_true(
		_bytes_equal(world_one.terrain, world_two.terrain),
		"same seed and preset repeat terrain"
	)
	_expect_true(
		_floats_equal(world_one.height_field, world_two.height_field),
		"same seed and preset repeat elevation"
	)
	_expect_true(
		_floats_equal(world_one.slope, world_two.slope),
		"same seed and preset repeat slope"
	)
	_expect_true(
		_ints_equal(world_one.biome_ids, world_two.biome_ids),
		"same seed and preset repeat biome ids"
	)
	_expect_true(
		_floats_equal(world_one.water, world_two.water)
		and _floats_equal(world_one.moisture, world_two.moisture)
		and _floats_equal(world_one.temperature, world_two.temperature),
		"same seed and preset repeat source climate and water fields"
	)
	_expect_true(
		_floats_equal(world_one.walkability, world_two.walkability),
		"same seed and preset repeat walkability"
	)
	return true

func test_medium_relief_and_accessors_are_measurable() -> bool:
	var world: WorldGridScript = WorldGridScript.new(
		48,
		48,
		4242,
		"temperate"
	)
	var minimum: float = INF
	var maximum: float = -INF
	var slope_total: float = 0.0
	var land_cells: int = 0
	var blocked_land_cells: int = 0
	var fields_valid: bool = true
	for index in range(world.terrain.size()):
		var altitude: float = world.height_field[index]
		var slope_value: float = world.slope[index]
		var walkability_value: float = world.walkability[index]
		if (
			not is_finite(altitude)
			or not is_finite(slope_value)
			or not is_finite(walkability_value)
			or altitude < WorldGridScript.MIN_TERRAIN_HEIGHT
			or altitude > WorldGridScript.MAX_TERRAIN_HEIGHT
			or slope_value < 0.0
			or walkability_value < 0.0
			or walkability_value > 1.0
		):
			fields_valid = false
		if world.terrain[index] == WorldGridScript.TerrainType.OCEAN:
			continue
		land_cells += 1
		minimum = minf(minimum, altitude)
		maximum = maxf(maximum, altitude)
		slope_total += slope_value
		if walkability_value <= 0.0:
			blocked_land_cells += 1

	_expect_true(fields_valid, "generated terrain fields stay finite and bounded")
	_expect_true(
		maximum - minimum >= 0.35,
		"medium relief has at least 0.35 world-height range"
	)
	_expect_true(
		slope_total / float(maxi(land_cells, 1)) >= 0.008,
		"medium relief has measurable non-flat cardinal slopes"
	)
	_expect_true(
		float(blocked_land_cells) / float(maxi(land_cells, 1)) < 0.50,
		"medium relief does not classify the whole landmass as blocked"
	)
	_expect_equal(
		world.relief_scale,
		TerrainGeneratorScript.DEFAULT_RELIEF_SCALE,
		"default world configuration uses medium relief"
	)
	var low_relief: WorldGridScript = WorldGridScript.new(
		48,
		48,
		4242,
		"temperate",
		TerrainGeneratorScript.LOW_RELIEF_SCALE
	)
	var high_relief: WorldGridScript = WorldGridScript.new(
		48,
		48,
		4242,
		"temperate",
		TerrainGeneratorScript.HIGH_RELIEF_SCALE
	)
	_expect_true(
		_land_height_range(high_relief) > _land_height_range(low_relief),
		"relief scale config changes the mechanical elevation field"
	)

	var index: int = _find_land_index(world)
	var position: Vector2 = Vector2(
		float(index % world.width) + 0.5,
		float(index / world.width) + 0.5
	)
	_expect_equal(
		world.get_slope_at_position(position),
		world.slope[index],
		"slope position accessor returns the mechanical cell field"
	)
	_expect_equal(
		world.get_walkability_at_position(position),
		world.walkability[index],
		"walkability position accessor returns normalized domain data"
	)
	var normalized_height: float = world.get_normalized_height_at_position(position)
	_expect_true(
		normalized_height >= 0.0 and normalized_height <= 1.0,
		"normalized height accessor stays in the unit interval"
	)

	var ocean_index: int = world.index_at(0, 0)
	_expect_equal(
		world.get_water_depth_at_position(
			Vector2(ocean_index % world.width + 0.5, ocean_index / world.width + 0.5)
		),
		1.0,
		"ocean depth accessor is normalized and nonzero"
	)
	_expect_equal(
		world.get_water_depth_at_position(Vector2(position.x, position.y)),
		world.get_water_depth(index),
		"water depth accessor matches its domain value"
	)
	print(
		"TERRAIN_MEDIUM_RELIEF height_range=%.4f mean_slope=%.4f blocked_fraction=%.4f"
		% [
			maximum - minimum,
			slope_total / float(maxi(land_cells, 1)),
			float(blocked_land_cells) / float(maxi(land_cells, 1)),
		]
	)
	return true

func test_height_edits_recompute_only_dirty_neighborhood() -> bool:
	var world: WorldGridScript = _flat_world()
	var target_index: int = world.index_at(5, 5)
	var distant_index: int = world.index_at(1, 1)
	var distant_before: Dictionary = _cell_snapshot(world, distant_index)
	var terrain_before: PackedByteArray = world.terrain.duplicate()
	var water_before: PackedFloat32Array = world.water.duplicate()
	var revision_before: int = world.resource_revision

	var result: Dictionary = world.apply_terrain_edits([
		{"x": 5, "y": 5, "height_after": 0.75},
	])
	_expect_true(bool(result.get("applied", false)), "public terrain edit applies")
	_expect_true(bool(result.get("changed", false)), "height edit reports domain change")
	_expect_equal(int(result.get("changed_cells", 0)), 1, "one height cell changed")
	_expect_equal(
		int(result.get("recomputed_cells", 0)),
		5,
		"one interior edit dirties the cell and four cardinal neighbors"
	)
	_expect_equal(
		world.resource_revision,
		revision_before + 1,
		"terrain edit advances revision once"
	)
	_expect_true(
		is_equal_approx(world.height_field[target_index], 0.75),
		"public terrain edit changes the authoritative height"
	)
	_expect_true(world.slope[target_index] > 0.0, "edited height recomputes slope")
	_expect_equal(
		world.get_walkability(target_index),
		0.0,
		"blocking slope updates normalized walkability"
	)
	_expect_false(
		world.is_walkable_at_position(Vector2(5.5, 5.5)),
		"height-derived slope affects the mechanical walkability contract"
	)
	_expect_equal(
		_cell_snapshot(world, distant_index),
		distant_before,
		"distant cell domain data remains byte-for-byte stable"
	)
	_expect_true(
		_bytes_equal(world.terrain, terrain_before)
		and _floats_equal(world.water, water_before),
		"height edit leaves terrain and water arrays untouched"
	)

	var unchanged_revision: int = world.resource_revision
	var unchanged: Dictionary = world.apply_height_edits([
		{"x": 5, "y": 5, "height_after": 0.75},
	])
	_expect_false(bool(unchanged.get("changed", true)), "idempotent edit reports no change")
	_expect_equal(
		world.resource_revision,
		unchanged_revision,
		"idempotent edit does not advance revision"
	)
	return true

func test_invalid_edits_are_atomic() -> bool:
	var world: WorldGridScript = _flat_world()
	world.terrain[world.index_at(6, 5)] = WorldGridScript.TerrainType.OCEAN
	world.recompute_biome_fields()
	var before: Dictionary = _domain_snapshot(world)
	var mixed: Dictionary = world.apply_terrain_edits([
		{"x": 5, "y": 5, "height_after": 0.4},
		{"x": 6, "y": 5, "height_after": 0.4},
	])
	_expect_false(bool(mixed.get("applied", true)), "mixed land/ocean edit rejects")
	_expect_equal(_domain_snapshot(world), before, "mixed invalid edit leaves no partial state")
	_expect_true(
		_errors_contain(mixed.get("errors", []), "target_is_ocean"),
		"mixed rejection explains the ocean cell"
	)

	var duplicate: Dictionary = world.apply_terrain_edits([
		{"x": 5, "y": 5, "height_after": 0.2},
		{"x": 5, "y": 5, "height_after": 0.3},
	])
	_expect_false(bool(duplicate.get("applied", true)), "duplicate-cell edit rejects")
	_expect_equal(_domain_snapshot(world), before, "duplicate rejection is atomic")
	return true

func test_finite_bounds_and_repeat_application() -> bool:
	var world: WorldGridScript = _flat_world()
	var before: Dictionary = _domain_snapshot(world)
	for invalid_height: float in [NAN, INF, -1.01, 1.01]:
		var result: Dictionary = world.apply_terrain_edits([
			{"x": 5, "y": 5, "height_after": invalid_height},
		])
		_expect_false(
			bool(result.get("applied", true)),
			"invalid finite height %.2f rejects" % invalid_height
		)
		_expect_equal(
			_domain_snapshot(world),
			before,
			"invalid finite height leaves the domain unchanged"
		)

	var invalid_position: Vector2 = Vector2(NAN, INF)
	_expect_true(
		is_finite(world.get_height_at_position(invalid_position)),
		"non-finite height position returns a finite fallback"
	)
	_expect_equal(
		world.get_slope_at_position(invalid_position),
		0.0,
		"non-finite slope position returns zero"
	)
	_expect_equal(
		world.get_water_depth_at_position(invalid_position),
		0.0,
		"non-finite water position returns zero depth"
	)
	_expect_equal(
		world.get_walkability_at_position(invalid_position),
		0.0,
		"non-finite walkability position returns zero"
	)

	var repeat_one: WorldGridScript = _flat_world()
	var repeat_two: WorldGridScript = _flat_world()
	var edits: Array = [
		{"x": 4, "y": 4, "height_after": 0.4},
		{"x": 5, "y": 4, "height_after": 0.2},
		{"x": 4, "y": 5, "height_after": 0.0},
	]
	var result_one: Dictionary = repeat_one.apply_terrain_edits(edits)
	var result_two: Dictionary = repeat_two.apply_terrain_edits(edits)
	_expect_equal(
		_domain_snapshot(repeat_one),
		_domain_snapshot(repeat_two),
		"identical terrain edit operations repeat deterministically"
	)
	_expect_equal(
		result_one,
		result_two,
		"identical terrain edit operations produce deterministic audit data"
	)
	return true

func test_height_edits_preserve_water_and_reject_ocean() -> bool:
	var world: WorldGridScript = WorldGridScript.new(
		48,
		48,
		9182,
		"temperate"
	)
	var land_index: int = -1
	for index in range(world.terrain.size()):
		if (
			world.terrain[index] != WorldGridScript.TerrainType.OCEAN
			and world.terrain[index] != WorldGridScript.TerrainType.FRESH_WATER
		):
			land_index = index
			break
	_expect_true(land_index >= 0, "generated world provides an editable land cell")
	var land_x: int = land_index % world.width
	var land_y: int = land_index / world.width
	var terrain_before: PackedByteArray = world.terrain.duplicate()
	var water_before: PackedFloat32Array = world.water.duplicate()
	var lowered: Dictionary = world.apply_terrain_edits([
		{"x": land_x, "y": land_y, "height_after": -0.8},
	])
	_expect_true(bool(lowered.get("changed", false)), "lowering below sea level changes height")
	_expect_true(
		_bytes_equal(world.terrain, terrain_before)
		and _floats_equal(world.water, water_before),
		"lowering terrain does not automatically create or move water"
	)

	var ocean_before: Dictionary = _domain_snapshot(world)
	var ocean_edit: Dictionary = world.apply_terrain_edits([
		{"x": 0, "y": 0, "height_after": 0.5},
	])
	_expect_false(bool(ocean_edit.get("applied", true)), "ocean edit is rejected")
	_expect_equal(_domain_snapshot(world), ocean_before, "ocean rejection leaves state unchanged")
	_expect_equal(
		world.get_water_depth_at_position(Vector2(0.5, 0.5)),
		1.0,
		"ocean remains normalized full-depth water"
	)
	return true

func test_200_seed_domain_sweep() -> bool:
	var failures: int = 0
	var distinct_maps: Dictionary = {}
	var minimum_height_range: float = INF
	for seed in range(10000, 10200):
		var world_one: WorldGridScript = WorldGridScript.new(
			24,
			24,
			seed,
			"temperate"
		)
		var world_two: WorldGridScript = WorldGridScript.new(
			24,
			24,
			seed,
			"temperate"
		)
		if (
			not _bytes_equal(world_one.terrain, world_two.terrain)
			or not _floats_equal(world_one.height_field, world_two.height_field)
			or not _floats_equal(world_one.slope, world_two.slope)
			or not _ints_equal(world_one.biome_ids, world_two.biome_ids)
			or not _floats_equal(world_one.walkability, world_two.walkability)
		):
			failures += 1

		var minimum: float = INF
		var maximum: float = -INF
		var finite_fields: bool = true
		for index in range(world_one.terrain.size()):
			var altitude: float = world_one.height_field[index]
			var slope_value: float = world_one.slope[index]
			if (
				not is_finite(altitude)
				or not is_finite(slope_value)
				or altitude < WorldGridScript.MIN_TERRAIN_HEIGHT
				or altitude > WorldGridScript.MAX_TERRAIN_HEIGHT
				or slope_value < 0.0
			):
				finite_fields = false
			if world_one.terrain[index] != WorldGridScript.TerrainType.OCEAN:
				minimum = minf(minimum, altitude)
				maximum = maxf(maximum, altitude)
		if not finite_fields or maximum - minimum <= 0.0:
			failures += 1
		minimum_height_range = minf(minimum_height_range, maximum - minimum)
		distinct_maps[_domain_fingerprint(world_one)] = true

	_expect_equal(failures, 0, "200-seed domain sweep has zero failures")
	_expect_equal(
		distinct_maps.size(),
		200,
		"200-seed domain sweep produces 200 distinct macro maps"
	)
	_expect_true(
		minimum_height_range >= 0.25,
		"every swept seed retains measurable medium relief"
	)
	print(
		"TERRAIN_DOMAIN_200_SEED_SWEEP seeds=200 failures=%d distinct_maps=%d minimum_height_range=%.4f"
		% [failures, distinct_maps.size(), minimum_height_range]
	)
	return true

func _flat_world() -> WorldGridScript:
	var world: WorldGridScript = WorldGridScript.new(12, 12, 1234, "temperate")
	for index in range(world.terrain.size()):
		world.terrain[index] = WorldGridScript.TerrainType.GRASS
		world.water[index] = 0.0
		world.food[index] = 0.0
		world.base_capacity[index] = 5.0
		world.capacity[index] = 5.0
		world.height_field[index] = 0.10
		world.moisture[index] = 0.5
		world.temperature[index] = 22.0
	world.recompute_biome_fields()
	world.resource_revision = 1
	return world

func _find_land_index(p_world: WorldGridScript) -> int:
	for index in range(p_world.terrain.size()):
		if (
			p_world.terrain[index] != WorldGridScript.TerrainType.OCEAN
			and p_world.terrain[index] != WorldGridScript.TerrainType.FRESH_WATER
		):
			return index
	return 0

func _land_height_range(p_world: WorldGridScript) -> float:
	var minimum: float = INF
	var maximum: float = -INF
	for index in range(p_world.terrain.size()):
		if p_world.terrain[index] == WorldGridScript.TerrainType.OCEAN:
			continue
		minimum = minf(minimum, p_world.height_field[index])
		maximum = maxf(maximum, p_world.height_field[index])
	return maximum - minimum

func _cell_snapshot(p_world: WorldGridScript, p_index: int) -> Dictionary:
	return {
		"terrain": int(p_world.terrain[p_index]),
		"water": float(p_world.water[p_index]),
		"capacity": float(p_world.capacity[p_index]),
		"height": float(p_world.height_field[p_index]),
		"slope": float(p_world.slope[p_index]),
		"biome": int(p_world.biome_ids[p_index]),
		"walkability": float(p_world.walkability[p_index]),
	}

func _domain_snapshot(p_world: WorldGridScript) -> Dictionary:
	return {
		"terrain": _byte_array(p_world.terrain),
		"water": _float_array(p_world.water),
		"food": _float_array(p_world.food),
		"capacity": _float_array(p_world.capacity),
		"height": _float_array(p_world.height_field),
		"slope": _float_array(p_world.slope),
		"biome_ids": _int_array(p_world.biome_ids),
		"walkability": _float_array(p_world.walkability),
		"resource_revision": p_world.resource_revision,
	}

func _domain_fingerprint(p_world: WorldGridScript) -> int:
	var digest: int = 0
	for index in range(p_world.terrain.size()):
		digest = (
			digest * 1103515245
			+ int(p_world.terrain[index]) * 12345
			+ floori(p_world.height_field[index] * 100000.0) * 97
			+ floori(p_world.slope[index] * 100000.0) * 193
			+ index
		) & 0x7FFFFFFF
	return digest

func _errors_contain(p_errors: Variant, p_fragment: String) -> bool:
	if typeof(p_errors) != TYPE_ARRAY:
		return false
	for error: Variant in p_errors:
		if str(error).contains(p_fragment):
			return true
	return false

func _byte_array(p_values: PackedByteArray) -> Array:
	var result: Array = []
	for value: int in p_values:
		result.append(int(value))
	return result

func _float_array(p_values: PackedFloat32Array) -> Array:
	var result: Array = []
	for value: float in p_values:
		result.append(float(value))
	return result

func _int_array(p_values: PackedInt32Array) -> Array:
	var result: Array = []
	for value: int in p_values:
		result.append(int(value))
	return result

func _bytes_equal(p_left: PackedByteArray, p_right: PackedByteArray) -> bool:
	if p_left.size() != p_right.size():
		return false
	for index in range(p_left.size()):
		if p_left[index] != p_right[index]:
			return false
	return true

func _floats_equal(
	p_left: PackedFloat32Array,
	p_right: PackedFloat32Array
) -> bool:
	if p_left.size() != p_right.size():
		return false
	for index in range(p_left.size()):
		if p_left[index] != p_right[index]:
			return false
	return true

func _ints_equal(p_left: PackedInt32Array, p_right: PackedInt32Array) -> bool:
	if p_left.size() != p_right.size():
		return false
	for index in range(p_left.size()):
		if p_left[index] != p_right[index]:
			return false
	return true

func _expect_equal(p_actual: Variant, p_expected: Variant, p_label: String) -> void:
	if p_actual == p_expected:
		_passed += 1
		return
	_failures += 1
	push_error(
		"FAIL: %s expected %s, got %s"
		% [p_label, str(p_expected), str(p_actual)]
	)

func _expect_true(p_value: bool, p_label: String) -> void:
	_expect_equal(p_value, true, p_label)

func _expect_false(p_value: bool, p_label: String) -> void:
	_expect_equal(p_value, false, p_label)
