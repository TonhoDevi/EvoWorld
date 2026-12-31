extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const DefinitionsScript = preload(
	"res://src/ui/neural_lab/snapshot/snapshot_definitions.gd"
)
const ValuesScript = preload("res://src/ui/neural_lab/snapshot/snapshot_values.gd")

const NO_OBSERVATION: String = DefinitionsScript.NO_OBSERVATION

static func capture_decision(
	p_creature: CreatureStateScript,
	p_trace: Dictionary
) -> Dictionary:
	var nested: Dictionary = ValuesScript.dictionary_value(
		p_trace.get("decision", {})
	)
	var state = p_creature.behavior_state
	var goal_id: int = int(p_creature.current_goal)
	var action_id: int = int(p_creature.current_action)
	var score_available: bool = (
		state != null
		and goal_id != BehaviorTypesScript.GoalId.NONE
	)
	var selected_score: float = state.goal_score if state != null else 0.0
	var goal_name: String = String(
		BehaviorTypesScript.goal_name(goal_id)
	).to_upper()
	var action_name: String = String(
		BehaviorTypesScript.action_name(action_id)
	).to_upper()

	var raw_goal: Variant = ValuesScript.trace_value(p_trace, nested, "goal", null)
	if raw_goal is Dictionary:
		var goal_data: Dictionary = raw_goal as Dictionary
		goal_name = string_or_goal_name(
			goal_data.get("name", goal_data.get("id", goal_name)),
			goal_name
		)
		if goal_data.has("score"):
			score_available = ValuesScript.is_finite_number(goal_data["score"])
			selected_score = float(goal_data["score"]) if score_available else 0.0
	elif raw_goal != null:
		goal_name = string_or_goal_name(raw_goal, goal_name)

	var raw_action: Variant = ValuesScript.trace_value(
		p_trace,
		nested,
		"action",
		null
	)
	if raw_action is Dictionary:
		var action_data: Dictionary = raw_action as Dictionary
		action_name = string_or_action_name(
			action_data.get("name", action_data.get("id", action_name)),
			action_name
		)
	elif raw_action != null:
		action_name = string_or_action_name(raw_action, action_name)

	var raw_selected_score: Variant = ValuesScript.trace_value(
		p_trace,
		nested,
		"selected_score",
		null
	)
	if ValuesScript.is_finite_number(raw_selected_score):
		selected_score = float(raw_selected_score)
		score_available = true

	var selection_reason: String = ""
	if state != null:
		selection_reason = selection_reason_name(
			int(state.last_selection_reason_id)
		)
	var reason_raw: Variant = ValuesScript.trace_value(
		p_trace,
		nested,
		"selection_reason",
		null
	)
	if reason_raw != null:
		selection_reason = str(reason_raw).strip_edges()

	var decision_reason: String = ""
	var reason_value: Variant = ValuesScript.trace_value(
		p_trace,
		nested,
		"reason",
		null
	)
	if reason_value != null:
		decision_reason = str(reason_value).strip_edges()

	var raw_scores: Variant = ValuesScript.trace_value(
		p_trace,
		nested,
		"top_scores",
		ValuesScript.trace_value(p_trace, nested, "goal_scores", [])
	)
	var top_scores: Array = normalize_top_scores(raw_scores, goal_name)
	if decision_reason.is_empty() and not top_scores.is_empty():
		decision_reason = str(
			(top_scores[0] as Dictionary).get("reason", "")
		)

	var hysteresis_raw: Variant = ValuesScript.trace_value(
		p_trace,
		nested,
		"hysteresis",
		{}
	)
	var hysteresis_data: Dictionary = ValuesScript.dictionary_value(hysteresis_raw)
	var hysteresis_available: bool = (
		not hysteresis_data.is_empty()
		or not selection_reason.is_empty()
	)
	var hysteresis_active: Variant = hysteresis_data.get(
		"active",
		selection_reason.to_lower() == "hysteresis"
	)
	var hysteresis_bonus: Variant = ValuesScript.finite_or_null(
		hysteresis_data.get("bonus", null)
	)

	var goal_commit_remaining: float = (
		state.goal_commit_remaining
		if state != null
		else 0.0
	)
	var action_commit_remaining: float = (
		state.action_commit_remaining
		if state != null
		else 0.0
	)
	var commitment_data: Dictionary = ValuesScript.dictionary_value(
		ValuesScript.trace_value(p_trace, nested, "commitment", {})
	)
	if commitment_data.has("goal_remaining"):
		goal_commit_remaining = float(
			ValuesScript.finite_or_null(commitment_data.get("goal_remaining", null))
		) if ValuesScript.is_finite_number(commitment_data.get("goal_remaining", null)) \
			else goal_commit_remaining
	if commitment_data.has("action_remaining"):
		action_commit_remaining = float(
			ValuesScript.finite_or_null(commitment_data.get("action_remaining", null))
		) if ValuesScript.is_finite_number(commitment_data.get("action_remaining", null)) \
			else action_commit_remaining

	var target_data: Dictionary = capture_target(p_creature, p_trace, nested)
	var path_data: Dictionary = capture_path(p_trace, nested)

	return {
		"chooser": "Utility AI",
		"network_role": "Movement modulation; the neural network is not the top-level chooser.",
		"goal": {
			"available": true,
			"name": goal_name,
		},
		"action": {
			"available": true,
			"name": action_name,
		},
		"selected_score": {
			"available": score_available,
			"value": selected_score if score_available else null,
		},
		"selection_reason": {
			"available": not selection_reason.is_empty(),
			"name": selection_reason if not selection_reason.is_empty() else NO_OBSERVATION,
		},
		"decision_reason": {
			"available": not decision_reason.is_empty(),
			"name": decision_reason if not decision_reason.is_empty() else NO_OBSERVATION,
		},
		"top_scores_available": not top_scores.is_empty(),
		"top_scores": top_scores,
		"hysteresis": {
			"observation_available": hysteresis_available,
			"active": bool(hysteresis_active),
			"bonus": hysteresis_bonus,
		},
		"commitment": {
			"observation_available": state != null,
			"goal_remaining": maxf(goal_commit_remaining, 0.0),
			"action_remaining": maxf(action_commit_remaining, 0.0),
			"active": (
				state != null
				and (
					goal_commit_remaining > 0.0
					or action_commit_remaining > 0.0
				)
			),
		},
		"target": target_data,
		"path": path_data,
	}

static func capture_target(
	p_creature: CreatureStateScript,
	p_trace: Dictionary,
	p_nested_decision: Dictionary
) -> Dictionary:
	var result: Dictionary = {
		"observation_available": true,
		"active": p_creature.behavior_target_available,
		"label": "none (no active target)",
		"position": null,
		"source": "none" if not p_creature.behavior_target_available else str(
			p_creature.behavior_target_source
		),
		"reason": NO_OBSERVATION,
		"creature_id": (
			p_creature.behavior_target_creature_id
			if p_creature.behavior_target_available
			and p_creature.behavior_target_creature_id >= 0
			else null
		),
		"memory_id": (
			p_creature.behavior_target_memory_id
			if p_creature.behavior_target_available
			and p_creature.behavior_target_memory_id > 0
			else null
		),
		"is_memory": p_creature.behavior_target_is_memory,
	}
	if p_creature.behavior_target_available:
		result["position"] = [
			p_creature.behavior_target_position.x,
			p_creature.behavior_target_position.y,
		]
		result["label"] = str(
			BehaviorTypesScript.goal_name(
				int(p_creature.behavior_target_goal)
			)
		).replace("_", " ")

	var raw_target: Variant = ValuesScript.trace_value(
		p_trace,
		p_nested_decision,
		"target",
		null
	)
	if raw_target is Dictionary:
		var target: Dictionary = raw_target as Dictionary
		if target.has("active"):
			result["active"] = bool(target["active"])
		if target.has("label") or target.has("name"):
			result["label"] = str(
				target.get("label", target.get("name", result["label"]))
			)
		if target.has("position"):
			result["position"] = ValuesScript.position_to_array(target["position"])
		if target.has("source"):
			result["source"] = str(target["source"])
		if target.has("reason"):
			result["reason"] = str(target["reason"])
		if target.has("creature_id"):
			result["creature_id"] = ValuesScript.finite_or_null(target["creature_id"])
		if target.has("memory_id"):
			result["memory_id"] = ValuesScript.finite_or_null(target["memory_id"])
		if target.has("is_memory"):
			result["is_memory"] = bool(target["is_memory"])
		result["observation_available"] = true
	return result

static func capture_path(
	p_trace: Dictionary,
	p_nested_decision: Dictionary
) -> Dictionary:
	var raw_path: Variant = ValuesScript.trace_value(
		p_trace,
		p_nested_decision,
		"path",
		{}
	)
	var path: Dictionary = ValuesScript.dictionary_value(raw_path)
	return {
		"observation_available": not path.is_empty(),
		"status": str(
			path.get("status", NO_OBSERVATION)
		),
		"reason": str(
			path.get("reason", NO_OBSERVATION)
		),
		"obstacle_source": str(
			path.get(
				"obstacle_source",
				path.get("obstacle", NO_OBSERVATION)
			)
		),
	}

static func normalize_top_scores(
	p_raw: Variant,
	p_selected_goal: String
) -> Array:
	if not p_raw is Array:
		return []
	var normalized: Array = []
	for raw_item: Variant in p_raw as Array:
		if not raw_item is Dictionary:
			continue
		var item: Dictionary = raw_item as Dictionary
		var score_raw: Variant = item.get(
			"score",
			item.get("effective_score", item.get("raw_score", null))
		)
		if not ValuesScript.is_finite_number(score_raw):
			continue
		var name: String = string_or_goal_name(
			item.get("goal", item.get("name", item.get("id", ""))),
			""
		)
		if name.is_empty():
			continue
		normalized.append({
			"name": name,
			"score": float(score_raw),
			"raw_score": ValuesScript.finite_or_null(
				item.get("raw_score", score_raw)
			),
			"effective_score": ValuesScript.finite_or_null(
				item.get("effective_score", score_raw)
			),
			"reason": str(item.get("reason", NO_OBSERVATION)),
			"selected": bool(
				item.get("selected", name == p_selected_goal)
			),
		})
	normalized.sort_custom(score_entry_before)
	normalized.resize(mini(normalized.size(), 3))
	return normalized

static func string_or_goal_name(p_value: Variant, p_fallback: String) -> String:
	if p_value is int:
		var goal_id: int = int(p_value)
		if BehaviorTypesScript.is_goal_id(goal_id):
			return String(BehaviorTypesScript.goal_name(goal_id)).to_upper()
	var text: String = str(p_value).strip_edges()
	return (
		text.to_upper()
		if not text.is_empty()
		else p_fallback
	)

static func string_or_action_name(p_value: Variant, p_fallback: String) -> String:
	if p_value is int:
		var action_id: int = int(p_value)
		if BehaviorTypesScript.is_action_id(action_id):
			return String(
				BehaviorTypesScript.action_name(action_id)
			).to_upper()
	var text: String = str(p_value).strip_edges()
	return text.to_upper() if not text.is_empty() else p_fallback

static func selection_reason_name(p_reason_id: int) -> String:
	match p_reason_id:
		BehaviorTypesScript.SelectionReasonId.HIGHEST_SCORE:
			return "highest_score"
		BehaviorTypesScript.SelectionReasonId.DETERMINISTIC_TIE:
			return "deterministic_tie"
		BehaviorTypesScript.SelectionReasonId.HYSTERESIS:
			return "hysteresis"
		BehaviorTypesScript.SelectionReasonId.COMMITMENT:
			return "commitment"
		BehaviorTypesScript.SelectionReasonId.EMERGENCY_INTERRUPT:
			return "emergency_interrupt"
		BehaviorTypesScript.SelectionReasonId.NO_CANDIDATE:
			return "no_candidate"
		_:
			return ""

static func score_entry_before(p_left: Variant, p_right: Variant) -> bool:
	var left: Dictionary = p_left as Dictionary
	var right: Dictionary = p_right as Dictionary
	var left_score: float = float(left.get("score", 0.0))
	var right_score: float = float(right.get("score", 0.0))
	if not is_equal_approx(left_score, right_score):
		return left_score > right_score
	return str(left.get("name", "")) < str(right.get("name", ""))
