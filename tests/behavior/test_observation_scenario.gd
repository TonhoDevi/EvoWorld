extends SceneTree

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const ObservationScenarioScript = preload("res://src/gameplay/observation_scenario.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	var core: SimulationCoreScript = SimulationCoreScript.new(
		4242,
		48,
		48,
		8,
		180,
		"temperate",
		180.0
	)
	var placement: Dictionary = ObservationScenarioScript.arrange_four_pairs(
		core.world,
		core.creatures
	)
	_check(bool(placement.ok), "scenario places four pairs")
	_check(placement.pairs.size() == 4, "scenario exposes four pair records")
	_check(
		float(placement.pair_distance) >= 0.9
		and float(placement.pair_distance) <= 1.1,
		"members begin at observable adjacent distance"
	)
	var pair_ids: Dictionary = {}
	for pair: Dictionary in placement.pairs:
		pair_ids[int(pair.a)] = int(pair.b)
		pair_ids[int(pair.b)] = int(pair.a)
	_check(pair_ids.size() == 8, "all eight members belong to a pair")
	for creature in core.creatures.creatures:
		var partner = pair_ids.get(creature.id, -1)
		_check(partner != -1, "every creature has a visible paired member")
		_check(
			creature.position.x > 0.0
			and creature.position.y > 0.0
			and core.world.is_walkable_at_position(creature.position),
			"paired spawn is valid land"
		)
		_check(
			creature.hunger < 25.0 and creature.thirst < 25.0 and creature.tiredness < 25.0,
			"pair begins without an urgent need"
		)

	var first := core.creatures.creatures[0]
	var second := core.creatures.creatures[1]
	_check(first.genome.sex != second.genome.sex, "pair members have opposite foundation sex")
	core.advance_microsteps(SimulationCoreScript.CREATURE_BATCH_COUNT)
	_check(
		first.attention_creature_id == second.id
		and second.attention_creature_id == first.id,
		"adjacent pair members notice and observe one another"
	)
	var attention_before: float = first.attention_remaining
	core.advance_microsteps(SimulationCoreScript.CREATURE_BATCH_COUNT)
	_check(
		attention_before > first.attention_remaining,
		"mutual attention has a bounded simulated duration"
	)
	print(
		"Observation scenario: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		return
	_failures += 1
	push_error("FAIL: " + p_label)

