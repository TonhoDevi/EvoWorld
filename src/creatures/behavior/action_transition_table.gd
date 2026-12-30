class_name ActionTransitionTable
extends RefCounted

const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const SAME_ACTION: int = -1
const GOAL_ARRIVAL_ACTION: int = -2

static var _transitions: Array[PackedInt32Array] = _build_transition_table()

static func transition_action(
	p_action_id: int,
	p_event_id: int
) -> int:
	if (
		not BehaviorTypesScript.is_action_id(p_action_id)
		or not BehaviorTypesScript.is_action_event_id(p_event_id)
	):
		return BehaviorTypesScript.ActionId.IDLE
	var row: PackedInt32Array = _transitions[p_action_id]
	var next_action_id: int = row[p_event_id]
	return p_action_id if next_action_id == SAME_ACTION else next_action_id

static func entry_action(p_goal_id: int) -> BehaviorTypesScript.ActionId:
	match p_goal_id:
		BehaviorTypesScript.GoalId.ESCAPE:
			return BehaviorTypesScript.ActionId.FLEE
		BehaviorTypesScript.GoalId.SEEK_WATER, BehaviorTypesScript.GoalId.SEEK_FOOD:
			return BehaviorTypesScript.ActionId.SEEK
		BehaviorTypesScript.GoalId.REST:
			return BehaviorTypesScript.ActionId.REST
		BehaviorTypesScript.GoalId.SEEK_SHELTER, BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE:
			return BehaviorTypesScript.ActionId.SEEK
		BehaviorTypesScript.GoalId.SEEK_MATE, BehaviorTypesScript.GoalId.REPRODUCE:
			return BehaviorTypesScript.ActionId.SOCIALIZE
		BehaviorTypesScript.GoalId.EXPLORE, BehaviorTypesScript.GoalId.PLAY:
			return BehaviorTypesScript.ActionId.EXPLORE
		_:
			return BehaviorTypesScript.ActionId.IDLE

static func arrival_action(p_goal_id: int) -> BehaviorTypesScript.ActionId:
	match p_goal_id:
		BehaviorTypesScript.GoalId.ESCAPE:
			return BehaviorTypesScript.ActionId.FLEE
		BehaviorTypesScript.GoalId.SEEK_WATER, BehaviorTypesScript.GoalId.SEEK_FOOD:
			return BehaviorTypesScript.ActionId.CONSUME
		BehaviorTypesScript.GoalId.REST, BehaviorTypesScript.GoalId.SEEK_SHELTER:
			return BehaviorTypesScript.ActionId.REST
		BehaviorTypesScript.GoalId.REGULATE_TEMPERATURE:
			return BehaviorTypesScript.ActionId.HIDE
		BehaviorTypesScript.GoalId.SEEK_MATE, BehaviorTypesScript.GoalId.REPRODUCE:
			return BehaviorTypesScript.ActionId.MATE
		BehaviorTypesScript.GoalId.EXPLORE, BehaviorTypesScript.GoalId.PLAY:
			return BehaviorTypesScript.ActionId.EXPLORE
		_:
			return BehaviorTypesScript.ActionId.IDLE

static func _build_transition_table() -> Array[PackedInt32Array]:
	var table: Array[PackedInt32Array] = []
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.FLEE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		BehaviorTypesScript.ActionId.TRAVEL,
		GOAL_ARRIVAL_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		GOAL_ARRIVAL_ACTION,
		BehaviorTypesScript.ActionId.SEEK,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		BehaviorTypesScript.ActionId.SEEK,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.SEEK,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.SEEK,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.IDLE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.SEEK,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		BehaviorTypesScript.ActionId.TRAVEL,
		GOAL_ARRIVAL_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		BehaviorTypesScript.ActionId.FOLLOW_PARTNER,
		GOAL_ARRIVAL_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		GOAL_ARRIVAL_ACTION,
		BehaviorTypesScript.ActionId.SOCIALIZE,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.SOCIALIZE,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.IDLE,
		BehaviorTypesScript.ActionId.FLEE,
		SAME_ACTION,
		BehaviorTypesScript.ActionId.DYING,
	]))
	table.append(PackedInt32Array([
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
		SAME_ACTION,
	]))
	return table
