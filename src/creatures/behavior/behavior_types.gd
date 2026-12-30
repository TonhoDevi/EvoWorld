class_name BehaviorTypes
extends RefCounted

enum GoalId {
	NONE = 0,
	ESCAPE = 1,
	SEEK_WATER = 2,
	SEEK_FOOD = 3,
	REST = 4,
	SEEK_SHELTER = 5,
	REGULATE_TEMPERATURE = 6,
	SEEK_MATE = 7,
	REPRODUCE = 8,
	EXPLORE = 9,
	PLAY = 10,
}

enum ActionId {
	IDLE = 0,
	SEEK = 1,
	TRAVEL = 2,
	CONSUME = 3,
	REST = 4,
	FLEE = 5,
	HIDE = 6,
	EXPLORE = 7,
	SOCIALIZE = 8,
	FOLLOW_PARTNER = 9,
	MATE = 10,
	CARE = 11,
	DYING = 12,
}

enum ScoreReasonId {
	NONE = 0,
	IMMEDIATE_DANGER = 1,
	THIRST = 2,
	HUNGER = 3,
	FATIGUE = 4,
	LOW_SHELTER = 5,
	THERMAL_STRESS = 6,
	SOCIAL_NEED = 7,
	REPRODUCTION_READY = 8,
	CURIOSITY = 9,
	PLAYFULNESS = 10,
	TARGET_UNAVAILABLE = 11,
}

enum SelectionReasonId {
	NONE = 0,
	HIGHEST_SCORE = 1,
	DETERMINISTIC_TIE = 2,
	HYSTERESIS = 3,
	COMMITMENT = 4,
	EMERGENCY_INTERRUPT = 5,
	NO_CANDIDATE = 6,
}

enum ActionEventId {
	NONE = 0,
	TARGET_FOUND = 1,
	TARGET_REACHED = 2,
	TARGET_LOST = 3,
	ACTION_COMPLETED = 4,
	EMERGENCY = 5,
	DANGER_CLEARED = 6,
	DEATH = 7,
}

enum TransitionReasonId {
	NONE = 0,
	GOAL_SELECTED = 1,
	GOAL_COMMIT_HOLD = 2,
	GOAL_HYSTERESIS_HOLD = 3,
	TARGET_FOUND = 4,
	TARGET_REACHED = 5,
	TARGET_LOST = 6,
	ACTION_COMPLETED = 7,
	EMERGENCY = 8,
	DANGER_CLEARED = 9,
	DEATH = 10,
	ACTION_COMMIT_HOLD = 11,
	NO_TRANSITION = 12,
}

const GOAL_COUNT: int = 11
const ACTION_COUNT: int = 13
const ACTION_EVENT_COUNT: int = 8
const SELECTION_REASON_COUNT: int = 7
const TRANSITION_REASON_COUNT: int = 13

static func is_goal_id(p_value: int) -> bool:
	return p_value >= GoalId.NONE and p_value < GOAL_COUNT

static func is_action_id(p_value: int) -> bool:
	return p_value >= ActionId.IDLE and p_value < ACTION_COUNT

static func is_action_event_id(p_value: int) -> bool:
	return p_value >= ActionEventId.NONE and p_value < ACTION_EVENT_COUNT

static func is_selection_reason_id(p_value: int) -> bool:
	return (
		p_value >= SelectionReasonId.NONE
		and p_value < SELECTION_REASON_COUNT
	)

static func is_transition_reason_id(p_value: int) -> bool:
	return (
		p_value >= TransitionReasonId.NONE
		and p_value < TRANSITION_REASON_COUNT
	)

static func goal_name(p_goal_id: int) -> StringName:
	match p_goal_id:
		GoalId.ESCAPE:
			return &"escape"
		GoalId.SEEK_WATER:
			return &"seek_water"
		GoalId.SEEK_FOOD:
			return &"seek_food"
		GoalId.REST:
			return &"rest"
		GoalId.SEEK_SHELTER:
			return &"seek_shelter"
		GoalId.REGULATE_TEMPERATURE:
			return &"regulate_temperature"
		GoalId.SEEK_MATE:
			return &"seek_mate"
		GoalId.REPRODUCE:
			return &"reproduce"
		GoalId.EXPLORE:
			return &"explore"
		GoalId.PLAY:
			return &"play"
		_:
			return &"none"

static func action_name(p_action_id: int) -> StringName:
	match p_action_id:
		ActionId.SEEK:
			return &"seek"
		ActionId.TRAVEL:
			return &"travel"
		ActionId.CONSUME:
			return &"consume"
		ActionId.REST:
			return &"rest"
		ActionId.FLEE:
			return &"flee"
		ActionId.HIDE:
			return &"hide"
		ActionId.EXPLORE:
			return &"explore"
		ActionId.SOCIALIZE:
			return &"socialize"
		ActionId.FOLLOW_PARTNER:
			return &"follow_partner"
		ActionId.MATE:
			return &"mate"
		ActionId.CARE:
			return &"care"
		ActionId.DYING:
			return &"dying"
		_:
			return &"idle"

static func score_reason_name(p_reason_id: int) -> StringName:
	match p_reason_id:
		ScoreReasonId.IMMEDIATE_DANGER:
			return &"immediate_danger"
		ScoreReasonId.THIRST:
			return &"thirst"
		ScoreReasonId.HUNGER:
			return &"hunger"
		ScoreReasonId.FATIGUE:
			return &"fatigue"
		ScoreReasonId.LOW_SHELTER:
			return &"low_shelter"
		ScoreReasonId.THERMAL_STRESS:
			return &"thermal_stress"
		ScoreReasonId.SOCIAL_NEED:
			return &"social_need"
		ScoreReasonId.REPRODUCTION_READY:
			return &"reproduction_ready"
		ScoreReasonId.CURIOSITY:
			return &"curiosity"
		ScoreReasonId.PLAYFULNESS:
			return &"playfulness"
		ScoreReasonId.TARGET_UNAVAILABLE:
			return &"target_unavailable"
		_:
			return &"none"

static func selection_reason_name(p_reason_id: int) -> StringName:
	match p_reason_id:
		SelectionReasonId.HIGHEST_SCORE:
			return &"highest_score"
		SelectionReasonId.DETERMINISTIC_TIE:
			return &"deterministic_tie"
		SelectionReasonId.HYSTERESIS:
			return &"hysteresis"
		SelectionReasonId.COMMITMENT:
			return &"commitment"
		SelectionReasonId.EMERGENCY_INTERRUPT:
			return &"emergency_interrupt"
		SelectionReasonId.NO_CANDIDATE:
			return &"no_candidate"
		_:
			return &"none"
