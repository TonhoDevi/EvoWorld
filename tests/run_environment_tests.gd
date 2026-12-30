extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const DayCycleScript = preload("res://src/environment/day_cycle.gd")

var _failures: int = 0

func _initialize() -> void:
	_run()

func _run() -> void:
	print("EvoWorld environment test runner")
	_test_seeded_biomes()
	_test_resource_field()
	_test_day_cycle()
	print("Environment tests: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)

func _check(condition: bool, name: String) -> void:
	if condition:
		print("PASS: " + name)
	else:
		push_error("FAIL: " + name)
		_failures += 1

func _test_seeded_biomes() -> void:
	var world_one: WorldGridScript = WorldGridScript.new(48, 48, 4242, "temperate")
	var world_two: WorldGridScript = WorldGridScript.new(48, 48, 4242, "temperate")

	var same_seed: bool = true
	for i in range(world_one.terrain.size()):
		if world_one.terrain[i] != world_two.terrain[i]:
			same_seed = false
			print(
				"Terrain mismatch index=%d seed1=%d seed2=%d"
				% [i, world_one.terrain[i], world_two.terrain[i]]
			)
			break
	_check(same_seed, "same seed creates identical terrain")
	_check(world_one.is_ocean_at_position(Vector2(0.5, 24.0)), "ocean border remains infranqueable")
	_check(world_one.get_terrain_at(world_one.ocean_margin, 24) == WorldGridScript.TerrainType.BEACH, "coast contains beach")

	var has_forest: bool = false
	var has_fresh_water: bool = false
	for i in range(world_one.terrain.size()):
		has_forest = has_forest or world_one.terrain[i] == WorldGridScript.TerrainType.FOREST
		has_fresh_water = has_fresh_water or world_one.terrain[i] == WorldGridScript.TerrainType.FRESH_WATER
	_check(has_forest, "temperate preset creates forest")
	_check(has_fresh_water, "temperate preset creates freshwater")

func _test_resource_field() -> void:
	var world: WorldGridScript = WorldGridScript.new(48, 48, 4242, "temperate")
	var forest_capacity: float = 0.0
	var grass_capacity: float = 0.0
	var forest_count: int = 0
	var grass_count: int = 0

	for i in range(world.terrain.size()):
		match world.terrain[i]:
			WorldGridScript.TerrainType.FOREST:
				forest_capacity += world.capacity[i]
				forest_count += 1
			WorldGridScript.TerrainType.GRASS:
				grass_capacity += world.capacity[i]
				grass_count += 1

	_check(forest_count > 0 and grass_count > 0, "resource field has forest and grass")
	_check(
		forest_capacity / float(forest_count) > grass_capacity / float(grass_count),
		"forest has greater average food capacity"
	)

	var before: float = 0.0
	for i in range(world.food.size()):
		before += world.food[i]
	world._add_resource_bloom()
	var after: float = 0.0
	for i in range(world.food.size()):
		after += world.food[i]
	_check(after >= before, "resource bloom never removes food")

	var step_before: float = after
	world.step(1.0)
	var step_after: float = 0.0
	for i in range(world.food.size()):
		step_after += world.food[i]
	_check(step_after >= 0.0, "resource field stays finite")
	_check(absf(step_after - step_before) < world.width * world.height * 9.0, "resource step has bounded change")

func _test_day_cycle() -> void:
	var cycle: DayCycleScript = DayCycleScript.new(4242, 180.0)
	cycle.elapsed_seconds = 179.9
	cycle.step(0.2)
	_check(cycle.phase >= 0.0 and cycle.phase < 1.0, "day cycle wraps")
	_check(cycle.get_daylight() >= 0.12, "night retains minimum visibility")
