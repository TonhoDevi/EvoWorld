class_name GoalScored
extends RefCounted

const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")

var goal_id: BehaviorTypesScript.GoalId = BehaviorTypesScript.GoalId.NONE
var raw_score: float = 0.0
var score: float = 0.0
var reason_id: BehaviorTypesScript.ScoreReasonId = BehaviorTypesScript.ScoreReasonId.NONE
var selection_reason_id: BehaviorTypesScript.SelectionReasonId = BehaviorTypesScript.SelectionReasonId.NONE
var is_emergency: bool = false
var is_selected: bool = false

func _init(
	p_goal_id: BehaviorTypesScript.GoalId = BehaviorTypesScript.GoalId.NONE
) -> void:
	goal_id = p_goal_id

func reset(p_goal_id: BehaviorTypesScript.GoalId = goal_id) -> void:
	goal_id = p_goal_id
	raw_score = 0.0
	score = 0.0
	reason_id = BehaviorTypesScript.ScoreReasonId.NONE
	selection_reason_id = BehaviorTypesScript.SelectionReasonId.NONE
	is_emergency = false
	is_selected = false

func set_score(
	p_score: float,
	p_reason_id: BehaviorTypesScript.ScoreReasonId,
	p_is_emergency: bool = false
) -> void:
	raw_score = _clamp01(p_score)
	score = raw_score
	reason_id = p_reason_id
	is_emergency = p_is_emergency

func set_effective_score(p_score: float) -> void:
	score = _clamp01(p_score)

func mark_selected(p_reason_id: BehaviorTypesScript.SelectionReasonId) -> void:
	is_selected = true
	selection_reason_id = p_reason_id

func _clamp01(p_value: float) -> float:
	if is_nan(p_value):
		return 0.0
	if is_inf(p_value):
		return 1.0 if p_value > 0.0 else 0.0
	return clampf(p_value, 0.0, 1.0)
