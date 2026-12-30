extends SceneTree

const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const BehaviorInputScript = preload("res://src/creatures/behavior/behavior_input.gd")
const GoalScoredScript = preload("res://src/creatures/behavior/goal_scored.gd")
const UtilityGoalSelectorScript = preload("res://src/creatures/behavior/utility_goal_selector.gd")
const ActionStateScript = preload("res://src/creatures/behavior/action_state.gd")
const ActionTransitionTableScript = preload("res://src/creatures/behavior/action_transition_table.gd")
const ActionStateMachineScript = preload("res://src/creatures/behavior/action_state_machine.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	var tests: Array[String] = [
		"_test_stable_ids_and_typed_entries",
		"_test_scores_are_normalized_and_reusable",
		"_test_deterministic_selection_and_ties",
		"_test_goal_availability_and_specificity",
		"_test_selector_hysteresis_and_commitment",
		"_test_action_transition_table",
		"_test_action_state_commit_and_hysteresis",
		"_test_thousand_creatures_are_reusable_and_deterministic",
	]
	for test_name: String in tests:
		var result: Variant = call(test_name)
		if result != true:
			_failures += 1
			push_error("FAIL: " + test_name + " did not complete")

	print("Behavior kernel: %d passed, %d failures" % [_passed, _failures])
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
		return
	_failures += 1
	push_error("FAIL: " + p_label)

func _test_stable_ids_and_typed_entries() -> bool:
	_check(
		BehaviorTypesScript.GoalId.NONE == 0
		and BehaviorTypesScript.GoalId.ESCAPE == 1
		and BehaviorTypesScript.GoalId.SEEK_WATER == 2
		and BehaviorTypesScript.GoalId.SEEK_FOOD == 3
		and BehaviorTypesScript.GoalId.PLAY == 10,
		"goal IDs are stable and explicit"
	)
	_check(
		BehaviorTypesScript.ActionId.IDLE == 0
		and BehaviorTypesScript.ActionId.SEEK == 1
		and BehaviorTypesScript.ActionId.DYING == 12,
		"action IDs are stable and explicit"
	)
	_check(
		BehaviorTypesScript.goal_name(BehaviorTypesScript.GoalId.SEEK_WATER) == &"seek_water"
		and BehaviorTypesScript.action_name(BehaviorTypesScript.ActionId.FLEE) == &"flee",
		"goal and action IDs have stable readable names"
	)

	var entry: GoalScoredScript = GoalScoredScript.new(
		BehaviorTypesScript.GoalId.SEEK_FOOD
	)
	entry.set_score(
		2.5,
		BehaviorTypesScript.ScoreReasonId.HUNGER,
		true
	)
	_check(
		entry.goal_id == BehaviorTypesScript.GoalId.SEEK_FOOD
		and entry.raw_score == 1.0
		and entry.score == 1.0
		and entry.reason_id == BehaviorTypesScript.ScoreReasonId.HUNGER
		and entry.is_emergency,
		"typed score entry retains typed reason and bounded score"
	)

	var creature: CreatureStateScript = CreatureStateScript.new(1, Vector2.ZERO, null)
	_check(
		creature.current_goal == BehaviorTypesScript.GoalId.NONE
		and creature.current_action == BehaviorTypesScript.ActionId.IDLE,
		"creature state has backward-compatible goal and action defaults"
	)
	return true

func _test_scores_are_normalized_and_reusable() -> bool:
	var selector: UtilityGoalSelectorScript = UtilityGoalSelectorScript.new()
	var input: BehaviorInputScript = BehaviorInputScript.new()
	input.threat = NAN
	input.health = -INF
	input.energy = INF
	input.hunger = INF
	input.thirst = -INF
	input.tiredness = 4.0
	input.temperature_stress = NAN
	input.curiosity = NAN
	input.hunger_weight = 8.0

	selector.select_goal(input)
	var bounded: bool = true
	for entry: GoalScoredScript in selector.get_score_entries():
		if (
			not is_finite(entry.raw_score)
			or not is_finite(entry.score)
			or entry.raw_score < 0.0
			or entry.raw_score > 1.0
			or entry.score < 0.0
			or entry.score > 1.0
		):
			bounded = false
			break
	_check(bounded, "all goal scores stay finite and normalized")

	var external_buffer: Array[GoalScoredScript] = UtilityGoalSelectorScript.create_score_buffer()
	var reused_entry: GoalScoredScript = external_buffer[
		BehaviorTypesScript.GoalId.SEEK_FOOD
	]
	selector.score_goals_into(input, external_buffer)
	_check(
		external_buffer.size() == BehaviorTypesScript.GOAL_COUNT
		and external_buffer[BehaviorTypesScript.GoalId.SEEK_FOOD] == reused_entry,
		"caller-owned score buffer is reused without replacement"
	)
	_check(
		external_buffer[BehaviorTypesScript.GoalId.SEEK_FOOD].raw_score == 1.0
		and external_buffer[BehaviorTypesScript.GoalId.SEEK_FOOD].reason_id == BehaviorTypesScript.ScoreReasonId.HUNGER,
		"caller-owned score buffer receives typed normalized scores"
	)

	input.food_target_available = false
	selector.score_goals_into(input, external_buffer)
	_check(
		external_buffer[BehaviorTypesScript.GoalId.SEEK_FOOD].raw_score == 0.0
		and external_buffer[BehaviorTypesScript.GoalId.SEEK_FOOD].reason_id == BehaviorTypesScript.ScoreReasonId.TARGET_UNAVAILABLE,
		"unavailable targets veto only the affected goal"
	)
	return true

func _test_deterministic_selection_and_ties() -> bool:
	var input: BehaviorInputScript = BehaviorInputScript.new()
	input.curiosity = 0.0
	input.playfulness = 0.0
	input.hunger = 0.80
	input.thirst = 0.80
	input.food_target_available = true
	input.water_target_available = true

	var selector_one: UtilityGoalSelectorScript = UtilityGoalSelectorScript.new()
	var selector_two: UtilityGoalSelectorScript = UtilityGoalSelectorScript.new()
	var selected_one: BehaviorTypesScript.GoalId = selector_one.select_goal(input)
	var selected_two: BehaviorTypesScript.GoalId = selector_two.select_goal(input)
	_check(selected_one == selected_two, "equal inputs produce the same selected goal")
	_check(
		selected_one == BehaviorTypesScript.GoalId.SEEK_WATER,
		"equal water and food scores use the lowest stable goal ID"
	)
	_check(
		selector_one.get_last_selection_reason_id()
		== BehaviorTypesScript.SelectionReasonId.DETERMINISTIC_TIE,
		"deterministic tie is exposed as a typed reason"
	)

	var first_snapshot: Array = _snapshot_scores(selector_one)
	selector_one.select_goal(input)
	_check(
		_arrays_equal(first_snapshot, _snapshot_scores(selector_one)),
		"score order and values are deterministic across repeated evaluations"
	)
	return true

func _test_goal_availability_and_specificity() -> bool:
	var selector: UtilityGoalSelectorScript = UtilityGoalSelectorScript.new()
	var input: BehaviorInputScript = BehaviorInputScript.new()
	input.curiosity = 0.0
	input.playfulness = 0.0
	input.shelter_target_available = false
	input.temperature_stress = 0.80

	_check(
		selector.select_goal(input)
		== BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE,
		"temperature regulation remains valid without a shelter target"
	)
	_check(
		selector.get_score_entry(
			BehaviorTypesScript.GoalId.SEEK_SHELTER
		).reason_id == BehaviorTypesScript.ScoreReasonId.TARGET_UNAVAILABLE,
		"shelter availability only vetoes the shelter goal"
	)

	input.temperature_stress = 0.0
	input.mate_available = true
	input.reproduction_ready = false
	input.sociality = 0.80
	input.energy = 1.0
	input.mood = 1.0
	_check(
		selector.select_goal(input)
		== BehaviorTypesScript.GoalId.SEEK_MATE,
		"social need selects seeking a partner before reproduction is ready"
	)

	input.reproduction_ready = true
	_check(
		selector.select_goal(input)
		== BehaviorTypesScript.GoalId.REPRODUCE
		and selector.get_last_selection_reason_id()
		== BehaviorTypesScript.SelectionReasonId.DETERMINISTIC_TIE,
		"ready reproduction wins an equal score tie with generic mate seeking"
	)
	return true

func _test_selector_hysteresis_and_commitment() -> bool:
	var selector: UtilityGoalSelectorScript = UtilityGoalSelectorScript.new()
	var input: BehaviorInputScript = BehaviorInputScript.new()
	input.curiosity = 0.0
	input.playfulness = 0.0
	input.hunger = 0.70
	input.thirst = 0.72

	var selected: BehaviorTypesScript.GoalId = selector.select_goal(
		input,
		BehaviorTypesScript.GoalId.SEEK_FOOD,
		0.0
	)
	_check(
		selected == BehaviorTypesScript.GoalId.SEEK_FOOD
		and selector.get_last_selection_reason_id()
		== BehaviorTypesScript.SelectionReasonId.HYSTERESIS,
		"hysteresis keeps a current goal across a small score margin"
	)

	input.hunger = 0.65
	input.thirst = 0.90
	selected = selector.select_goal(
		input,
		BehaviorTypesScript.GoalId.SEEK_FOOD,
		1.0
	)
	_check(
		selected == BehaviorTypesScript.GoalId.SEEK_FOOD
		and selector.get_last_selection_reason_id()
		== BehaviorTypesScript.SelectionReasonId.COMMITMENT,
		"minimum commitment blocks an ordinary goal flip"
	)

	input.thirst = 1.0
	selected = selector.select_goal(
		input,
		BehaviorTypesScript.GoalId.SEEK_FOOD,
		1.0
	)
	_check(
		selected == BehaviorTypesScript.GoalId.SEEK_WATER
		and selector.get_last_selection_reason_id()
		== BehaviorTypesScript.SelectionReasonId.EMERGENCY_INTERRUPT,
		"critical need can interrupt goal commitment immediately"
	)
	return true

func _test_action_transition_table() -> bool:
	_check(
		ActionTransitionTableScript.entry_action(BehaviorTypesScript.GoalId.ESCAPE)
		== BehaviorTypesScript.ActionId.FLEE,
		"escape goal enters flee action"
	)
	_check(
		ActionTransitionTableScript.entry_action(BehaviorTypesScript.GoalId.SEEK_FOOD)
		== BehaviorTypesScript.ActionId.SEEK,
		"resource goal enters seek action"
	)
	_check(
		ActionTransitionTableScript.transition_action(
			BehaviorTypesScript.ActionId.SEEK,
			BehaviorTypesScript.ActionEventId.TARGET_FOUND
		) == BehaviorTypesScript.ActionId.TRAVEL,
		"seek-to-travel transition is table driven"
	)
	_check(
		ActionTransitionTableScript.transition_action(
			BehaviorTypesScript.ActionId.TRAVEL,
			BehaviorTypesScript.ActionEventId.TARGET_REACHED
		) == ActionTransitionTableScript.GOAL_ARRIVAL_ACTION,
		"arrival transition is resolved from the active goal"
	)
	_check(
		ActionTransitionTableScript.arrival_action(BehaviorTypesScript.GoalId.SEEK_WATER)
		== BehaviorTypesScript.ActionId.CONSUME,
		"water arrival resolves to consume"
	)
	_check(
		ActionTransitionTableScript.transition_action(999, 999)
		== BehaviorTypesScript.ActionId.IDLE,
		"invalid transition IDs fail safely"
	)
	return true

func _test_action_state_commit_and_hysteresis() -> bool:
	var machine: ActionStateMachineScript = ActionStateMachineScript.new()
	var state: ActionStateScript = ActionStateScript.new()

	_check(
		machine.apply_goal(
			state,
			BehaviorTypesScript.GoalId.SEEK_FOOD,
			0.80
		)
		and state.action_id == BehaviorTypesScript.ActionId.SEEK,
		"first goal enters the configured action"
	)
	_check(
		absf(state.goal_commit_remaining - 1.5) < 0.0001,
		"new goals receive the configured minimum commitment"
	)
	_check(
		not machine.apply_goal(
			state,
			BehaviorTypesScript.GoalId.SEEK_WATER,
			0.95,
			0.10
		)
		and state.goal_id == BehaviorTypesScript.GoalId.SEEK_FOOD
		and state.last_transition_reason_id
		== BehaviorTypesScript.TransitionReasonId.GOAL_COMMIT_HOLD,
		"action state enforces goal commitment before score hysteresis"
	)

	_check(
		not machine.apply_goal(
			state,
			BehaviorTypesScript.GoalId.SEEK_WATER,
			0.83,
			1.41
		)
		and state.last_transition_reason_id
		== BehaviorTypesScript.TransitionReasonId.GOAL_HYSTERESIS_HOLD,
		"small score margins cannot flip a committed goal after expiry"
	)
	_check(
		machine.apply_goal(
			state,
			BehaviorTypesScript.GoalId.SEEK_WATER,
			0.86,
			0.0
		)
		and state.goal_id == BehaviorTypesScript.GoalId.SEEK_WATER,
		"larger score margin flips the goal after commitment"
	)

	_check(
		not machine.apply_event(
			state,
			BehaviorTypesScript.ActionEventId.TARGET_FOUND,
			0.05
		)
		and state.last_transition_reason_id
		== BehaviorTypesScript.TransitionReasonId.ACTION_COMMIT_HOLD,
		"short action commitment prevents seek/travel flicker"
	)
	_check(
		machine.apply_event(
			state,
			BehaviorTypesScript.ActionEventId.TARGET_FOUND,
			0.16
		)
		and state.action_id == BehaviorTypesScript.ActionId.TRAVEL,
		"stable target event advances seek to travel"
	)
	_check(
		machine.apply_event(
			state,
			BehaviorTypesScript.ActionEventId.TARGET_REACHED,
			0.0
		)
		and state.action_id == BehaviorTypesScript.ActionId.CONSUME,
		"arrival resolves to the active goal action immediately"
	)
	_check(
		machine.apply_event(
			state,
			BehaviorTypesScript.ActionEventId.ACTION_COMPLETED,
			0.0
		)
		and state.action_id == BehaviorTypesScript.ActionId.IDLE
		and state.goal_id == BehaviorTypesScript.GoalId.NONE,
		"completed action clears the goal and returns to idle"
	)

	var emergency_state: ActionStateScript = ActionStateScript.new()
	machine.apply_goal(emergency_state, BehaviorTypesScript.GoalId.REST, 0.80)
	_check(
		machine.apply_goal(
			emergency_state,
			BehaviorTypesScript.GoalId.ESCAPE,
			0.90,
			0.0,
			true
		)
		and emergency_state.action_id == BehaviorTypesScript.ActionId.FLEE,
		"emergency bypasses goal and action commitment"
	)
	_check(
		machine.apply_event(
			emergency_state,
			BehaviorTypesScript.ActionEventId.DEATH,
			0.0
		)
		and emergency_state.action_id == BehaviorTypesScript.ActionId.DYING,
		"death is a terminal deterministic action transition"
	)
	return true

func _test_thousand_creatures_are_reusable_and_deterministic() -> bool:
	var selector: UtilityGoalSelectorScript = UtilityGoalSelectorScript.new()
	var input: BehaviorInputScript = BehaviorInputScript.new()
	input.curiosity = 0.20
	input.playfulness = 0.05
	input.energy = 1.0
	var first_results: PackedInt32Array = PackedInt32Array()
	var second_results: PackedInt32Array = PackedInt32Array()
	first_results.resize(1000)
	second_results.resize(1000)
	var stable_entry_instance: int = selector.get_score_entry(
		BehaviorTypesScript.GoalId.SEEK_WATER
	).get_instance_id()
	var started_usec: int = Time.get_ticks_usec()

	for creature_index in range(1000):
		_set_periodic_input(input, creature_index)
		first_results[creature_index] = int(selector.select_goal(input))
	for creature_index in range(1000):
		_set_periodic_input(input, creature_index)
		second_results[creature_index] = int(selector.select_goal(input))

	var elapsed_usec: int = Time.get_ticks_usec() - started_usec
	_check(first_results == second_results, "1000 repeated decisions are deterministic")
	_check(
		selector.get_score_entry(
			BehaviorTypesScript.GoalId.SEEK_WATER
		).get_instance_id() == stable_entry_instance,
		"shared selector reuses score entries across 1000 decisions"
	)
	print("Behavior 1000-decision double pass: %.3f ms" % [float(elapsed_usec) / 1000.0])
	return true

func _set_periodic_input(p_input: BehaviorInputScript, p_index: int) -> void:
	p_input.hunger = float(p_index % 101) / 100.0
	p_input.thirst = float((p_index * 37) % 101) / 100.0
	p_input.tiredness = float((p_index * 19) % 101) / 100.0
	p_input.threat = float((p_index * 7) % 29) / 100.0
	p_input.temperature_stress = float((p_index * 11) % 67) / 100.0
	p_input.shelter = float((p_index * 13) % 101) / 100.0
	p_input.food_target_available = p_index % 7 != 0
	p_input.water_target_available = p_index % 11 != 0
	p_input.shelter_target_available = p_index % 5 != 0

func _snapshot_scores(p_selector: UtilityGoalSelectorScript) -> Array:
	var raw_scores: PackedFloat32Array = PackedFloat32Array()
	var effective_scores: PackedFloat32Array = PackedFloat32Array()
	var reasons: PackedInt32Array = PackedInt32Array()
	raw_scores.resize(BehaviorTypesScript.GOAL_COUNT)
	effective_scores.resize(BehaviorTypesScript.GOAL_COUNT)
	reasons.resize(BehaviorTypesScript.GOAL_COUNT)
	for goal_id in range(BehaviorTypesScript.GOAL_COUNT):
		var entry: GoalScoredScript = p_selector.get_score_entry(goal_id)
		raw_scores[goal_id] = entry.raw_score
		effective_scores[goal_id] = entry.score
		reasons[goal_id] = int(entry.reason_id)
	return [raw_scores, effective_scores, reasons]

func _arrays_equal(p_left: Array, p_right: Array) -> bool:
	if p_left.size() != p_right.size():
		return false
	for index in range(p_left.size()):
		if p_left[index] != p_right[index]:
			return false
	return true
