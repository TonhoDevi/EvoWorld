extends SceneTree

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const CreaturePresentationScript = preload("res://src/creatures/presentation/creature_presentation.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	_test_observation_contract()
	_test_consumption_contract()
	_test_social_contract()
	_test_read_only()
	print(
		"Creature presentation: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		return
	_failures += 1
	push_error("FAIL: " + p_label)

func _creature() -> CreatureStateScript:
	return CreatureStateScript.new(7, Vector2(11.5, 9.5), null)

func _test_observation_contract() -> void:
	var creature: CreatureStateScript = _creature()
	creature.current_action = BehaviorTypesScript.ActionId.IDLE
	creature.anxiety = 0.2
	var state: Dictionary = CreaturePresentationScript.describe(creature)
	_check(state.intent == &"idle", "idle state has an explicit presentation intent")
	_check(state.moving == false and state.pace == 0.0, "idle never invents movement")
	_check(state.label == "Observando", "calm idle reads as observation")

	creature.current_action = BehaviorTypesScript.ActionId.EXPLORE
	creature.last_movement = Vector2.ZERO
	state = CreaturePresentationScript.describe(creature)
	_check(state.intent == &"observe", "stationary exploration reads as observation")

	creature.last_movement = Vector2.RIGHT
	state = CreaturePresentationScript.describe(creature)
	_check(state.intent == &"walk" and state.moving, "moving exploration reads as walking")

func _test_consumption_contract() -> void:
	var creature: CreatureStateScript = _creature()
	creature.current_action = BehaviorTypesScript.ActionId.CONSUME
	creature.current_goal = BehaviorTypesScript.GoalId.SEEK_WATER
	creature.last_movement = Vector2.ONE
	var state: Dictionary = CreaturePresentationScript.describe(creature)
	_check(state.intent == &"drink", "water consumption presents as drinking")
	_check(state.moving == false and state.head_pitch < -0.5, "drinking lowers the head")

	creature.current_goal = BehaviorTypesScript.GoalId.SEEK_FOOD
	state = CreaturePresentationScript.describe(creature)
	_check(state.intent == &"eat" and state.symbol == "food", "food consumption has its own pose and symbol")

	creature.current_action = BehaviorTypesScript.ActionId.REST
	state = CreaturePresentationScript.describe(creature)
	_check(state.intent == &"rest" and state.body_height < 0.7, "resting lowers the body")

func _test_social_contract() -> void:
	var creature: CreatureStateScript = _creature()
	creature.current_action = BehaviorTypesScript.ActionId.SOCIALIZE
	creature.behavior_target_creature_id = 14
	var state: Dictionary = CreaturePresentationScript.describe(creature)
	_check(state.intent == &"social", "social action has a visible intent")
	_check(state.attention_id == 14, "social pose retains the partner id")
	_check(state.head_turn > 0.9, "social pose turns the head toward the partner")
	creature.current_action = BehaviorTypesScript.ActionId.IDLE
	creature.attention_creature_id = 14
	creature.attention_remaining = 0.7
	state = CreaturePresentationScript.describe(creature)
	_check(
		state.intent == &"social" and state.moving == false,
		"transient mutual attention overrides the ordinary action for presentation"
	)

func _test_read_only() -> void:
	var creature: CreatureStateScript = _creature()
	creature.position = Vector2(12.0, 7.0)
	creature.energy = 71.0
	creature.current_action = BehaviorTypesScript.ActionId.TRAVEL
	creature.last_movement = Vector2(0.5, 0.0)
	var before: Vector4 = Vector4(
		creature.position.x,
		creature.position.y,
		creature.energy,
		creature.anxiety
	)
	var first: Dictionary = CreaturePresentationScript.describe(creature)
	var second: Dictionary = CreaturePresentationScript.describe(creature)
	var after: Vector4 = Vector4(
		creature.position.x,
		creature.position.y,
		creature.energy,
		creature.anxiety
	)
	_check(first.hash() == second.hash(), "presentation is deterministic for stable state")
	_check(before == after, "presentation does not mutate simulation state")

