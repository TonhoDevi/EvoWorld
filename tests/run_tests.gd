extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const FixedStepClockScript = preload("res://src/core/fixed_step_clock.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const SensorSystemScript = preload("res://src/evolution/sensor_system.gd")
const NeuralControllerScript = preload("res://src/evolution/neural_controller.gd")
const DayCycleScript = preload("res://src/environment/day_cycle.gd")
const SaveManagerScript = preload("res://src/save/save_manager.gd")
const World3DScript = preload("res://src/3d/world_3d.gd")
const CameraRigScript = preload("res://src/3d/camera_rig.gd")
const WorldBoundariesScript = preload("res://src/core/world_boundaries.gd")
const SimulationMetricsScript = preload("res://src/metrics/simulation_metrics.gd")

var _failures: int = 0

func _initialize() -> void:
	_run()

func _run() -> void:
	print("EvoWorld test runner")
	_check(FileAccess.file_exists("res://project.godot"), "project.godot exists")
	_check(load("res://main.tscn") != null, "main scene loads")
	_test_world_grid()
	_test_fixed_step_clock()
	_test_creatures()
	_test_genome()
	_test_reproduction()
	_test_simulation_core()
	_test_neural_evolution()
	_test_environment()
	_test_physiology()
	_test_sexual_reproduction()
	_test_save_foundation()
	_test_3d_foundation()
	_test_metrics_retention()
	print("Tests: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)

func _check(condition: bool, name: String) -> void:
	if condition:
		print("PASS: " + name)
	else:
		push_error("FAIL: " + name)
		_failures += 1

func _test_world_grid() -> void:
	var world: WorldGridScript = WorldGridScript.new(16, 12, 123)
	_check(world.width == 16 and world.height == 12, "world grid dimensions")
	_check(world.in_bounds(15, 11), "world top-right is in bounds")
	_check(not world.in_bounds(16, 11), "world right edge is out of bounds")

	world.set_water_at(4, 4, 100.0)
	_check(world.is_water_at_position(Vector2(4.2, 4.2)), "water changes terrain")
	world.remove_water_at(4, 4)
	_check(not world.is_water_at_position(Vector2(4.2, 4.2)), "removing water restores grass")

	world.remove_water_at(5, 5)
	world.add_food_at(5, 5, 3.0)
	var consumed: float = world.consume_food_at_position(Vector2(5.2, 5.2), 1.0)
	_check(absf(consumed - 1.0) < 0.001, "food is consumed by amount")

func _test_fixed_step_clock() -> void:
	var clock: FixedStepClockScript = FixedStepClockScript.new()
	clock.set_time_scale(1.0)
	var steps: int = clock.advance(1.0)
	_check(steps == 10, "fixed clock produces 10 steps per second")

	clock.set_time_scale(4.0)
	steps = clock.advance(0.25)
	_check(steps == 10, "4x clock advances four times faster")

	clock.set_running(false)
	_check(clock.advance(1.0) == 0, "paused clock produces no steps")

func _test_creatures() -> void:
	var world: WorldGridScript = WorldGridScript.new(16, 12, 456)
	var creatures: CreatureSystemScript = CreatureSystemScript.new(456, 20, 25)
	creatures.spawn_initial_population(world, 20)
	_check(creatures.get_population() == 20, "initial population is created")

	for i in range(1):
		creatures.step(world, 0.1)
	_check(creatures.get_population() <= 25, "population stays below its cap")

	for creature in creatures.creatures:
		_check(world.in_bounds(floori(creature.position.x), floori(creature.position.y)), "creatures stay in map bounds")

	world.set_water_at(6, 6, 100.0)
	creatures.invalidate_navigation_index()
	var water_access: Vector2i = (
		creatures
		.get_navigation_fields()
		.get_navigation_grid()
		.find_water_access_cell(Vector2i(6, 6), 0.0)
	)
	_check(water_access != Vector2i(-1, -1), "hydration setup finds a walkable water access")
	var hydration_creature: CreatureStateScript = creatures.spawn_creature(
		Vector2(float(water_access.x) + 0.5, float(water_access.y) + 0.5),
		1,
		null
	)
	hydration_creature.thirst = 50.0
	creatures.step(world, 1.0)
	_check(hydration_creature.thirst < 50.0, "water reduces creature thirst")

	var low_energy: CreatureStateScript = creatures.spawn_creature(Vector2(8.0, 8.0), 1, null)
	low_energy.energy = 0.001
	world.food[world.index_at(8, 8)] = 0.0
	creatures.step(world, 0.1)
	_check(not low_energy.alive, "zero energy causes death")

	var edge_world: WorldGridScript = WorldGridScript.new(16, 12, 741)
	var edge_creatures: CreatureSystemScript = CreatureSystemScript.new(741, 1, 25)
	edge_creatures.spawn_initial_population(edge_world, 1)
	var edge_creature: CreatureStateScript = edge_creatures.creatures[0]
	var coast_x: int = _west_coast(edge_world, 6)
	_check(coast_x >= 1, "west coast has a beach adjacent to the ocean")
	edge_creature.position = Vector2(coast_x + 0.01, 6.5)
	edge_creature.last_movement = Vector2(-1.0, 0.0)
	edge_creatures.step(edge_world, 0.1)
	_check(edge_world.is_walkable_at_position(edge_creature.position)
		and not edge_world.is_ocean_at_position(edge_creature.position), "coastal creature stays on land")

func _west_coast(world: WorldGridScript, y: int) -> int:
	for x: int in range(1, world.width):
		if world.get_terrain_at(x, y) != WorldGridScript.TerrainType.OCEAN:
			return x if world.get_terrain_at(x, y) == WorldGridScript.TerrainType.BEACH else -1
	return -1

func _test_genome() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 789
	var genome: GenomeScript = GenomeScript.new(rng, true)
	var copy: GenomeScript = genome.clone()
	copy.speed = 1.2
	_check(copy.speed != genome.speed or genome.speed != 1.2, "genome clone is independent")

	var weight_count: int = genome.input_weights.size()
	genome.mutate(rng, 1.0, 0.5)
	_check(genome.input_weights.size() == weight_count, "mutation preserves genome shape")

func _test_reproduction() -> void:
	var world: WorldGridScript = WorldGridScript.new(16, 12, 987)
	world.remove_water_at(8, 8)
	var creatures: CreatureSystemScript = CreatureSystemScript.new(987, 1, 25)
	creatures.spawn_initial_population(world, 1)
	var parent: CreatureStateScript = creatures.creatures[0]
	parent.position = Vector2(8.0, 8.0)
	parent.age = 20.0
	parent.energy = 100.0
	parent.thirst = 10.0

	var child: CreatureStateScript = creatures.try_reproduce(parent, world, 1.0, true)
	_check(child != null, "eligible creature produces an offspring")
	if child != null:
		_check(child.generation == 1, "offspring advances generation")
		_check(child.energy == 48.0, "offspring starts with reproduction energy")
	_check(parent.energy < 100.0, "reproduction spends parent energy")
	_check(creatures.get_population() <= 25, "reproduction respects population cap")

func _test_simulation_core() -> void:
	var core: SimulationCoreScript = SimulationCoreScript.new(2026, 16, 12, 8, 25)
	var initial_population: int = core.creatures.get_population()
	core.advance(0.5)
	_check(initial_population == 8, "simulation core creates initial population")
	_check(core.step_count >= 5, "simulation core advances fixed steps")
	_check(core.world.in_bounds(15, 11), "simulation core exposes the world")

func _test_neural_evolution() -> void:
	var world: WorldGridScript = WorldGridScript.new(16, 12, 321)
	world.remove_water_at(8, 8)
	world.remove_water_at(5, 5)
	world.add_food_at(5, 5, 4.0)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 321
	var genome: GenomeScript = GenomeScript.new(rng, false)
	var creature: CreatureStateScript = CreatureStateScript.new(1, Vector2(8.0, 8.0), genome, 0)
	var sensors: SensorSystemScript = SensorSystemScript.new()
	var observations: PackedFloat32Array = sensors.build_observations(creature, world)

	_check(observations.size() == genome.INPUT_COUNT, "sensor vector matches neural input count")
	var observations_are_bounded: bool = true
	for value in observations:
		if value < -1.0 or value > 1.0:
			observations_are_bounded = false
	_check(observations_are_bounded, "sensor observations stay normalized")

	var controller: NeuralControllerScript = NeuralControllerScript.new()
	var output_one: Vector2 = controller.evaluate(genome, observations)
	var output_two: Vector2 = controller.evaluate(genome, observations)
	_check(output_one == output_two, "neural inference is deterministic")
	_check(output_one.length() <= 1.001, "neural output is bounded")

func _test_environment() -> void:
	var world_one: WorldGridScript = WorldGridScript.new(48, 48, 4242, "temperate")
	var world_two: WorldGridScript = WorldGridScript.new(48, 48, 4242, "temperate")

	_check(world_one.get_terrain_at(0, 0) == WorldGridScript.TerrainType.OCEAN, "map border starts as ocean")
	_check(world_one.is_ocean_at_position(Vector2(0.5, 24.0)), "left border is blocked by ocean")
	_check(_west_coast(world_one, 24) >= world_one.ocean_margin, "coast contains a beach")

	var same_seed: bool = true
	for i in range(world_one.terrain.size()):
		if world_one.terrain[i] != world_two.terrain[i]:
			same_seed = false
			break
	_check(same_seed, "same preset and seed generate the same terrain")

	var freshwater_found: bool = false
	for i in range(world_one.terrain.size()):
		if world_one.terrain[i] == WorldGridScript.TerrainType.FRESH_WATER:
			freshwater_found = true
			break
	_check(freshwater_found, "temperate preset creates freshwater regions")

	var cycle: DayCycleScript = DayCycleScript.new(4242, 180.0)
	cycle.elapsed_seconds = 179.9
	cycle.step(0.2)
	_check(cycle.phase >= 0.0 and cycle.phase < 1.0, "day cycle wraps within one phase")
	_check(cycle.get_daylight() >= 0.12, "daylight stays above the night minimum")

func _test_physiology() -> void:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 8181, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(8181, 2, 25)
	creatures.spawn_initial_population(world, 2)
	var creature: CreatureStateScript = creatures.creatures[0]

	creature.hunger = 10.0
	creature.thirst = 10.0
	creature.tiredness = 80.0
	creature.disease_remaining = 30.0
	creature.health = 1.0

	var forest_position: Vector2 = Vector2(-INF, -INF)
	for y in range(world.height):
		for x in range(world.width):
			if world.get_terrain_at(x, y) == WorldGridScript.TerrainType.FOREST:
				forest_position = Vector2(float(x) + 0.5, float(y) + 0.5)
				break
		if forest_position != Vector2(-INF, -INF):
			break

	if forest_position != Vector2(-INF, -INF):
		creature.position = forest_position
		creatures.step(world, 1.0)
		_check(creature.tiredness < 80.0, "rest in forest reduces tiredness")
	_check(creature.disease_remaining >= 0.0, "disease remaining stays bounded")

	creature.age = creature.genome.lifespan * 0.90
	_check(creatures.get_life_stage(creature) == "Old", "old age is classified by lifespan")

	var health_before: float = creature.health
	creature.disease_remaining = 30.0
	creatures.step(world, 1.0)
	_check(creature.health <= health_before, "disease can reduce health")
	_check(creature.mood >= 0.0 and creature.mood <= 1.0, "mood stays normalized")
	_check(creature.anxiety >= 0.0 and creature.anxiety <= 1.0, "anxiety stays normalized")

func _test_sexual_reproduction() -> void:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 9191, "temperate")
	world.remove_water_at(12, 12)
	var creatures: CreatureSystemScript = CreatureSystemScript.new(9191, 2, 25)
	creatures.spawn_initial_population(world, 2)
	var female: CreatureStateScript = creatures.creatures[0]
	var male: CreatureStateScript = creatures.creatures[1]

	female.genome.sex = 0.0
	male.genome.sex = 1.0
	female.position = Vector2(12.0, 12.0)
	male.position = Vector2(12.8, 12.0)
	female.age = 20.0
	male.age = 20.0
	female.energy = 100.0
	male.energy = 100.0
	female.thirst = 10.0
	male.thirst = 10.0
	female.hunger = 10.0
	male.hunger = 10.0
	female.tiredness = 10.0
	male.tiredness = 10.0

	var population_before: int = creatures.get_population()
	var child: CreatureStateScript = null
	for i in range(100):
		child = creatures.try_reproduce(female, world, 1.0, false)
		if child != null:
			break
	_check(child != null, "compatible opposite-sex creatures reproduce")
	if child != null:
		_check(child.generation == 1, "sexual descendant advances generation")
		_check(creatures.get_population() == population_before + 1, "sexual reproduction adds one child")

func _test_save_foundation() -> void:
	var manager: SaveManagerScript = SaveManagerScript.new("user://evoworld_save_foundation_test")
	var core: SimulationCoreScript = SimulationCoreScript.new(
		4242,
		24,
		24,
		8,
		25,
		"temperate",
		180.0
	)
	core.advance(0.5)

	var data: Dictionary = manager.capture_state(core)
	_check(not data.is_empty(), "save capture returns state")
	_check(data.has("format") and data.has("world") and data.has("creatures"), "save state has core sections")
	_check(manager.save_slot(core, 1) == OK, "save slot writes successfully")

	var loaded: Dictionary = manager.load_slot(1)
	_check(not loaded.is_empty(), "save slot loads successfully")
	_check(int(loaded.get("step_count", -1)) == core.step_count, "loaded save preserves step count")

	var restored: SimulationCoreScript = SimulationCoreScript.new(
		4242,
		24,
		24,
		8,
		25,
		"temperate",
		180.0
	)
	_check(manager.apply_state(restored, loaded), "save state restores a simulation core")
	_check(restored.world.width == core.world.width, "restored save preserves world width")
	_check(restored.world.height == core.world.height, "restored save preserves world height")
	_check(restored.creatures.get_population() == core.creatures.get_population(), "restored save preserves population")

	var absolute_slot: String = ProjectSettings.globalize_path(manager.slot_path(1))
	var absolute_backup: String = ProjectSettings.globalize_path(manager.slot_path(1) + ".bak")
	var absolute_temp: String = ProjectSettings.globalize_path(manager.slot_path(1) + ".tmp")
	if FileAccess.file_exists(manager.slot_path(1)):
		DirAccess.remove_absolute(absolute_slot)
	if FileAccess.file_exists(manager.slot_path(1) + ".bak"):
		DirAccess.remove_absolute(absolute_backup)
	if FileAccess.file_exists(manager.slot_path(1) + ".tmp"):
		DirAccess.remove_absolute(absolute_temp)

func _test_3d_foundation() -> void:
	var main_text: String = FileAccess.get_file_as_string("res://main.tscn")
	_check(main_text.contains('type="Node3D"'), "main scene root is 3D")
	_check(load("res://main.tscn") != null, "main 3D scene loads")

	var boundaries: WorldBoundariesScript = WorldBoundariesScript.new(96.0, 96.0)
	_check(boundaries.contains_3d(Vector3(48.0, 0.0, 48.0)), "3D world boundaries contain center")

	var rig: CameraRigScript = CameraRigScript.new()
	rig.configure(96.0, 96.0, 28.0, 120.0, 76.0)
	var state: Dictionary = rig.get_camera_state()
	_check(absf(float(state.get("zoom", 0.0)) - 76.0) < 0.001, "3D camera default zoom is valid")

	var world: WorldGridScript = WorldGridScript.new(24, 24, 4242, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(4242, 12, 25)
	creatures.spawn_initial_population(world, 12)
	var world_3d: World3DScript = World3DScript.new()
	world_3d.configure(world, creatures, 4242, 2.0)
	_check(
		world_3d.find_child("ContinuousEcologicalGrid", true, false) is MeshInstance3D,
		"3D world creates a terrain mesh"
	)
	_check(
		world_3d.find_child("CreatureInstances", true, false) is MultiMeshInstance3D,
		"3D world creates creature instances"
	)
	world_3d.dispose()
	world_3d.free()
	rig.free()

func _test_metrics_retention() -> void:
	var metrics: SimulationMetricsScript = SimulationMetricsScript.new()
	metrics.max_history_entries = 16
	for i in range(40):
		metrics.record(i, {"population": 1})
	_check(metrics.history.size() == 16, "metrics history is bounded")
	_check(int(metrics.history[0].get("step", -1)) == 24, "metrics history keeps newest entries")
