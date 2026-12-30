class_name ActionState
extends RefCounted

const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")

var goal_id: BehaviorTypesScript.GoalId = BehaviorTypesScript.GoalId.NONE
var action_id: BehaviorTypesScript.ActionId = BehaviorTypesScript.ActionId.IDLE
var goal_score: float = 0.0
var goal_elapsed: float = 0.0
var action_elapsed: float = 0.0
var goal_commit_remaining: float = 0.0
var action_commit_remaining: float = 0.0
var transition_count: int = 0
var last_selection_reason_id: BehaviorTypesScript.SelectionReasonId = BehaviorTypesScript.SelectionReasonId.NONE
var last_transition_reason_id: BehaviorTypesScript.TransitionReasonId = BehaviorTypesScript.TransitionReasonId.NONE
var last_event_id: BehaviorTypesScript.ActionEventId = BehaviorTypesScript.ActionEventId.NONE

func reset() -> void:
	goal_id = BehaviorTypesScript.GoalId.NONE
	action_id = BehaviorTypesScript.ActionId.IDLE
	goal_score = 0.0
	goal_elapsed = 0.0
	action_elapsed = 0.0
	goal_commit_remaining = 0.0
	action_commit_remaining = 0.0
	transition_count = 0
	last_selection_reason_id = BehaviorTypesScript.SelectionReasonId.NONE
	last_transition_reason_id = BehaviorTypesScript.TransitionReasonId.NONE
	last_event_id = BehaviorTypesScript.ActionEventId.NONE

func advance(p_delta: float) -> void:
	var delta: float = p_delta
	if is_nan(delta) or is_inf(delta):
		delta = 0.0
	delta = maxf(delta, 0.0)
	goal_elapsed += delta
	action_elapsed += delta
	goal_commit_remaining = maxf(goal_commit_remaining - delta, 0.0)
	action_commit_remaining = maxf(action_commit_remaining - delta, 0.0)

func start_goal(
	p_goal_id: BehaviorTypesScript.GoalId,
	p_score: float,
	p_action_id: BehaviorTypesScript.ActionId,
	p_goal_commit_seconds: float,
	p_action_commit_seconds: float,
	p_reason_id: BehaviorTypesScript.TransitionReasonId
) -> void:
	goal_id = p_goal_id
	goal_score = _clamp01(p_score)
	goal_elapsed = 0.0
	action_id = p_action_id
	action_elapsed = 0.0
	goal_commit_remaining = maxf(p_goal_commit_seconds, 0.0)
	action_commit_remaining = maxf(p_action_commit_seconds, 0.0)
	transition_count += 1
	last_transition_reason_id = p_reason_id

func transition_action(
	p_action_id: BehaviorTypesScript.ActionId,
	p_action_commit_seconds: float,
	p_reason_id: BehaviorTypesScript.TransitionReasonId
) -> void:
	action_id = p_action_id
	action_elapsed = 0.0
	action_commit_remaining = maxf(p_action_commit_seconds, 0.0)
	transition_count += 1
	last_transition_reason_id = p_reason_id

func _clamp01(p_value: float) -> float:
	if is_nan(p_value):
		return 0.0
	if is_inf(p_value):
		return 1.0 if p_value > 0.0 else 0.0
	return clampf(p_value, 0.0, 1.0)
