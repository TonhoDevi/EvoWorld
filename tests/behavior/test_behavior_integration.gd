extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const BehaviorInputScript = preload("res://src/creatures/behavior/behavior_input.gd")
const UtilityGoalSelectorScript = preload("res://src/creatures/behavior/utility_goal_selector.gd")
const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	var tests: Array[String] = [
		"_test_thirst_selects_and_approaches_fresh_water",
		"_test_hunger_arrives_and_consumes_food",
		"_test_low_reserve_feeding",
		"_test_tired_creature_seeks_shelter_then_rests",
		"_test_ready_pair_enters_mating_and_reproduction_stays_eligible",
		"_test_mating_honors_selected_partner_and_cooldown",
		"_test_mutual_mating_resolves_both_actions",
		"_test_remembered_danger_drives_escape_away_from_source",
		"_test_commitment_prevents_goal_flicker",
		"_test_exploration_uses_neural_movement",
		"_test_direct_sensor_target_beats_memory",
		"_test_memory_supplies_water_and_food_targets",
		"_test_stale_memory_failure_clears_goal",
		"_test_successful_actions_update_memory",
		"_test_successful_habitat_builds_modest_familiarity_support",
		"_test_same_world_territory_reset_reowns_living_creatures",
		"_test_navigation_enforces_swimming_capacity",
		"_test_flow_field_routes_around_deep_water",
		"_test_thousand_creature_repeated_steps_reuse_behavior_runtime",
	]
	for test_name: String in tests:
		var result: Variant = call(test_name)
		if result != true:
			_failures += 1
			push_error("FAIL: " + test_name + " did not complete")

	print("Behavior integration: %d passed, %d failures" % [_passed, _failures])
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
		return
	_failures += 1
	push_error("FAIL: " + p_label)

func _test_thirst_selects_and_approaches_fresh_water() -> bool:
	var world: WorldGridScript = _plain_world(101)
	world.set_water_at(20, 16, 100.0)
	var system: CreatureSystemScript = CreatureSystemScript.new(101, 0, 20)
	var creature: CreatureStateScript = _spawn_creature(
		system,
		Vector2(12.5, 16.5),
		0.0
	)
	_set_needs(creature, 90.0, 0.0, 0.0)
	creature.thirst = 86.0
	var water_center: Vector2 = Vector2(20.5, 16.5)
	var distance_before: float = creature.position.distance_squared_to(
		water_center
	)

	system.step(world, 0.1)
	var target: Vector2 = creature.behavior_target_position

	_check(
		creature.current_goal == BehaviorTypesScript.GoalId.SEEK_WATER,
		"critical thirst selects seek-water goal"
	)
	_check(
		creature.behavior_target_available
		and target != water_center
		and target.distance_squared_to(water_center) <= 2.1,
		"sensor cache resolves fresh water to a drinkable shore"
	)
	_check(
		creature.position.distance_squared_to(water_center) < distance_before,
		"thirsty creature moves toward the resolved fresh-water access"
	)
	_check(creature.thirst >= 86.0, "travel toward water does not hydrate early")
	_check(
		world.in_bounds(floori(creature.position.x), floori(creature.position.y))
		and not world.is_ocean_at_position(creature.position),
		"seek movement stays away from ocean boundaries"
	)
	_check(
		creature.current_action == BehaviorTypesScript.ActionId.SEEK
		or creature.current_action == BehaviorTypesScript.ActionId.TRAVEL,
		"seek state machine drives the thirsty creature"
	)
	world.remove_water_at(20, 16)
	system.step(world, 0.1)
	_check(
		creature.behavior_state.last_event_id
		== BehaviorTypesScript.ActionEventId.TARGET_LOST
		and creature.current_goal != BehaviorTypesScript.GoalId.SEEK_WATER,
		"lost target immediately produces a state-machine re-evaluation"
	)
	var failed_direct: MemoryRecord = creature.memory.query_best(
		MemoryTypesScript.MemoryKind.WATER,
		target
	)
	_check(
		failed_direct != null and failed_direct.failures == 1,
		"direct sensor target failure records a failed water memory outcome"
	)
	return true

func _test_low_reserve_feeding() -> bool:
	var world := _plain_world(1031)
	var system := CreatureSystemScript.new(1031, 0, 20)
	var juvenile := _spawn_creature(system, Vector2(12.5, 16.5), 1.0)
	_set_needs(juvenile, 48.0, 20.0, 18.0)
	juvenile.age = 0.0
	juvenile.anxiety = 0.9
	world.add_food_at(13, 16, 5.0)
	var stock: float = world.get_food(world.index_at(13, 16))
	system.step(world, 0.1)
	_check(juvenile.current_goal == BehaviorTypesScript.GoalId.SEEK_FOOD
		and juvenile.energy < 48.0, "low reserve motivates food search without free energy")
	for i in range(30):
		system.step(world, 0.1)
	var taken: float = stock - world.get_food(world.index_at(13, 16))
	_check(juvenile.energy > 48.0 and juvenile.energy <= 48.0 + 8.0 * taken
		and is_equal_approx(taken, juvenile.food_obtained), "juvenile reserve recovers only from local food")
	_check(juvenile.anxiety < 0.9, "moderate needs allow distress to subside")
	return true

func _test_hunger_arrives_and_consumes_food() -> bool:
	var world: WorldGridScript = _plain_world(102)
	world.add_food_at(20, 16, 5.0)
	var system: CreatureSystemScript = CreatureSystemScript.new(102, 0, 20)
	var creature: CreatureStateScript = _spawn_creature(
		system,
		Vector2(12.5, 16.5),
		1.0
	)
	_set_needs(creature, 90.0, 0.0, 0.0)
	creature.hunger = 86.0
	var saw_consume: bool = false

	for step_index in range(100):
		system.step(world, 0.1)
		saw_consume = (
			saw_consume
			or creature.current_action == BehaviorTypesScript.ActionId.CONSUME
		)
		if creature.food_obtained > 0.0:
			break

	_check(
		creature.current_goal == BehaviorTypesScript.GoalId.SEEK_FOOD
		or creature.food_obtained > 0.0,
		"hunger selects seek-food behavior until arrival"
	)
	_check(saw_consume, "food arrival transitions into consume")
	_check(creature.food_obtained > 0.0, "existing food domain method consumes on arrival")
	_check(
		world.get_food(world.index_at(20, 16)) < 5.0,
		"world food stock decreases after consumption"
	)
	_check(
		creature.current_action == BehaviorTypesScript.ActionId.CONSUME
		or creature.food_obtained > 0.0,
		"food effects are tied to the consume action"
	)
	return true

func _test_tired_creature_seeks_shelter_then_rests() -> bool:
	var world: WorldGridScript = _plain_world(103)
	var forest_index: int = world.index_at(20, 16)
	world.terrain[forest_index] = WorldGridScript.TerrainType.FOREST
	world.resource_revision += 1
	var system: CreatureSystemScript = CreatureSystemScript.new(103, 0, 20)
	var creature: CreatureStateScript = _spawn_creature(
		system,
		Vector2(12.5, 16.5),
		0.0
	)
	_set_needs(creature, 90.0, 0.0, 80.0)
	var tiredness_on_grass: float = creature.tiredness

	system.step(world, 0.1)
	_check(
		creature.current_goal == BehaviorTypesScript.GoalId.SEEK_SHELTER,
		"tired creature on grass selects shelter rather than rest"
	)
	_check(
		not creature.resting and creature.tiredness > tiredness_on_grass,
		"rest has no meaningful effect on ordinary grass"
	)

	var reached_rest: bool = false
	var reduced_while_resting: bool = false
	for step_index in range(100):
		var tiredness_before: float = creature.tiredness
		system.step(world, 0.1)
		if creature.resting:
			reached_rest = true
			reduced_while_resting = (
				reduced_while_resting
				or creature.tiredness < tiredness_before
			)
		if reduced_while_resting:
			break

	_check(reached_rest, "shelter arrival transitions to rest")
	_check(reduced_while_resting, "rest reduces fatigue only in forest shelter")
	_check(
		_suitable_shelter(world, creature.position),
		"creature rests inside the selected forest cell"
	)
	return true

func _test_ready_pair_enters_mating_and_reproduction_stays_eligible() -> bool:
	var world: WorldGridScript = _plain_world(9191)
	var system: CreatureSystemScript = CreatureSystemScript.new(9191, 0, 20)
	var female: CreatureStateScript = _spawn_creature(
		system,
		Vector2(16.0, 16.0),
		0.0
	)
	var male: CreatureStateScript = _spawn_creature(
		system,
		Vector2(16.8, 16.0),
		1.0
	)
	for creature: CreatureStateScript in [female, male]:
		_set_needs(creature, 100.0, 10.0, 10.0)
		creature.thirst = 10.0
		creature.hunger = 10.0
		creature.age = 20.0
		creature.mood = 0.90

	# A zero-delta fixed step enters behavior without consuming the stochastic
	# reproduction chance, so this assertion proves intent rather than luck.
	system.step(world, 0.0)
	_check(
		female.current_goal == BehaviorTypesScript.GoalId.REPRODUCE
		and male.current_goal == BehaviorTypesScript.GoalId.REPRODUCE,
		"ready opposite-sex creatures select reproduction"
	)
	_check(
		female.current_action == BehaviorTypesScript.ActionId.MATE
		or male.current_action == BehaviorTypesScript.ActionId.MATE,
		"partner arrival enters mating action"
	)
	_check(
		system._behavior_controller.is_parent_reproduction_ready(female)
		and system._behavior_controller.is_partner_reproduction_eligible(male),
		"behavior uses the existing parent and partner reproduction gates"
	)

	var child: CreatureStateScript = null
	for attempt in range(500):
		child = system.try_reproduce(female, world, 1.0, false)
		if child != null:
			break
	_check(child != null, "eligible mating pair preserves deterministic seeded reproduction")
	if child != null:
		_check(child.generation == 1, "mating behavior retains sexual inheritance semantics")
		_check(
			female.memory.query_best(
				MemoryTypesScript.MemoryKind.MATE,
				female.position
			) != null
			and male.memory.query_best(
				MemoryTypesScript.MemoryKind.MATE,
				male.position
			) != null,
			"successful reproduction records productive mate memories for both parents"
		)
	return true

func _test_mating_honors_selected_partner_and_cooldown() -> bool:
	var world: WorldGridScript = _plain_world(9192)
	var system: CreatureSystemScript = CreatureSystemScript.new(9192, 0, 20)
	var female: CreatureStateScript = _spawn_creature(
		system,
		Vector2(16.0, 16.0),
		0.0
	)
	var selected_male: CreatureStateScript = _spawn_creature(
		system,
		Vector2(16.7, 16.0),
		1.0
	)
	var nearby_male: CreatureStateScript = _spawn_creature(
		system,
		Vector2(15.4, 16.0),
		1.0
	)
	for creature: CreatureStateScript in [female, selected_male, nearby_male]:
		_set_needs(creature, 100.0, 10.0, 10.0)
		creature.age = 20.0
		creature.thirst = 10.0
		creature.hunger = 10.0

	female.behavior_target_creature_id = selected_male.id
	selected_male.reproduction_cooldown = 6.0
	_check(
		system.try_reproduce(
			female,
			world,
			1.0,
			false,
			female.behavior_target_creature_id
		) == null,
		"persisted partner cooldown prevents mating"
	)
	_check(
		nearby_male.reproduction_cooldown == 0.0,
		"mating does not silently replace a cooling selected partner"
	)

	selected_male.reproduction_cooldown = 0.0
	var child: CreatureStateScript = null
	for attempt in range(500):
		child = system.try_reproduce(
			female,
			world,
			1.0,
			false,
			female.behavior_target_creature_id
		)
		if child != null:
			break
	_check(child != null, "eligible persisted partner can complete reproduction")
	_check(
		female.partner_id == selected_male.id
		and selected_male.partner_id == female.id
		and nearby_male.partner_id == -1,
		"reproduction applies to the selected partner only"
	)
	return true

func _test_mutual_mating_resolves_both_actions() -> bool:
	var world: WorldGridScript = _plain_world(9193)
	var system: CreatureSystemScript = CreatureSystemScript.new(9193, 0, 20)
	var female: CreatureStateScript = _spawn_creature(
		system,
		Vector2(16.0, 16.0),
		0.0
	)
	var male: CreatureStateScript = _spawn_creature(
		system,
		Vector2(16.8, 16.0),
		1.0
	)
	for creature: CreatureStateScript in [female, male]:
		_set_needs(creature, 100.0, 10.0, 10.0)
		creature.age = 20.0
		creature.thirst = 10.0
		creature.hunger = 10.0
		creature.mood = 0.90
		creature.immunity_remaining = 1000.0

	system.step(world, 0.0)
	_check(
		female.current_action == BehaviorTypesScript.ActionId.MATE
		and male.current_action == BehaviorTypesScript.ActionId.MATE
		and female.behavior_target_creature_id == male.id
		and male.behavior_target_creature_id == female.id,
		"mutual ready pair enters reciprocal mating on both participants"
	)
	var population_before: int = system.get_population()
	var reproduction_seed: int = _find_seed_below_chance(CreatureSystemScript.MATING_RATE_PER_SECOND)
	system._rng.seed = reproduction_seed
	system.step(world, 1.0)
	_check(
		system.get_population() > population_before,
		"mutual mating eventually creates one offspring"
	)
	_check(
		female.current_action != BehaviorTypesScript.ActionId.MATE
		and male.current_action != BehaviorTypesScript.ActionId.MATE,
		"successful reproduction completes both matching mating actions"
	)
	return true

func _find_seed_below_chance(p_chance: float) -> int:
	var probe: RandomNumberGenerator = RandomNumberGenerator.new()
	for seed in range(1, 10000):
		probe.seed = seed
		if probe.randf() < p_chance:
			return seed
	return 1

func _test_remembered_danger_drives_escape_away_from_source() -> bool:
	var world: WorldGridScript = _plain_world(9194)
	var system: CreatureSystemScript = CreatureSystemScript.new(9194, 0, 20)
	var creature: CreatureStateScript = _spawn_creature(
		system,
		Vector2(17.0, 16.0),
		0.0
	)
	_set_needs(creature, 90.0, 0.0, 0.0)
	var danger_position: Vector2 = Vector2(16.0, 16.0)
	creature.memory.remember_danger(danger_position, 77, 1.0, 1.0)
	var distance_before: float = creature.position.distance_to(danger_position)

	system.step(world, 0.1)
	_check(
		creature.current_goal == BehaviorTypesScript.GoalId.ESCAPE
		and creature.current_action == BehaviorTypesScript.ActionId.FLEE,
		"remembered local danger selects escape"
	)
	_check(
		creature.position.distance_to(danger_position) > distance_before,
		"escape movement travels away from remembered danger"
	)
	return true

func _test_commitment_prevents_goal_flicker() -> bool:
	var world: WorldGridScript = _plain_world(104)
	world.set_water_at(20, 16, 100.0)
	world.add_food_at(16, 8, 4.0)
	var system: CreatureSystemScript = CreatureSystemScript.new(104, 0, 20)
	var creature: CreatureStateScript = _spawn_creature(
		system,
		Vector2(12.5, 16.5),
		1.0
	)
	_set_needs(creature, 90.0, 70.0, 0.0)
	creature.thirst = 80.0

	system.step(world, 0.0)
	_check(
		creature.current_goal == BehaviorTypesScript.GoalId.SEEK_WATER,
		"initial higher utility selects water"
	)
	var transitions_before: int = creature.behavior_state.transition_count
	creature.hunger = 90.0
	creature.thirst = 60.0
	creature.behavior_reevaluation_remaining = 0.0
	system.step(world, 0.0)

	_check(
		creature.current_goal == BehaviorTypesScript.GoalId.SEEK_WATER,
		"minimum goal commitment prevents a rapid water-to-food flip"
	)
	_check(
		creature.behavior_state.last_selection_reason_id
		== BehaviorTypesScript.SelectionReasonId.COMMITMENT,
		"committed goal exposes an explainable selection reason"
	)
	_check(
		creature.behavior_state.transition_count == transitions_before,
		"commitment keeps the action state stable"
	)
	return true

func _test_exploration_uses_neural_movement() -> bool:
	var world: WorldGridScript = _plain_world(105)
	var system: CreatureSystemScript = CreatureSystemScript.new(105, 0, 20)
	var genome: GenomeScript = GenomeScript.new(null, false)
	genome.output_biases[0] = 0.80
	genome.output_biases[1] = -0.20
	genome.speed = 1.0
	var creature: CreatureStateScript = system.spawn_creature(
		Vector2(12.5, 12.5),
		0,
		genome
	)
	_set_needs(creature, 90.0, 0.0, 0.0)
	creature.thirst = 0.0
	var start: Vector2 = creature.position

	system.step(world, 0.1)

	var neural_direction: Vector2 = Vector2(
		creature.neural_decision.x,
		creature.neural_decision.y
	).normalized()
	_check(
		creature.current_goal == BehaviorTypesScript.GoalId.EXPLORE
		and creature.current_action == BehaviorTypesScript.ActionId.EXPLORE,
		"no physiological target leaves neural exploration active"
	)
	_check(
		creature.last_movement.normalized().dot(neural_direction) > 0.999,
		"exploration movement uses the neural direction without a scripted vector"
	)
	_check(
		creature.position != start and not creature.behavior_target_available,
		"neural exploration changes position without an active target"
	)
	return true

func _test_direct_sensor_target_beats_memory() -> bool:
	var world: WorldGridScript = _plain_world(1101)
	world.set_water_at(20, 16, 100.0)
	var system: CreatureSystemScript = CreatureSystemScript.new(1101, 0, 20)
	var creature: CreatureStateScript = _spawn_creature(
		system,
		Vector2(12.5, 16.5),
		1.0
	)
	creature.thirst = 90.0
	var remembered_id: int = creature.memory.remember(
		MemoryTypesScript.MemoryKind.WATER,
		Vector2(13.5, 16.5),
		null,
		0.95,
		0.90,
		0.95,
		1.0
	)

	system.step(world, 0.0)

	_check(
		creature.behavior_target_available
		and not creature.behavior_target_is_memory
		and creature.behavior_target_position.distance_squared_to(
			Vector2(20.5, 16.5)
		) <= 2.1,
		"direct sensor shore target is preferred over a nearer remembered target"
	)
	_check(
		not creature.behavior_target_is_memory
		and creature.behavior_target_source == &"direct",
		"direct target retains its source provenance"
	)
	_check(
		creature.behavior_target_memory_id != remembered_id,
		"remembered candidate is not mislabeled as the selected direct target"
	)
	return true

func _test_memory_supplies_water_and_food_targets() -> bool:
	var world: WorldGridScript = _plain_world(1102)

	var water_system: CreatureSystemScript = CreatureSystemScript.new(
		1102,
		0,
		20
	)
	var thirsty: CreatureStateScript = _spawn_creature(
		water_system,
		Vector2(12.5, 16.5),
		1.0
	)
	thirsty.thirst = 90.0
	var water_id: int = thirsty.memory.remember(
		MemoryTypesScript.MemoryKind.WATER,
		Vector2(15.5, 16.5)
	)
	water_system.step(world, 0.0)
	_check(
		thirsty.current_goal == BehaviorTypesScript.GoalId.SEEK_WATER
		and thirsty.behavior_target_available
		and thirsty.behavior_target_position == Vector2(15.5, 16.5),
		"remembered water becomes the fallback target without a direct sensor"
	)
	_check(
		thirsty.behavior_target_is_memory
		and thirsty.behavior_target_memory_id == water_id
		and thirsty.behavior_target_source == &"memory",
		"remembered water preserves its record and source provenance"
	)

	var food_system: CreatureSystemScript = CreatureSystemScript.new(
		1103,
		0,
		20
	)
	var hungry: CreatureStateScript = _spawn_creature(
		food_system,
		Vector2(12.5, 16.5),
		0.0
	)
	hungry.hunger = 90.0
	var food_id: int = hungry.memory.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(14.5, 17.5)
	)
	food_system.step(world, 0.0)
	_check(
		hungry.current_goal == BehaviorTypesScript.GoalId.SEEK_FOOD
		and hungry.behavior_target_is_memory
		and hungry.behavior_target_memory_id == food_id,
		"remembered food remains selectable by the same utility goal"
	)

	var shelter_system: CreatureSystemScript = CreatureSystemScript.new(
		1104,
		0,
		20
	)
	var tired: CreatureStateScript = _spawn_creature(
		shelter_system,
		Vector2(12.5, 16.5),
		0.0
	)
	tired.tiredness = 85.0
	var shelter_id: int = tired.memory.remember(
		MemoryTypesScript.MemoryKind.SHELTER,
		Vector2(14.5, 16.5)
	)
	shelter_system.step(world, 0.0)
	_check(
		tired.current_goal == BehaviorTypesScript.GoalId.SEEK_SHELTER
		and tired.behavior_target_is_memory
		and tired.behavior_target_memory_id == shelter_id,
		"remembered shelter becomes the bounded fallback for rest needs"
	)
	return true

func _test_stale_memory_failure_clears_goal() -> bool:
	var world: WorldGridScript = _plain_world(1104)
	var system: CreatureSystemScript = CreatureSystemScript.new(1104, 0, 20)
	var creature: CreatureStateScript = _spawn_creature(
		system,
		Vector2(12.5, 16.5),
		1.0
	)
	creature.thirst = 90.0
	var memory_id: int = creature.memory.remember(
		MemoryTypesScript.MemoryKind.WATER,
		creature.position
	)
	var record: MemoryRecord = creature.memory.get_record(memory_id)
	var usefulness_before: float = record.usefulness

	system.step(world, 0.0)

	_check(
		record.failures == 1
		and record.usefulness < usefulness_before,
		"reaching stale remembered water records one failed outcome"
	)
	_check(
		creature.thirst == 90.0
		and creature.food_obtained == 0.0,
		"stale remembered water does not hydrate or teleport success"
	)
	_check(
		creature.current_goal == BehaviorTypesScript.GoalId.NONE
		and not creature.behavior_target_available
		and creature.behavior_target_memory_id == 0
		and creature.behavior_target_source == &"none",
		"stale-memory failure completes and clears the active goal"
	)
	creature.thirst = 90.0
	creature.behavior_reevaluation_remaining = 0.0
	system.step(world, 0.0)
	_check(
		not creature.behavior_target_is_memory,
		"one failed stale visit is not immediately retried from memory"
	)
	return true

func _test_successful_actions_update_memory() -> bool:
	var water_world: WorldGridScript = _plain_world(1105)
	water_world.set_water_at(12, 16, 100.0)
	var water_system: CreatureSystemScript = CreatureSystemScript.new(
		1105,
		0,
		20
	)
	var drinker: CreatureStateScript = _spawn_creature(
		water_system,
		Vector2(11.5, 16.5),
		0.0
	)
	drinker.thirst = 80.0
	water_system.step(water_world, 0.1)
	var water_memory: MemoryRecord = drinker.memory.query_best(
		MemoryTypesScript.MemoryKind.WATER,
		drinker.position
	)
	_check(
		water_memory != null
		and water_memory.successes == 1
		and drinker.thirst < 80.0,
		"successful drinking creates productive water evidence from consumption"
	)

	var food_world: WorldGridScript = _plain_world(1106)
	food_world.add_food_at(12, 16, 5.0)
	var food_system: CreatureSystemScript = CreatureSystemScript.new(
		1106,
		0,
		20
	)
	var eater: CreatureStateScript = _spawn_creature(
		food_system,
		Vector2(12.5, 16.5),
		1.0
	)
	eater.hunger = 80.0
	food_system.step(food_world, 0.1)
	var food_memory: MemoryRecord = eater.memory.query_best(
		MemoryTypesScript.MemoryKind.FOOD,
		eater.position
	)
	_check(
		food_memory != null
		and food_memory.successes == 1
		and eater.food_obtained > 0.0,
		"successful food consumption creates productive food evidence"
	)

	var shelter_world: WorldGridScript = _plain_world(1107)
	var shelter_index: int = shelter_world.index_at(12, 16)
	shelter_world.terrain[shelter_index] = WorldGridScript.TerrainType.FOREST
	shelter_world.resource_revision += 1
	var rest_system: CreatureSystemScript = CreatureSystemScript.new(
		1107,
		0,
		20
	)
	var resting: CreatureStateScript = _spawn_creature(
		rest_system,
		Vector2(12.5, 16.5),
		0.0
	)
	resting.tiredness = 80.0
	rest_system.step(shelter_world, 0.1)
	var shelter_memory: MemoryRecord = resting.memory.query_best(
		MemoryTypesScript.MemoryKind.SHELTER,
		resting.position
	)
	_check(
		shelter_memory != null
		and shelter_memory.successes == 1
		and resting.resting
		and resting.tiredness < 80.0,
		"successful resting strengthens shelter memory"
	)
	return true

func _test_successful_habitat_builds_modest_familiarity_support() -> bool:
	var world: WorldGridScript = _plain_world(1108)
	world.terrain[world.index_at(12, 16)] = WorldGridScript.TerrainType.FOREST
	world.resource_revision += 1
	var system: CreatureSystemScript = CreatureSystemScript.new(1108, 0, 20)
	var creature: CreatureStateScript = _spawn_creature(
		system,
		Vector2(12.5, 16.5),
		0.0
	)
	creature.tiredness = 80.0

	system.step(world, 0.1)
	var first_familiarity: float = system.territory_system.get_familiarity_at(
		creature.id,
		creature.position
	)
	system.step(world, 0.1)
	var second_familiarity: float = system.territory_system.get_familiarity_at(
		creature.id,
		creature.position
	)
	_check(
		second_familiarity > first_familiarity
		and second_familiarity > 0.0,
		"repeated successful resting raises owner-specific familiarity"
	)

	creature.behavior_reevaluation_remaining = 0.0
	system.step(world, 0.1)
	_check(
		system._behavior_controller.get_behavior_input().shelter_target_familiarity
		> 0.0,
		"behavior input observes familiar shelter without a global query"
	)

	var selector: UtilityGoalSelectorScript = UtilityGoalSelectorScript.new()
	var input: BehaviorInputScript = BehaviorInputScript.new()
	input.curiosity = 0.40
	input.energy = 1.0
	input.tiredness = 0.80
	input.shelter = 0.0
	input.shelter_target_available = true
	input.shelter_target_quality = 1.0
	selector.select_goal(input)
	var shelter_without: float = selector.get_score_entry(
		BehaviorTypesScript.GoalId.SEEK_SHELTER
	).raw_score
	input.shelter_target_familiarity = second_familiarity
	selector.select_goal(input)
	var shelter_with: float = selector.get_score_entry(
		BehaviorTypesScript.GoalId.SEEK_SHELTER
	).raw_score
	_check(
		shelter_with > shelter_without
		and shelter_with - shelter_without <= 0.08,
		"familiar shelter receives only modest utility support"
	)

	input.reset()
	input.curiosity = 0.40
	input.energy = 1.0
	input.home_safety = second_familiarity
	selector.select_goal(input)
	var explore_without: float = selector.get_score_entry(
		BehaviorTypesScript.GoalId.EXPLORE
	).raw_score
	input.familiar_target_influence = second_familiarity
	selector.select_goal(input)
	var explore_with: float = selector.get_score_entry(
		BehaviorTypesScript.GoalId.EXPLORE
	).raw_score
	_check(
		explore_with > explore_without
		and explore_with - explore_without <= 0.03,
		"familiar habitat adds a small exploration score, not a fixed policy"
	)
	return true

func _test_thousand_creature_repeated_steps_reuse_behavior_runtime() -> bool:
	var world: WorldGridScript = _plain_world(106)
	var system: CreatureSystemScript = CreatureSystemScript.new(106, 0, 1000)
	system.spawn_initial_population(world, 1000)
	system.set_profiling_enabled(true)
	var shared_ids_before: Array[int] = system.get_behavior_shared_object_ids()
	var first_state_id: int = system.creatures[0].behavior_state.get_instance_id()
	var last_state_id: int = system.creatures[999].behavior_state.get_instance_id()
	var unique_states: Dictionary = {}
	for creature: CreatureStateScript in system.creatures:
		unique_states[creature.behavior_state.get_instance_id()] = true

	var evaluations: int = 0
	var partner_queries: int = 0
	var partner_visits: int = 0
	var reproduction_queries: int = 0
	var processed: int = 0
	var timer_values: Dictionary = {}
	for macro_index in range(3):
		for batch_index in range(6):
			system.step_batch(world, 0.1, batch_index, 6)
			var profile: Dictionary = system.last_step_profile
			evaluations += int(profile.get("behavior_evaluations", 0))
			partner_queries += int(profile.get("partner_queries", 0))
			partner_visits += int(profile.get("partner_candidate_visits", 0))
			reproduction_queries += int(profile.get("reproduction_queries", 0))
			processed += int(profile.get("processed_creatures", 0))
		if macro_index == 0:
			for creature: CreatureStateScript in system.creatures:
				var timer: float = creature.behavior_reevaluation_remaining
				timer_values[snappedf(timer, 0.1)] = true

	_check(processed == 3000, "1000-creature six-batch stepping remains complete")
	_check(
		evaluations >= 1000,
		"1000-creature smoke test evaluates every shared behavior input"
	)
	_check(
		partner_queries == 0
		and partner_visits == 0
		and reproduction_queries == 0,
		"population cap avoids new partner and all-pairs spatial scans"
	)
	_check(
		unique_states.size() == 1000
		and system.creatures[0].behavior_state.get_instance_id() == first_state_id
		and system.creatures[999].behavior_state.get_instance_id() == last_state_id,
		"per-creature action state persists without replacement"
	)
	_check(
		system.get_behavior_shared_object_ids() == shared_ids_before,
		"selector, state machine, input and score entries are reused"
	)
	_check(
		timer_values.size() >= 20
		and _timers_are_bounded(system.creatures),
		"deterministic reevaluation timers are staggered and bounded to 3-6 seconds"
	)
	_check(
		int(system.get_sensor_cache_profile().get("rebuild_count", 0)) == 1,
		"repeated steps reuse the existing resource sensor cache"
	)
	var all_domain_state_bounded: bool = true
	for creature: CreatureStateScript in system.creatures:
		if (
			creature.memory.get_capacity() > 16
			or creature.memory.active_record_count() > 16
			or not is_equal_approx(
				creature.memory.get_simulation_time(),
				0.3
			)
		):
			all_domain_state_bounded = false
			break
	_check(
		all_domain_state_bounded,
		"1000 creatures decay no more than bounded memory pools once per macro step"
	)
	_check(
		is_equal_approx(system.territory_system.simulation_time, 0.3)
		and system.territory_system.get_owner_count() == 1000,
		"territory advances once per macro step with one registered owner per creature"
	)

	var twin_world: WorldGridScript = _plain_world(106)
	var twin: CreatureSystemScript = CreatureSystemScript.new(106, 0, 1000)
	twin.spawn_initial_population(twin_world, 1000)
	for macro_index in range(3):
		for batch_index in range(6):
			twin.step_batch(twin_world, 0.1, batch_index, 6)
	var deterministic_memory: bool = system.creatures.size() == twin.creatures.size()
	if deterministic_memory:
		for creature_index in range(system.creatures.size()):
			if (
				system.creatures[creature_index].memory.to_dictionary()
				!= twin.creatures[creature_index].memory.to_dictionary()
			):
				deterministic_memory = false
				break
	_check(
		deterministic_memory
		and JSON.stringify(
			system.territory_system.capture_state(),
			"",
			false,
			true
		) == JSON.stringify(
			twin.territory_system.capture_state(),
			"",
			false,
			true
		),
		"1000-creature memory and territory stepping is deterministic"
	)
	return true

func _test_same_world_territory_reset_reowns_living_creatures() -> bool:
	var world: WorldGridScript = _plain_world(1108)
	var system: CreatureSystemScript = CreatureSystemScript.new(1108, 0, 20)
	system.spawn_initial_population(world, 12)
	_check(
		system.territory_system.get_owner_count() == 12,
		"territory starts with every living owner"
	)
	_check(
		system.configure_territory_for_world(world, true),
		"same-world territory reset is accepted"
	)
	_check(
		system.territory_system.get_owner_count() == 12,
		"same-world reset re-registers all living creatures"
	)
	return true

func _test_navigation_enforces_swimming_capacity() -> bool:
	var world: WorldGridScript = _plain_world(1111)
	world.set_water_at(12, 16, 100.0)

	var land_system: CreatureSystemScript = CreatureSystemScript.new(
		1111,
		0,
		20
	)
	var land_creature: CreatureStateScript = _spawn_creature(
		land_system,
		Vector2(11.9, 16.5),
		0.0
	)
	land_creature.genome.swimming_capacity = 0.0
	_set_needs(land_creature, 90.0, 0.0, 0.0)
	land_creature.neural_initialized = true
	land_creature.neural_update_counter = 1
	land_creature.neural_decision = Vector4(1.0, 0.0, 0.0, 0.0)
	var before_land: Vector2 = land_creature.position
	land_system.step(world, 0.1)
	_check(
		not world.is_fresh_water_at_position(land_creature.position),
		"non-swimmer cannot enter deep fresh water"
	)
	_check(
		land_creature.position.distance_to(before_land) <= 0.2,
		"blocked water movement has no teleport or oversized step"
	)
	var trapped_cell: Vector2i = Vector2i(
		floori(land_creature.position.x),
		floori(land_creature.position.y)
	)
	world.set_water_at(trapped_cell.x, trapped_cell.y, 100.0)
	var trapped_position: Vector2 = land_creature.position
	land_system.step(world, 0.1)
	_check(
		land_creature.position.distance_to(trapped_position) <= 0.2,
		"a newly flooded cell escapes only by a normal-sized validated step"
	)
	for step_index in range(20):
		land_system.step(world, 0.1)
	_check(
		not world.is_fresh_water_at_position(land_creature.position),
		"blocked-start recovery reaches a traversable neighbor without teleport"
	)
	world.remove_water_at(trapped_cell.x, trapped_cell.y)

	var swimmer_system: CreatureSystemScript = CreatureSystemScript.new(
		1112,
		0,
		20
	)
	var swimmer: CreatureStateScript = _spawn_creature(
		swimmer_system,
		Vector2(11.9, 16.5),
		0.0
	)
	swimmer.genome.swimming_capacity = 1.0
	_set_needs(swimmer, 90.0, 0.0, 0.0)
	swimmer.neural_initialized = true
	swimmer.neural_update_counter = 1
	swimmer.neural_decision = Vector4(1.0, 0.0, 0.0, 0.0)
	for step_index in range(3):
		swimmer_system.step(world, 0.1)
	_check(
		world.is_fresh_water_at_position(swimmer.position),
		"sufficient inherited swimming capacity permits deep-water movement"
	)
	_check(
		swimmer.last_movement.length_squared() > 0.0
			and swimmer.navigation_stuck_seconds == 0.0,
		"successful swimming is not recorded as a blocked or scripted exception"
	)
	return true

func _test_flow_field_routes_around_deep_water() -> bool:
	var world: WorldGridScript = _plain_world(1113)
	for y in range(10, 23):
		world.set_water_at(12, y, 100.0)
	world.add_food_at(16, 16, 4.0)

	var system: CreatureSystemScript = CreatureSystemScript.new(
		1113,
		0,
		20
	)
	var creature: CreatureStateScript = _spawn_creature(
		system,
		Vector2(8.5, 16.5),
		0.0
	)
	creature.genome.swimming_capacity = 0.0
	creature.hunger = 90.0
	creature.thirst = 0.0
	creature.tiredness = 0.0
	creature.energy = 100.0
	var entered_water: bool = false
	var made_progress: bool = false
	for step_index in range(180):
		var before_x: float = creature.position.x
		system.step(world, 0.1)
		entered_water = (
			entered_water
			or world.is_fresh_water_at_position(creature.position)
		)
		made_progress = made_progress or creature.position.x > before_x

	_check(not entered_water, "flow field never enters a deep-water barrier")
	_check(
		made_progress and creature.position.x > 12.0,
		"non-swimmer makes progress around the water barrier"
	)
	_check(
		creature.position.distance_to(Vector2(16.5, 16.5)) < 8.0,
		"resource route remains bounded toward the intended side of the map"
	)
	_check(
		creature.navigation_repath_count <= 10,
		"navigation stuck recovery remains bounded and does not teleport"
	)

	var swimmer_world: WorldGridScript = _plain_world(1114)
	for y in range(swimmer_world.ocean_margin, swimmer_world.height - swimmer_world.ocean_margin):
		swimmer_world.set_water_at(12, y, 100.0)
	swimmer_world.add_food_at(16, 16, 4.0)
	var swimmer_system: CreatureSystemScript = CreatureSystemScript.new(
		1114,
		0,
		20
	)
	var swimmer: CreatureStateScript = _spawn_creature(
		swimmer_system,
		Vector2(8.5, 16.5),
		0.0
	)
	swimmer.genome.swimming_capacity = 1.0
	swimmer.hunger = 90.0
	swimmer.thirst = 0.0
	swimmer.tiredness = 0.0
	swimmer.energy = 100.0
	var crossed_deep_water: bool = false
	for step_index in range(180):
		swimmer_system.step(swimmer_world, 0.1)
		crossed_deep_water = (
			crossed_deep_water
			or swimmer_world.is_fresh_water_at_position(swimmer.position)
		)
	_check(
		crossed_deep_water and swimmer.position.x > 12.0,
		"swimmer uses its cached capacity-specific flow field across a sealed lake"
	)
	return true

func _plain_world(p_seed: int) -> WorldGridScript:
	var world: WorldGridScript = WorldGridScript.new(32, 32, p_seed, "temperate")
	world.terrain.fill(WorldGridScript.TerrainType.GRASS)
	world.water.fill(0.0)
	world.food.fill(0.0)
	world.capacity.fill(10.0)
	for y in range(world.height):
		for x in range(world.width):
			if (
				x < world.ocean_margin
				or x >= world.width - world.ocean_margin
				or y < world.ocean_margin
				or y >= world.height - world.ocean_margin
			):
				world.terrain[world.index_at(x, y)] = (
					WorldGridScript.TerrainType.OCEAN
				)
	world.resource_revision += 1
	world.recompute_biome_fields()
	world.habitat_layout.clear_blocks()
	return world

func _spawn_creature(
	p_system: CreatureSystemScript,
	p_position: Vector2,
	p_sex: float
) -> CreatureStateScript:
	var genome: GenomeScript = GenomeScript.new(null, false)
	genome.sex = p_sex
	genome.speed = 1.0
	genome.metabolism = 1.0
	genome.perception = 1.0
	genome.lifespan = 90.0
	genome.rest_efficiency = 1.0
	genome.disease_resistance = 1.0
	var creature: CreatureStateScript = p_system.spawn_creature(
		p_position,
		0,
		genome
	)
	_set_needs(creature, 90.0, 0.0, 0.0)
	return creature

func _set_needs(
	p_creature: CreatureStateScript,
	p_energy: float,
	p_hunger: float,
	p_tiredness: float
) -> void:
	p_creature.energy = p_energy
	p_creature.thirst = 0.0
	p_creature.hunger = p_hunger
	p_creature.tiredness = p_tiredness
	p_creature.age = 5.0
	p_creature.mood = 0.90
	p_creature.anxiety = 0.05
	p_creature.body_temperature = 22.0
	p_creature.reproduction_cooldown = 0.0
	p_creature.disease_remaining = 0.0
	p_creature.immunity_remaining = 0.0
	p_creature.health = 1.0

func _suitable_shelter(
	p_world: WorldGridScript,
	p_position: Vector2
) -> bool:
	return (
		p_world.get_terrain(
			p_world.get_index_at_position(p_position)
		) == WorldGridScript.TerrainType.FOREST
	)

func _timers_are_bounded(
	p_creatures: Array[CreatureStateScript]
) -> bool:
	for creature: CreatureStateScript in p_creatures:
		if (
			creature.behavior_reevaluation_remaining < 0.0
			or creature.behavior_reevaluation_remaining > 6.0
		):
			return false
	return true
