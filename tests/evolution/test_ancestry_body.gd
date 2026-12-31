extends SceneTree

const Grid = preload("res://src/world/world_grid.gd")
const System = preload("res://src/creatures/creature_system.gd")
const Creature = preload("res://src/creatures/creature_state.gd")
const GenomeData = preload("res://src/evolution/genome.gd")
const Traits = preload("res://src/evolution/phenotype/phenotype.gd")
const WorldView = preload("res://src/3d/world_3d.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	await process_frame
	var completed: bool = _test_pair() and _test_water_and_death() and _test_births() and _test_body()
	print("Ancestry and body: %d passed, %d failures" % [_passed, _failures])
	quit(0 if completed and _failures == 0 else 1)

func _check(ok: bool, label: String) -> void:
	if ok:
		_passed += 1
	else:
		_failures += 1
		push_error("FAIL: " + label)

func _flat_world() -> Grid:
	var world := Grid.new(24, 24, 4242)
	world.terrain.fill(Grid.TerrainType.GRASS)
	world.height_field.fill(0.0)
	world.water.fill(0.0)
	world.food.fill(0.0)
	world.base_capacity.fill(5.0)
	world.recompute_biome_fields()
	return world

func _test_pair() -> bool:
	for preset: String in ["temperate", "rainy", "desert"]:
		for world_seed: int in [1, 42, 4242]:
			var world := Grid.new(24, 24, world_seed, preset)
			var system := System.new(world_seed, 2, 8)
			system.spawn_initial_population(world, 2)
			var a: Creature = system.creatures[0]
			var b: Creature = system.creatures[1]
			var grid := system.get_navigation_fields().get_navigation_grid()
			var label: String = "%s, seed %d" % [preset, world_seed]
			_check(
				a.genome.sex != b.genome.sex and a.position.distance_to(b.position) <= 2.5
				and grid.is_step_traversable(Vector2i(a.position), Vector2i(b.position)),
				"founders share an accessible shore: " + label
			)
			for creature: Creature in system.creatures:
				var cell := Vector2i(creature.position)
				_check(
					world.is_walkable_at(cell.x, cell.y) and grid.is_drinkable_access(cell.x, cell.y)
					and world.get_food(world.index_at(cell.x, cell.y)) > 0.3,
					"dry land, food and drinking access: " + label
				)
	return true

func _test_water_and_death() -> bool:
	var world := _flat_world()
	var system := System.new(15, 0, 8)
	system.spawn_initial_population(world, 2)
	for creature: Creature in system.creatures:
		creature.thirst = 80.0
	system.step(world, 7.5)
	var total: float = 0.0
	for creature: Creature in system.creatures:
		_check(
			is_zero_approx(creature.thirst) and is_equal_approx(creature.water_obtained, 80.0 + 0.72 * 7.5)
			and is_zero_approx(creature.distance_travelled) and is_zero_approx(creature.movement_energy),
			"drinking records only actual hydration, without charging travel"
		)
		total += creature.water_obtained
		creature.thirst = 99.99
	_check(total > 0.0 and is_equal_approx(total, system.water_obtained_total), "hydration aggregate")
	for index in range(world.water.size()):
		if world.water[index] > 0.0:
			world.remove_water_at(index % world.width, index / world.width)
	system.invalidate_navigation_index()
	system.step(world, 0.1)
	system.lineages.advance(system.creatures, 1)
	_check(
		system.death_count == 2 and system.get_population() == 0 and system.water_obtained_total == total
		and system.lineages.journal.size() == 1 and system.lineages.journal[0].cause == "Sede",
		"removing the spring kills the founders normally and records one extinction"
	)
	system.spawn_initial_population(world, 2)
	_check(
		is_zero_approx(system.water_obtained_total) and system.lineages.journal.is_empty(),
		"new population clears water totals and extinct branches"
	)
	return true

func _observe_birth(system: System, trace: Array) -> void:
	var child: Creature = system.creatures.back()
	trace.append([
		child.id, child.parent_a_id, child.parent_b_id, child.birth_step, child.generation,
		child.founder_id, child.branch_id, child.lineage_id, child.position, child.ancestral_distance,
	])

func _test_births() -> bool:
	var previous: Array = []
	for run in range(2):
		var world := _flat_world()
		var system := System.new(2026, 0, 4)
		system.spawn_initial_population(world, 2)
		system.set_mutation_enabled(false)
		var a: Creature = system.creatures[0]
		var b: Creature = system.creatures[1]
		for parent: Creature in [a, b]:
			parent.energy = 90.0
			parent.age = 20.0
		var trace: Array = []
		var observer := _observe_birth.bind(system, trace)
		system.creature_born.connect(observer)
		var child: Creature = null
		for attempt in range(256):
			system.simulation_step = 200 + attempt
			child = system.try_reproduce(a, world, 1.0, false, b.id)
			if child != null:
				break
		if child == null:
			system.creature_born.disconnect(observer)
			_check(false, "seeded pair did not reproduce")
			return false
		_check(
			trace.size() == 1 and trace[0].slice(0, 6) == [child.id, a.id, b.id, system.simulation_step, 1, a.id]
			and a.offspring_count == 1 and b.offspring_count == 1,
			"crossover records both parents before the birth signal"
		)
		child.energy = 90.0
		child.age = 20.0
		system.simulation_step += 200
		var clone: Creature = system.try_reproduce(child, world, 1.0, true)
		system.creature_born.disconnect(observer)
		_check(
			clone != null and trace.size() == 2
			and trace[1].slice(0, 6) == [clone.id, child.id, -1, system.simulation_step, 2, a.id]
			and child.offspring_count == 1 and clone.offspring_count == 0,
			"uniparental birth has no fictitious second parent"
		)
		if run > 0:
			_check(trace == previous, "identical seed reproduces the same ancestry and timing")
		previous = trace
		a.energy = 90.0
		a.reproduction_cooldown = 0.0
		_check(
			system.try_reproduce(a, world, 1.0, true) == null and a.offspring_count == 1 and a.energy == 90.0,
			"population cap blocks extra offspring without charging the parent"
		)
		a.health = 0.0
		system.step(world, 0.1)
		_check(
			not a.alive and system.try_reproduce(a, world, 1.0, true) == null
			and child.parent_a_id == a.id and system.birth_count == 2,
			"death keeps ancestry but prevents further births"
		)
	return true

func _test_body() -> bool:
	var world := _flat_world()
	var system := System.new(33, 0, 2)
	var genome := GenomeData.new(null, false)
	genome.output_biases[0] = 1.0
	genome.phenotype.body_size = Traits.BODY_SIZE_MIN
	var small: Creature = system.spawn_creature(Vector2(10.5, 12.5), 0, genome)
	genome.phenotype.body_size = Traits.BODY_SIZE_MAX
	var large: Creature = system.spawn_creature(Vector2(14.5, 12.5), 0, genome)
	for creature: Creature in system.creatures:
		creature.energy = 90.0
		creature.hunger = 0.0
		creature.thirst = 0.0
		creature.tiredness = 0.0
	system.step(world, 0.1)
	_check(
		large.distance_travelled > 0.0 and small.distance_travelled > large.distance_travelled
		and is_equal_approx(small.distance_travelled, small.position.x - 10.5)
		and is_equal_approx(large.distance_travelled, large.position.x - 14.5),
		"same neural output on level land moves a smaller body farther"
	)
	_check(
		large.movement_energy > small.movement_energy and small.movement_energy > 0.0
		and large.energy + large.movement_energy < small.energy + small.movement_energy,
		"larger body pays higher movement and basal costs"
	)
	for creature: Creature in system.creatures:
		creature.hunger = 97.0
		world.add_food_at(floori(creature.position.x), floori(creature.position.y), 5.0)
	for tick in range(32):
		system.step(world, 0.1)
	for creature: Creature in system.creatures:
		print("size %.2f: distance %.5f, movement %.6f, food %.2f, energy %.2f" % [
			creature.genome.phenotype.body_size, creature.distance_travelled,
			creature.movement_energy, creature.food_obtained, creature.energy,
		])
	_check(
		small.food_obtained > 0.0 and is_equal_approx(small.food_obtained, large.food_obtained)
		and large.energy > small.energy and large.energy <= 100.0
		and is_equal_approx(small.energy, small.get_energy_capacity())
		and is_equal_approx(large.energy, large.get_energy_capacity()),
		"equal feeding saturates the larger reserve without exceeding the save limit"
	)
	var renderer := WorldView.new()
	root.add_child(renderer)
	renderer.configure(world, system)
	for creature: Creature in system.creatures:
		creature.position += Vector2(0.1, 0.0)
	renderer.update_creatures()
	renderer.advance_creature_visuals(1.0 / 60.0)
	var quick: Dictionary = renderer.get_creature_visual_state(small.id)
	var heavy: Dictionary = renderer.get_creature_visual_state(large.id)
	_check(
		quick.motion_phase > heavy.motion_phase and heavy.motion_phase > 0.0
		and quick.bob_offset > heavy.bob_offset,
		"equal visual displacement produces a slower, heavier gait for the larger body"
	)
	renderer.dispose()
	renderer.free()
	return true
