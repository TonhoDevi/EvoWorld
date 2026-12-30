extends SceneTree

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const SensorSystemScript = preload("res://src/evolution/sensor_system.gd")
const SaveStateScript = preload("res://src/save/save_state.gd")

var _passed: int = 0
var _failures: int = 0
var _state: SaveState = SaveStateScript.new()

func _initialize() -> void:
	_test_macro_equivalence()
	_test_mid_batch_save_restore()
	_test_sensor_cache_reuse()
	_test_brain_cadence_and_capacity_guard()
	print(
		"Microbatch determinism: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)

func _test_macro_equivalence() -> void:
	var macro_core: SimulationCoreScript = SimulationCoreScript.new(4242, 48, 48, 80, 100, "temperate", 180.0)
	var micro_core: SimulationCoreScript = SimulationCoreScript.new(4242, 48, 48, 80, 100, "temperate", 180.0)

	for macro_index in range(20):
		_check(
			macro_core.advance(SimulationCoreScript.MACRO_STEP_SIZE) == 1,
			"macro advance completes one simulation step"
		)
		for micro_index in range(SimulationCoreScript.CREATURE_BATCH_COUNT):
			micro_core.advance(micro_core.clock.step_size)

	_check(macro_core.step_count == micro_core.step_count, "macro and micro schedules keep step count")
	_check(macro_core.creature_batch_index == micro_core.creature_batch_index, "macro and micro schedules keep batch index")
	_check(_states_equal(macro_core, micro_core), "macro and micro schedules preserve complete state")

func _test_mid_batch_save_restore() -> void:
	var original: SimulationCoreScript = SimulationCoreScript.new(777, 48, 48, 60, 100, "temperate", 180.0)
	for i in range(3):
		original.advance(original.clock.step_size)
	_check(original.creature_batch_index == 3, "save starts midway through a creature batch")

	var saved: Dictionary = _state.capture(original)
	var restored: SimulationCoreScript = SimulationCoreScript.new(777, 48, 48, 0, 100, "temperate", 180.0)
	_check(_state.restore(restored, saved), "mid-batch save restores successfully")
	_check(restored.creature_batch_index == 3, "restored save keeps batch index")

	for i in range(3):
		original.advance(original.clock.step_size)
		restored.advance(restored.clock.step_size)
	_check(original.step_count == restored.step_count, "resumed cores complete the same macro step")
	_check(_states_equal(original, restored), "mid-batch resume preserves complete state")

func _states_equal(p_a: SimulationCoreScript, p_b: SimulationCoreScript) -> bool:
	var a: Dictionary = _state.capture(p_a)
	var b: Dictionary = _state.capture(p_b)
	var clock_a: Dictionary = a.get("clock", {})
	var clock_b: Dictionary = b.get("clock", {})
	clock_a["accumulator"] = snapped(float(clock_a.get("accumulator", 0.0)), 0.000000001)
	clock_b["accumulator"] = snapped(float(clock_b.get("accumulator", 0.0)), 0.000000001)
	a["clock"] = clock_a
	b["clock"] = clock_b
	var world_a: Dictionary = a.get("world", {})
	var world_b: Dictionary = b.get("world", {})
	world_a["resource_revision"] = 0
	world_b["resource_revision"] = 0
	a["world"] = world_a
	b["world"] = world_b
	return JSON.stringify(a, "", false, true) == JSON.stringify(b, "", false, true)

func _test_sensor_cache_reuse() -> void:
	var core: SimulationCoreScript = SimulationCoreScript.new(9182, 48, 48, 12, 12, "temperate", 180.0)
	var sensor: SensorSystemScript = SensorSystemScript.new()
	sensor.refresh(core.world)
	var initial: Dictionary = sensor.get_cache_profile()
	sensor.refresh(core.world)
	var reused: Dictionary = sensor.get_cache_profile()

	_check(
		int(reused.get("rebuild_count", 0)) == int(initial.get("rebuild_count", 0)),
		"unchanged resource revisions reuse the sensor cache"
	)
	_check(
		int(reused.get("unchanged_refreshes", 0))
		> int(initial.get("unchanged_refreshes", 0)),
		"sensor cache records an unchanged refresh"
	)
	_check(
		int(reused.get("food_targets", 0)) == 144
		and int(reused.get("water_targets", 0)) == 144
		and int(reused.get("shelter_targets", 0)) == 144,
		"sensor cache keeps one target per spatial bucket"
	)

	var cached_targets_are_valid: bool = true
	for x: int in [6, 18, 30, 42]:
		for y: int in [6, 18, 30, 42]:
			var position: Vector2 = Vector2(float(x) + 0.5, float(y) + 0.5)
			var food_target: Vector2 = sensor.find_nearest_food(position, 14.0)
			if food_target == Vector2(-INF, -INF):
				continue
			var food_index: int = core.world.get_index_at_position(food_target)
			if food_index < 0 or core.world.get_food(food_index) <= 0.3:
				cached_targets_are_valid = false
	_check(cached_targets_are_valid, "cached food targets still reference available cells")

	core.world.set_water_at(24, 24, 100.0)
	sensor.invalidate()
	sensor.refresh(core.world)
	_check(
		int(sensor.get_cache_profile().get("rebuild_count", 0))
		== int(reused.get("rebuild_count", 0)) + 1,
		"explicit sensor invalidation rebuilds changed resources"
	)

func _test_brain_cadence_and_capacity_guard() -> void:
	var core: SimulationCoreScript = SimulationCoreScript.new(9183, 48, 48, 120, 120, "temperate", 180.0)
	core.advance(SimulationCoreScript.MACRO_STEP_SIZE)
	core.creatures.set_profiling_enabled(true)

	var brain_updates: Array[int] = []
	for _batch_index in range(SimulationCoreScript.CREATURE_BATCH_COUNT):
		core.advance(core.clock.step_size)
		brain_updates.append(int(core.creatures.last_step_profile.get("brain_updates", 0)))

	var minimum_updates: int = 1000
	var maximum_updates: int = 0
	var total_updates: int = 0
	for updates: int in brain_updates:
		minimum_updates = mini(minimum_updates, updates)
		maximum_updates = maxi(maximum_updates, updates)
		total_updates += updates

	_check(
		minimum_updates > 0
		and maximum_updates - minimum_updates <= 1
		and total_updates >= 18
		and total_updates <= 24,
		"brain cadence is evenly distributed across six microbatches"
	)

	for creature: CreatureState in core.creatures.creatures:
		creature.age = 11.0
		creature.energy = 90.0
		creature.thirst = 0.0
		creature.hunger = 0.0
		creature.tiredness = 0.0
		creature.reproduction_cooldown = 0.0

	var partner_queries: int = 0
	var partner_candidate_visits: int = 0
	for _batch_index in range(SimulationCoreScript.CREATURE_BATCH_COUNT):
		core.advance(core.clock.step_size)
		partner_queries += int(core.creatures.last_step_profile.get("partner_queries", 0))
		partner_candidate_visits += int(
			core.creatures.last_step_profile.get("partner_candidate_visits", 0)
		)
	_check(
		partner_queries == 0 and partner_candidate_visits == 0,
		"population cap prevents redundant all-creature partner searches"
	)
