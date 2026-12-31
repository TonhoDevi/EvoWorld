extends SceneTree

const BiomeClassifierScript = preload("res://src/world/biomes/biome_classifier.gd")
const BiomeDefinitionScript = preload("res://src/world/biomes/biome_definition.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	print("EvoWorld biome classifier tests")
	_test_typed_definitions()
	_test_thresholds()
	_test_deterministic_mappings()
	_test_boundary_precedence()
	_test_seed_sweep_does_not_mutate_world()
	print("Biome classifier tests: %d passed, %d failures" % [_passed, _failures])
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)

func _test_typed_definitions() -> void:
	var definitions: Array[BiomeDefinitionScript] = BiomeClassifierScript.get_all_definitions()
	_check(definitions.size() == 14, "all fourteen biome definitions are registered")

	var expected: Array = [
		[BiomeClassifierScript.BiomeType.TEMPERATE_FOREST, &"temperate_forest", "Temperate Forest", 1.35, 1.50, 1.25],
		[BiomeClassifierScript.BiomeType.GRASSLAND, &"grassland", "Grassland", 1.00, 1.00, 0.65],
		[BiomeClassifierScript.BiomeType.WETLAND, &"wetland", "Wetland", 1.10, 1.35, 0.55],
		[BiomeClassifierScript.BiomeType.ROCKY_HIGHLANDS, &"rocky_highlands", "Rocky Highlands", 0.45, 0.30, 1.10],
		[BiomeClassifierScript.BiomeType.SEMIARID, &"semiarid", "Semiarid", 0.50, 0.40, 0.35],
		[BiomeClassifierScript.BiomeType.COLD, &"cold", "Cold", 0.55, 0.35, 0.75],
		[BiomeClassifierScript.BiomeType.SAVANNA, &"savanna", "Savanna", 0.85, 0.80, 0.45],
		[BiomeClassifierScript.BiomeType.ALPINE, &"alpine", "Alpine", 0.40, 0.35, 0.85],
		[BiomeClassifierScript.BiomeType.MARSH, &"marsh", "Marsh", 1.15, 1.40, 0.75],
		[BiomeClassifierScript.BiomeType.TUNDRA, &"tundra", "Tundra", 0.28, 0.22, 0.90],
		[BiomeClassifierScript.BiomeType.TAIGA, &"taiga", "Taiga", 0.72, 1.10, 1.20],
		[BiomeClassifierScript.BiomeType.SWAMP, &"swamp", "Swamp", 1.22, 1.48, 0.62],
		[BiomeClassifierScript.BiomeType.STONY_DESERT, &"stony_desert", "Stony Desert", 0.30, 0.18, 0.25],
		[BiomeClassifierScript.BiomeType.TROPICAL_COAST, &"tropical_coast", "Tropical Coast", 1.08, 1.22, 0.72],
	]
	var ids: Dictionary = {}
	var keys: Dictionary = {}

	for i in range(expected.size()):
		var row: Array = expected[i] as Array
		var definition: BiomeDefinitionScript = definitions[i]
		_check(definition.is_valid(), "%s definition is valid" % String(row[1]))
		_check(definition.id == int(row[0]) and definition.id == i, "%s definition id is stable" % String(row[1]))
		_check(definition.key == StringName(row[1]), "%s definition key is stable" % String(row[1]))
		_check(definition.display_name == String(row[2]), "%s display name is stable" % String(row[1]))
		_check(
			is_equal_approx(definition.resource_capacity_multiplier, float(row[3])),
			"%s resource multiplier is stable" % String(row[1])
		)
		_check(
			is_equal_approx(definition.vegetation_capacity_multiplier, float(row[4])),
			"%s vegetation multiplier is stable" % String(row[1])
		)
		_check(
			is_equal_approx(definition.shelter_capacity_multiplier, float(row[5])),
			"%s shelter multiplier is stable" % String(row[1])
		)
		ids[definition.id] = true
		keys[definition.key] = true

	_check(ids.size() == expected.size(), "biome definition ids are unique")
	_check(keys.size() == expected.size(), "biome definition keys are unique")

	var first: BiomeDefinitionScript = BiomeClassifierScript.get_definition(
		BiomeClassifierScript.BiomeType.TEMPERATE_FOREST
	)
	first.resource_capacity_multiplier = 0.0
	var fresh: BiomeDefinitionScript = BiomeClassifierScript.get_definition(
		BiomeClassifierScript.BiomeType.TEMPERATE_FOREST
	)
	_check(
		is_equal_approx(fresh.resource_capacity_multiplier, 1.35),
		"definition lookup returns pure, fresh data"
	)

func _test_thresholds() -> void:
	_check(
		BiomeClassifierScript.classify(
			0.10,
			0.05,
			0.60,
			BiomeClassifierScript.COLD_TEMPERATURE_MAX,
			0.70,
			0.00
		) == BiomeClassifierScript.BiomeType.COLD,
		"cold temperature maximum is inclusive"
	)
	_check(
		BiomeClassifierScript.classify(
			0.10,
			0.05,
			0.45,
			BiomeClassifierScript.COLD_TEMPERATURE_MAX + 0.000001,
			0.70,
			0.00
		) == BiomeClassifierScript.BiomeType.TAIGA,
		"temperature above cold maximum enters the cool forest biome"
	)

	_check(
		BiomeClassifierScript.classify(
			BiomeClassifierScript.WETLAND_ALTITUDE_MAX,
			BiomeClassifierScript.WETLAND_SLOPE_MAX,
			0.20,
			18.0,
			0.10,
			BiomeClassifierScript.WETLAND_WATER_MIN
		) == BiomeClassifierScript.BiomeType.WETLAND,
		"wetland water, altitude and slope thresholds are inclusive"
	)
	_check(
		BiomeClassifierScript.classify(
			BiomeClassifierScript.WETLAND_ALTITUDE_MAX + 0.000001,
			0.0,
			0.20,
			18.0,
			0.10,
			BiomeClassifierScript.WETLAND_WATER_MIN
		) == BiomeClassifierScript.BiomeType.SEMIARID,
		"wetland rejects altitude above its maximum"
	)
	_check(
		BiomeClassifierScript.classify(
			0.0,
			0.0,
			0.20,
			18.0,
			0.10,
			BiomeClassifierScript.WETLAND_WATER_MIN - 0.000001
		) == BiomeClassifierScript.BiomeType.SEMIARID,
		"water below wetland minimum leaves wetland"
	)
	_check(
		BiomeClassifierScript.classify(
			0.0,
			BiomeClassifierScript.WETLAND_SLOPE_MAX + 0.000001,
			0.20,
			18.0,
			0.10,
			BiomeClassifierScript.WETLAND_WATER_MIN
		) == BiomeClassifierScript.BiomeType.ROCKY_HIGHLANDS,
		"wetland rejects slope above its maximum"
	)

	_check(
		BiomeClassifierScript.classify(
			BiomeClassifierScript.ROCKY_ALTITUDE_MIN,
			0.0,
			0.45,
			18.0,
			0.70,
			0.0
		) == BiomeClassifierScript.BiomeType.ROCKY_HIGHLANDS,
		"rocky altitude minimum is inclusive"
	)
	_check(
		BiomeClassifierScript.classify(
			BiomeClassifierScript.ROCKY_ALTITUDE_MIN - 0.000001,
			0.0,
			0.45,
			18.0,
			0.70,
			0.0
		) == BiomeClassifierScript.BiomeType.GRASSLAND,
		"altitude below rocky minimum leaves rocky highlands"
	)
	_check(
		BiomeClassifierScript.classify(
			0.10,
			BiomeClassifierScript.ROCKY_SLOPE_MIN,
			0.45,
			18.0,
			0.70,
			0.0
		) == BiomeClassifierScript.BiomeType.ROCKY_HIGHLANDS,
		"rocky slope minimum is inclusive"
	)
	_check(
		BiomeClassifierScript.classify(
			0.10,
			BiomeClassifierScript.ROCKY_SLOPE_MIN - 0.000001,
			0.45,
			18.0,
			0.70,
			0.0
		) == BiomeClassifierScript.BiomeType.GRASSLAND,
		"slope below rocky minimum leaves rocky highlands"
	)

	_check(
		BiomeClassifierScript.classify(
			0.10,
			0.0,
			BiomeClassifierScript.SEMIARID_MOISTURE_MAX,
			18.0,
			BiomeClassifierScript.SEMIARID_SOIL_MAX,
			0.0
		) == BiomeClassifierScript.BiomeType.SEMIARID,
		"semiarid moisture and soil maxima are inclusive"
	)
	_check(
		BiomeClassifierScript.classify(
			0.10,
			0.0,
			BiomeClassifierScript.SEMIARID_MOISTURE_MAX + 0.000001,
			18.0,
			BiomeClassifierScript.SEMIARID_SOIL_MAX,
			0.0
		) == BiomeClassifierScript.BiomeType.GRASSLAND,
		"moisture above semiarid maximum leaves semiarid biome"
	)
	_check(
		BiomeClassifierScript.classify(
			0.10,
			0.0,
			BiomeClassifierScript.SEMIARID_MOISTURE_MAX,
			18.0,
			BiomeClassifierScript.SEMIARID_SOIL_MAX + 0.000001,
			0.0
		) == BiomeClassifierScript.BiomeType.GRASSLAND,
		"soil above semiarid maximum leaves semiarid biome"
	)

	_check(
		BiomeClassifierScript.classify(
			0.10,
			0.0,
			BiomeClassifierScript.FOREST_MOISTURE_MIN,
			18.0,
			BiomeClassifierScript.FOREST_SOIL_MIN,
			0.0
		) == BiomeClassifierScript.BiomeType.TEMPERATE_FOREST,
		"forest moisture and soil minima are inclusive"
	)
	_check(
		BiomeClassifierScript.classify(
			0.10,
			0.0,
			BiomeClassifierScript.FOREST_MOISTURE_MIN - 0.000001,
			18.0,
			BiomeClassifierScript.FOREST_SOIL_MIN,
			0.0
		) == BiomeClassifierScript.BiomeType.GRASSLAND,
		"moisture below forest minimum leaves temperate forest"
	)
	_check(
		BiomeClassifierScript.classify(
			0.10,
			0.0,
			BiomeClassifierScript.FOREST_MOISTURE_MIN,
			18.0,
			BiomeClassifierScript.FOREST_SOIL_MIN - 0.000001,
			0.0
		) == BiomeClassifierScript.BiomeType.GRASSLAND,
		"soil below forest minimum leaves temperate forest"
	)

func _test_deterministic_mappings() -> void:
	var classifier: BiomeClassifierScript = BiomeClassifierScript.new()
	_check(
		classifier.classify(0.10, 0.02, 0.45, 18.0, 0.70, 0.0)
		== BiomeClassifierScript.BiomeType.GRASSLAND,
		"stateless classifier supports instance use"
	)

	var cases: Array = [
		[[0.15, 0.02, 0.72, 18.0, 0.80, 0.0], BiomeClassifierScript.BiomeType.TEMPERATE_FOREST],
		[[0.10, 0.02, 0.45, 18.0, 0.70, 0.0], BiomeClassifierScript.BiomeType.GRASSLAND],
		[[0.00, 0.02, 0.60, 18.0, 0.60, 1.0], BiomeClassifierScript.BiomeType.WETLAND],
		[[0.50, 0.02, 0.45, 18.0, 0.70, 0.0], BiomeClassifierScript.BiomeType.ROCKY_HIGHLANDS],
		[[0.10, 0.02, 0.20, 18.0, 0.20, 0.0], BiomeClassifierScript.BiomeType.SEMIARID],
		[[0.10, 0.02, 0.60, 2.0, 0.70, 0.0], BiomeClassifierScript.BiomeType.COLD],
		[[0.12, 0.02, 0.40, 22.0, 0.70, 0.0], BiomeClassifierScript.BiomeType.SAVANNA],
		[[0.75, 0.15, 0.65, 7.0, 0.70, 0.0], BiomeClassifierScript.BiomeType.ALPINE],
		[[0.05, 0.05, 0.80, 18.0, 0.70, 0.0], BiomeClassifierScript.BiomeType.MARSH],
		[[0.10, 0.02, 0.30, 2.0, 0.60, 0.0], BiomeClassifierScript.BiomeType.TUNDRA],
		[[0.12, 0.03, 0.65, 8.0, 0.70, 0.0], BiomeClassifierScript.BiomeType.TAIGA],
		[[0.02, 0.02, 0.90, 18.0, 0.90, 1.0], BiomeClassifierScript.BiomeType.SWAMP],
		[[0.12, 0.04, 0.20, 31.0, 0.15, 0.0], BiomeClassifierScript.BiomeType.STONY_DESERT],
		[[0.02, 0.03, 0.62, 28.0, 0.70, 0.0], BiomeClassifierScript.BiomeType.TROPICAL_COAST],
	]

	for test_case: Array in cases:
		var values: Array = test_case[0] as Array
		var expected_type: int = int(test_case[1])
		for repetition in range(4):
			var actual_type: int = BiomeClassifierScript.classify(
				float(values[0]),
				float(values[1]),
				float(values[2]),
				float(values[3]),
				float(values[4]),
				float(values[5])
			)
			_check(
				actual_type == expected_type,
				"mapping %d repetition %d is deterministic" % [expected_type, repetition]
			)
			_check(
				BiomeClassifierScript.classify_definition(
					float(values[0]),
					float(values[1]),
					float(values[2]),
					float(values[3]),
					float(values[4]),
					float(values[5])
				).id == actual_type,
				"mapping %d repetition %d resolves its definition" % [expected_type, repetition]
			)

func _test_boundary_precedence() -> void:
	_check(
		BiomeClassifierScript.classify(0.05, 0.05, 0.60, 18.0, 0.60, 1.0)
		== BiomeClassifierScript.BiomeType.WETLAND,
		"standing water distinguishes wetland from marsh"
	)
	_check(
		BiomeClassifierScript.classify(0.85, 0.05, 0.60, 4.0, 0.70, 0.0)
		== BiomeClassifierScript.BiomeType.COLD,
		"cold summits take precedence over alpine"
	)
	_check(
		BiomeClassifierScript.classify(0.12, 0.02, 0.40, 17.0, 0.70, 0.0)
		== BiomeClassifierScript.BiomeType.GRASSLAND,
		"cool grassland is not savanna"
	)
	_check(
		BiomeClassifierScript.classify(
			0.50,
			0.50,
			0.10,
			BiomeClassifierScript.COLD_TEMPERATURE_MAX,
			0.10,
			1.0
		) == BiomeClassifierScript.BiomeType.TUNDRA,
		"dry cold takes precedence over water, relief and aridity"
	)
	_check(
		BiomeClassifierScript.classify(
			0.0,
			0.19,
			0.10,
			18.0,
			0.10,
			1.0
		) == BiomeClassifierScript.BiomeType.WETLAND,
		"wetland takes precedence over relief and aridity"
	)
	_check(
		BiomeClassifierScript.classify(
			BiomeClassifierScript.ROCKY_ALTITUDE_MIN,
			0.0,
			0.10,
			18.0,
			0.10,
			0.0
		) == BiomeClassifierScript.BiomeType.ROCKY_HIGHLANDS,
		"relief takes precedence over semiaridity"
	)
	_check(
		BiomeClassifierScript.classify(
			0.10,
			0.0,
			0.70,
			18.0,
			0.20,
			0.0
		) == BiomeClassifierScript.BiomeType.GRASSLAND,
		"high moisture with poor soil falls back to grassland"
	)

func _test_seed_sweep_does_not_mutate_world() -> void:
	var all_types_valid: bool = true
	var repeatable: bool = true
	var worlds_preserved: bool = true
	var wetland_present_every_seed: bool = true
	var grassland_present_every_seed: bool = true
	var cold_absent_every_seed: bool = true
	var proportions_bounded: bool = true
	var classified_cells: int = 0
	var seed_count: int = 0
	var totals: Array[int] = []
	totals.resize(BiomeClassifierScript.BiomeType.size())
	var minimum_fraction: Array[float] = []
	minimum_fraction.resize(totals.size())
	minimum_fraction.fill(1.0)
	var maximum_fraction: Array[float] = []
	maximum_fraction.resize(totals.size())

	for seed in range(10000, 10200):
		seed_count += 1
		var world: WorldGridScript = WorldGridScript.new(24, 24, seed, "temperate")
		var terrain_before: PackedByteArray = world.terrain.duplicate()
		var height_before: PackedFloat32Array = world.height_field.duplicate()
		var moisture_before: PackedFloat32Array = world.moisture.duplicate()
		var temperature_before: PackedFloat32Array = world.temperature.duplicate()
		var water_before: PackedFloat32Array = world.water.duplicate()
		var food_before: PackedFloat32Array = world.food.duplicate()
		var capacity_before: PackedFloat32Array = world.capacity.duplicate()
		var per_seed: Array[int] = []
		per_seed.resize(totals.size())
		var eligible_cells: int = 0

		for y in range(world.height):
			for x in range(world.width):
				var index: int = world.index_at(x, y)
				var terrain_type: int = int(world.terrain[index])
				if terrain_type == WorldGridScript.TerrainType.OCEAN:
					continue

				eligible_cells += 1
				var altitude: float = world.height_field[index]
				var slope: float = _sample_slope(world, x, y)
				var moisture: float = world.moisture[index]
				var temperature: float = world.temperature[index]
				var soil: float = _soil_proxy(terrain_type)
				var water: float = world.water[index] / 100.0
				var biome_type: int = BiomeClassifierScript.classify(
					altitude,
					slope,
					moisture,
					temperature,
					soil,
					water
				)
				var repeated_type: int = BiomeClassifierScript.classify(
					altitude,
					slope,
					moisture,
					temperature,
					soil,
					water
				)

				if biome_type < 0 or biome_type >= totals.size():
					all_types_valid = false
					continue
				if repeated_type != biome_type:
					repeatable = false
				per_seed[biome_type] += 1
				totals[biome_type] += 1
				classified_cells += 1

		if per_seed[BiomeClassifierScript.BiomeType.WETLAND] == 0:
			wetland_present_every_seed = false
		if per_seed[BiomeClassifierScript.BiomeType.GRASSLAND] == 0:
			grassland_present_every_seed = false
		if per_seed[BiomeClassifierScript.BiomeType.COLD] != 0:
			cold_absent_every_seed = false

		for biome_type in range(totals.size()):
			var fraction: float = float(per_seed[biome_type]) / float(maxi(eligible_cells, 1))
			minimum_fraction[biome_type] = minf(minimum_fraction[biome_type], fraction)
			maximum_fraction[biome_type] = maxf(maximum_fraction[biome_type], fraction)
			if fraction < 0.0 or fraction > 0.95:
				proportions_bounded = false

		if (
			not _packed_byte_arrays_equal(world.terrain, terrain_before)
			or not _packed_float_arrays_equal(world.height_field, height_before)
			or not _packed_float_arrays_equal(world.moisture, moisture_before)
			or not _packed_float_arrays_equal(world.temperature, temperature_before)
			or not _packed_float_arrays_equal(world.water, water_before)
			or not _packed_float_arrays_equal(world.food, food_before)
			or not _packed_float_arrays_equal(world.capacity, capacity_before)
		):
			worlds_preserved = false

	_check(seed_count == 200, "sweep visits exactly 200 seeds")
	_check(classified_cells > 0, "sweep classifies generated world data")
	_check(all_types_valid, "200-seed sweep only returns registered biome types")
	_check(repeatable, "200-seed sweep mappings are deterministic")
	_check(worlds_preserved, "200-seed sweep does not mutate existing terrain fields")
	_check(wetland_present_every_seed, "temperate seed sweep preserves a wetland contribution")
	_check(grassland_present_every_seed, "temperate seed sweep preserves a grassland contribution")
	_check(cold_absent_every_seed, "temperate seed sweep stays above the cold threshold")
	_check(proportions_bounded, "biome proportions remain within 0.0-0.95 per seed")
	_check(
		totals[BiomeClassifierScript.BiomeType.TEMPERATE_FOREST] > 0
		and totals[BiomeClassifierScript.BiomeType.SEMIARID] > 0,
		"sweep observes temperate forest and semiarid cells"
	)
	_check(
		_minimum_fraction_valid(minimum_fraction)
		and _maximum_fraction_valid(maximum_fraction),
		"sweep records finite minimum and maximum biome proportions"
	)

func _sample_slope(p_world: WorldGridScript, p_x: int, p_y: int) -> float:
	var index: int = p_world.index_at(p_x, p_y)
	var center_height: float = p_world.height_field[index]
	var maximum_delta: float = 0.0
	if p_x > 0:
		maximum_delta = maxf(
			maximum_delta,
			absf(p_world.height_field[p_world.index_at(p_x - 1, p_y)] - center_height)
		)
	if p_x + 1 < p_world.width:
		maximum_delta = maxf(
			maximum_delta,
			absf(p_world.height_field[p_world.index_at(p_x + 1, p_y)] - center_height)
		)
	if p_y > 0:
		maximum_delta = maxf(
			maximum_delta,
			absf(p_world.height_field[p_world.index_at(p_x, p_y - 1)] - center_height)
		)
	if p_y + 1 < p_world.height:
		maximum_delta = maxf(
			maximum_delta,
			absf(p_world.height_field[p_world.index_at(p_x, p_y + 1)] - center_height)
		)
	return maximum_delta

func _soil_proxy(p_terrain_type: int) -> float:
	match p_terrain_type:
		WorldGridScript.TerrainType.FOREST:
			return 0.85
		WorldGridScript.TerrainType.GRASS:
			return 0.70
		WorldGridScript.TerrainType.DRYLAND:
			return 0.20
		WorldGridScript.TerrainType.BEACH:
			return 0.25
		WorldGridScript.TerrainType.FRESH_WATER:
			return 0.60
	return 0.50

func _minimum_fraction_valid(p_values: Array[float]) -> bool:
	for value: float in p_values:
		if not is_finite(value) or value < 0.0 or value > 1.0:
			return false
	return true

func _maximum_fraction_valid(p_values: Array[float]) -> bool:
	for value: float in p_values:
		if not is_finite(value) or value < 0.0 or value > 1.0:
			return false
	return true

func _packed_byte_arrays_equal(p_left: PackedByteArray, p_right: PackedByteArray) -> bool:
	if p_left.size() != p_right.size():
		return false
	for i in range(p_left.size()):
		if p_left[i] != p_right[i]:
			return false
	return true

func _packed_float_arrays_equal(p_left: PackedFloat32Array, p_right: PackedFloat32Array) -> bool:
	if p_left.size() != p_right.size():
		return false
	for i in range(p_left.size()):
		if p_left[i] != p_right[i]:
			return false
	return true
