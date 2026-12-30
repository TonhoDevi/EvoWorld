class_name ActionStateMachine
extends RefCounted

const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const ActionStateScript = preload("res://src/creatures/behavior/action_state.gd")
const ActionTransitionTableScript = preload("res://src/creatures/behavior/action_transition_table.gd")

const DEFAULT_GOAL_COMMIT_SECONDS: float = 1.5
const DEFAULT_ACTION_COMMIT_SECONDS: float = 0.20
const DEFAULT_GOAL_HYSTERESIS: float = 0.05

var goal_commit_seconds: float = DEFAULT_GOAL_COMMIT_SECONDS
var action_commit_seconds: float = DEFAULT_ACTION_COMMIT_SECONDS
var goal_hysteresis: float = DEFAULT_GOAL_HYSTERESIS

func _init(
	p_goal_commit_seconds: float = DEFAULT_GOAL_COMMIT_SECONDS,
	p_action_commit_seconds: float = DEFAULT_ACTION_COMMIT_SECONDS,
	p_goal_hysteresis: float = DEFAULT_GOAL_HYSTERESIS
) -> void:
	goal_commit_seconds = maxf(p_goal_commit_seconds, 0.0)
	action_commit_seconds = maxf(p_action_commit_seconds, 0.0)
	goal_hysteresis = clampf(p_goal_hysteresis, 0.0, 1.0)

func update(
	p_state: ActionStateScript,
	p_desired_goal_id: BehaviorTypesScript.GoalId,
	p_desired_score: float,
	p_delta: float,
	p_event_id: BehaviorTypesScript.ActionEventId = BehaviorTypesScript.ActionEventId.NONE,
	p_emergency: bool = false
) -> bool:
	if p_state == null:
		return false
	p_state.advance(p_delta)
	var changed_goal: bool = _apply_goal(
		p_state,
		p_desired_goal_id,
		p_desired_score,
		p_emergency or p_event_id == BehaviorTypesScript.ActionEventId.EMERGENCY,
		p_event_id
	)
	var changed_action: bool = _apply_event(p_state, p_event_id, p_emergency)
	return changed_goal or changed_action

func apply_goal(
	p_state: ActionStateScript,
	p_desired_goal_id: BehaviorTypesScript.GoalId,
	p_desired_score: float,
	p_delta: float = 0.0,
	p_emergency: bool = false
) -> bool:
	if p_state == null:
		return false
	p_state.advance(p_delta)
	return _apply_goal(
		p_state,
		p_desired_goal_id,
		p_desired_score,
		p_emergency,
		BehaviorTypesScript.ActionEventId.NONE
	)

func apply_event(
	p_state: ActionStateScript,
	p_event_id: BehaviorTypesScript.ActionEventId,
	p_delta: float = 0.0,
	p_emergency: bool = false
) -> bool:
	if p_state == null:
		return false
	p_state.advance(p_delta)
	return _apply_event(p_state, p_event_id, p_emergency)

func _apply_goal(
	p_state: ActionStateScript,
	p_desired_goal_id: BehaviorTypesScript.GoalId,
	p_desired_score: float,
	p_emergency: bool,
	p_event_id: BehaviorTypesScript.ActionEventId
) -> bool:
	var desired_goal_id: int = (
		p_desired_goal_id
		if BehaviorTypesScript.is_goal_id(p_desired_goal_id)
		else BehaviorTypesScript.GoalId.NONE
	)
	var desired_score: float = _clamp01(p_desired_score)
	if desired_goal_id == p_state.goal_id:
		p_state.goal_score = desired_score
		return false

	var force_switch: bool = (
		p_emergency
		or p_event_id == BehaviorTypesScript.ActionEventId.DANGER_CLEARED
		or p_event_id == BehaviorTypesScript.ActionEventId.TARGET_LOST
		or desired_goal_id == BehaviorTypesScript.GoalId.NONE
		or p_state.goal_id == BehaviorTypesScript.GoalId.NONE
		or p_state.goal_score <= 0.0
	)
	if not force_switch and p_state.goal_commit_remaining > 0.0:
		p_state.last_transition_reason_id = BehaviorTypesScript.TransitionReasonId.GOAL_COMMIT_HOLD
		return false
	if (
		not force_switch
		and desired_score <= p_state.goal_score + goal_hysteresis
	):
		p_state.last_transition_reason_id = BehaviorTypesScript.TransitionReasonId.GOAL_HYSTERESIS_HOLD
		return false

	var next_action_id: BehaviorTypesScript.ActionId = ActionTransitionTableScript.entry_action(
		desired_goal_id
	)
	var reason_id: BehaviorTypesScript.TransitionReasonId = (
		BehaviorTypesScript.TransitionReasonId.TARGET_LOST
		if p_event_id == BehaviorTypesScript.ActionEventId.TARGET_LOST
		else BehaviorTypesScript.TransitionReasonId.EMERGENCY
		if p_emergency or desired_goal_id == BehaviorTypesScript.GoalId.ESCAPE
		else BehaviorTypesScript.TransitionReasonId.GOAL_SELECTED
	)
	p_state.start_goal(
		desired_goal_id,
		desired_score,
		next_action_id,
		goal_commit_seconds,
		action_commit_seconds,
		reason_id
	)
	return true

func _apply_event(
	p_state: ActionStateScript,
	p_event_id: BehaviorTypesScript.ActionEventId,
	p_emergency: bool
) -> bool:
	if not BehaviorTypesScript.is_action_event_id(p_event_id):
		p_state.last_transition_reason_id = BehaviorTypesScript.TransitionReasonId.NO_TRANSITION
		return false
	if p_event_id == BehaviorTypesScript.ActionEventId.NONE:
		return false
	p_state.last_event_id = p_event_id

	var next_action_id: int = ActionTransitionTableScript.transition_action(
		p_state.action_id,
		p_event_id
	)
	if next_action_id == ActionTransitionTableScript.GOAL_ARRIVAL_ACTION:
		next_action_id = ActionTransitionTableScript.arrival_action(p_state.goal_id)
	if next_action_id == p_state.action_id:
		p_state.last_transition_reason_id = BehaviorTypesScript.TransitionReasonId.NO_TRANSITION
		return false

	var commit_sensitive: bool = (
		p_event_id == BehaviorTypesScript.ActionEventId.TARGET_FOUND
	)
	if (
		commit_sensitive
		and p_state.action_commit_remaining > 0.0
		and not p_emergency
		and p_event_id != BehaviorTypesScript.ActionEventId.EMERGENCY
	):
		p_state.last_transition_reason_id = BehaviorTypesScript.TransitionReasonId.ACTION_COMMIT_HOLD
		return false

	p_state.transition_action(
		next_action_id,
		action_commit_seconds,
		_transition_reason(p_event_id)
	)
	if (
		p_event_id == BehaviorTypesScript.ActionEventId.ACTION_COMPLETED
		or (
			p_event_id == BehaviorTypesScript.ActionEventId.DANGER_CLEARED
			and p_state.goal_id == BehaviorTypesScript.GoalId.ESCAPE
		)
	):
		p_state.goal_id = BehaviorTypesScript.GoalId.NONE
		p_state.goal_score = 0.0
		p_state.goal_elapsed = 0.0
		p_state.goal_commit_remaining = 0.0
	return true

func _transition_reason(
	p_event_id: BehaviorTypesScript.ActionEventId
) -> BehaviorTypesScript.TransitionReasonId:
	match p_event_id:
		BehaviorTypesScript.ActionEventId.TARGET_FOUND:
			return BehaviorTypesScript.TransitionReasonId.TARGET_FOUND
		BehaviorTypesScript.ActionEventId.TARGET_REACHED:
			return BehaviorTypesScript.TransitionReasonId.TARGET_REACHED
		BehaviorTypesScript.ActionEventId.TARGET_LOST:
			return BehaviorTypesScript.TransitionReasonId.TARGET_LOST
		BehaviorTypesScript.ActionEventId.ACTION_COMPLETED:
			return BehaviorTypesScript.TransitionReasonId.ACTION_COMPLETED
		BehaviorTypesScript.ActionEventId.EMERGENCY:
			return BehaviorTypesScript.TransitionReasonId.EMERGENCY
		BehaviorTypesScript.ActionEventId.DANGER_CLEARED:
			return BehaviorTypesScript.TransitionReasonId.DANGER_CLEARED
		BehaviorTypesScript.ActionEventId.DEATH:
			return BehaviorTypesScript.TransitionReasonId.DEATH
		_:
			return BehaviorTypesScript.TransitionReasonId.NO_TRANSITION

func _clamp01(p_value: float) -> float:
	if is_nan(p_value):
		return 0.0
	if is_inf(p_value):
		return 1.0 if p_value > 0.0 else 0.0
	return clampf(p_value, 0.0, 1.0)
