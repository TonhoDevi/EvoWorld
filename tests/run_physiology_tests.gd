extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

var _failures: int = 0

func _initialize() -> void:
	_run()

func _run() -> void:
	print("EvoWorld physiology test runner")
	_test_rest()
	_test_disease()
	_test_sexual_reproduction()
	print("Physiology tests: %d failures" % _failures)
	quit(1 if _failures > 0 else 0)

func _check(condition: bool, name: String) -> void:
	if condition:
		print("PASS: " + name)
	else:
		push_error("FAIL: " + name)
		_failures += 1

func _test_rest() -> void:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 8181, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(8181, 1, 25)
	creatures.spawn_initial_population(world, 1)
	var creature: CreatureStateScript = creatures.creatures[0]

	var forest_position: Vector2 = Vector2(-INF, -INF)
	for y in range(world.height):
		for x in range(world.width):
			if world.get_terrain_at(x, y) == WorldGrid.TerrainType.FOREST:
				forest_position = Vector2(float(x) + 0.5, float(y) + 0.5)
				break
		if forest_position != Vector2(-INF, -INF):
			break

	if forest_position != Vector2(-INF, -INF):
		creature.position = forest_position
		creature.tiredness = 80.0
		creatures.step(world, 1.0)
		_check(creature.resting, "creature enters rest in forest")
		_check(creature.tiredness < 80.0, "rest reduces tiredness")
	else:
		_check(false, "temperate world provides forest shelter")

func _test_disease() -> void:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 8182, "temperate")
	var creatures: CreatureSystemScript = CreatureSystemScript.new(8182, 1, 25)
	creatures.spawn_initial_population(world, 1)
	var creature: CreatureStateScript = creatures.creatures[0]
	creature.disease_remaining = 30.0
	creature.health = 1.0

	creatures.step(world, 1.0)
	_check(creature.disease_remaining < 30.0, "disease time progresses")
	_check(creature.health < 1.0, "disease reduces health")

func _test_sexual_reproduction() -> void:
	var world: WorldGridScript = WorldGridScript.new(24, 24, 9191, "temperate")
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
