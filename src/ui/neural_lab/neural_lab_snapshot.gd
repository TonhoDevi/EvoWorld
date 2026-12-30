class_name NeuralLabSnapshot
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")

const SCHEMA: String = "evoworld.neural_lab_snapshot"
const SCHEMA_VERSION: int = 1
const NO_OBSERVATION: String = "no observation"
const NOT_IMPLEMENTED: String = "not yet implemented"

const SENSOR_DEFINITIONS: Array[Dictionary] = [
	{
		"index": 0,
		"id": "energy",
		"label": "Energy",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Available energy fraction; 1 means full.",
	},
	{
		"index": 1,
		"id": "hunger",
		"label": "Hunger",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Hunger pressure; 1 means the strongest hunger.",
	},
	{
		"index": 2,
		"id": "thirst",
		"label": "Thirst",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Thirst pressure; 1 means the strongest thirst.",
	},
	{
		"index": 3,
		"id": "tiredness",
		"label": "Tiredness",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Fatigue pressure; 1 means fully tired.",
	},
	{
		"index": 4,
		"id": "mood",
		"label": "Mood",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Current mood; 1 is positive and 0 is negative.",
	},
	{
		"index": 5,
		"id": "anxiety",
		"label": "Anxiety",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Current anxiety; 1 is the strongest anxiety.",
	},
	{
		"index": 6,
		"id": "disease",
		"label": "Disease",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Remaining disease duration normalized to 60 simulation seconds.",
	},
	{
		"index": 7,
		"id": "age_fraction",
		"label": "Age fraction",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Age divided by the inherited target lifespan.",
	},
	{
		"index": 8,
		"id": "food_dir_x",
		"label": "Food direction X",
		"range": [-1.0, 1.0],
		"range_text": "-1..1",
		"description": "Horizontal direction toward the nearest sensed food.",
	},
	{
		"index": 9,
		"id": "food_dir_y",
		"label": "Food direction Y",
		"range": [-1.0, 1.0],
		"range_text": "-1..1",
		"description": "Vertical direction toward the nearest sensed food.",
	},
	{
		"index": 10,
		"id": "food_proximity",
		"label": "Food proximity",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Food closeness within perception radius; 1 is at the target.",
	},
	{
		"index": 11,
		"id": "water_dir_x",
		"label": "Water direction X",
		"range": [-1.0, 1.0],
		"range_text": "-1..1",
		"description": "Horizontal direction toward the nearest sensed water.",
	},
	{
		"index": 12,
		"id": "water_dir_y",
		"label": "Water direction Y",
		"range": [-1.0, 1.0],
		"range_text": "-1..1",
		"description": "Vertical direction toward the nearest sensed water.",
	},
	{
		"index": 13,
		"id": "water_proximity",
		"label": "Water proximity",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Water closeness within perception radius; 1 is at the target.",
	},
	{
		"index": 14,
		"id": "shelter",
		"label": "Shelter",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Current shelter amount; 1 is fully sheltered.",
	},
	{
		"index": 15,
		"id": "partner",
		"label": "Partner",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"description": "Partner presence flag; 1 means a partner is assigned.",
	},
]

const OUTPUT_DEFINITIONS: Array[Dictionary] = [
	{
		"index": 0,
		"id": "movement_x",
		"label": "Movement X",
		"range": [-1.0, 1.0],
		"range_text": "-1..1",
		"mechanics_status": "active in movement mechanics (action-dependent)",
	},
	{
		"index": 1,
		"id": "movement_y",
		"label": "Movement Y",
		"range": [-1.0, 1.0],
		"range_text": "-1..1",
		"mechanics_status": "active in movement mechanics (action-dependent)",
	},
	{
		"index": 2,
		"id": "rest_modulation",
		"label": "Rest modulation",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"mechanics_status": "computed / not yet active",
	},
	{
		"index": 3,
		"id": "social_modulation",
		"label": "Social modulation",
		"range": [0.0, 1.0],
		"range_text": "0..1",
		"mechanics_status": "computed / not yet active",
	},
]

const GENOTYPE_DEFINITIONS: Array[Dictionary] = [
	{"id": "speed", "label": "Speed multiplier"},
	{"id": "metabolism", "label": "Metabolism multiplier"},
	{"id": "perception", "label": "Perception multiplier"},
	{"id": "lifespan", "label": "Target lifespan"},
	{"id": "disease_resistance", "label": "Disease resistance multiplier"},
	{"id": "rest_efficiency", "label": "Rest efficiency multiplier"},
	{"id": "swimming_capacity", "label": "Swimming capacity"},
]

static func from_creature(
	p_creature: CreatureStateScript,
	p_decision_trace: Dictionary = {}
) -> Dictionary:
	var snapshot: Dictionary = empty()
	if p_creature == null:
		snapshot["summary"] = build_summary(snapshot)
		return snapshot

	snapshot["identity"] = {
		"available": true,
		"id": p_creature.id,
		"generation": p_creature.generation,
		"alive": p_creature.alive,
		"position": [p_creature.position.x, p_creature.position.y],
		"age": _finite_or_null(p_creature.age),
	}
	snapshot["decision"] = _capture_decision(p_creature, p_decision_trace)
	snapshot["sensors"] = _capture_sensors(p_creature)
	snapshot["network"] = _capture_network(p_creature)
	snapshot["memory"] = _capture_memory(p_creature, p_decision_trace)
	snapshot["evolution"] = _capture_evolution(p_creature, p_decision_trace)
	snapshot["summary"] = build_summary(snapshot)
	return snapshot

static func normalize(p_snapshot: Dictionary) -> Dictionary:
	var normalized: Dictionary = (
		p_snapshot.duplicate(true) as Dictionary
		if not p_snapshot.is_empty()
		else empty()
	)
	normalized["schema"] = SCHEMA
	normalized["schema_version"] = SCHEMA_VERSION

	var defaults: Dictionary = empty()
	for key: String in defaults:
		if not normalized.has(key):
			normalized[key] = (defaults[key] as Variant).duplicate(true) \
				if defaults[key] is Dictionary or defaults[key] is Array \
				else defaults[key]

	normalized["sensors"] = _normalize_sensors(normalized.get("sensors", []))
	normalized["network"] = _normalize_network(
		normalized.get("network", {}) as Dictionary
	)
	normalized["summary"] = build_summary(normalized)
	return normalized

static func empty() -> Dictionary:
	return {
		"schema": SCHEMA,
		"schema_version": SCHEMA_VERSION,
		"identity": {
			"available": false,
			"id": null,
			"generation": null,
			"alive": null,
			"position": null,
			"age": null,
		},
		"decision": {
			"chooser": "Utility AI",
			"network_role": "Movement modulation; the neural network is not the top-level chooser.",
			"goal": {"available": false, "name": NO_OBSERVATION},
			"action": {"available": false, "name": NO_OBSERVATION},
			"selected_score": {"available": false, "value": null},
			"selection_reason": {"available": false, "name": NO_OBSERVATION},
			"decision_reason": {"available": false, "name": NO_OBSERVATION},
			"top_scores_available": false,
			"top_scores": [],
			"hysteresis": {
				"observation_available": false,
				"active": null,
				"bonus": null,
			},
			"commitment": {
				"observation_available": false,
				"goal_remaining": null,
				"action_remaining": null,
				"active": null,
			},
			"target": {
				"observation_available": false,
				"active": false,
				"label": NO_OBSERVATION,
				"position": null,
				"source": NO_OBSERVATION,
				"reason": NO_OBSERVATION,
				"creature_id": null,
				"memory_id": null,
				"is_memory": false,
			},
			"path": {
				"observation_available": false,
				"status": NO_OBSERVATION,
				"reason": NO_OBSERVATION,
				"obstacle_source": NO_OBSERVATION,
			},
		},
		"sensors": _normalize_sensors([]),
		"network": _empty_network(),
		"memory": {
			"learning_scope": "Lifetime observations and outcomes; not genetic learning.",
			"observation_available": false,
			"active_count": 0,
			"average_confidence": null,
			"average_usefulness": null,
			"successes": 0,
			"failures": 0,
			"records": [],
			"target_record": null,
			"recent_habits": [],
			"recent_habits_status": NOT_IMPLEMENTED,
			"familiar_places": [],
			"familiar_places_status": NO_OBSERVATION,
			"territory": {
				"observation_available": false,
				"status": NO_OBSERVATION,
				"anchor": null,
				"radius": null,
				"confidence": null,
				"claim_strength": null,
				"familiarity": null,
			},
		},
		"evolution": {
			"learning_scope": "Inherited genotype and neural parameters; mutation acts between generations.",
			"observation_available": false,
			"generation": null,
			"genotype_traits": [],
			"phenotype_traits": [],
			"personality": {
				"observation_available": false,
				"status": NOT_IMPLEMENTED,
				"traits": [],
			},
			"swim_capacity": {
				"observation_available": false,
				"status": NOT_IMPLEMENTED,
				"value": null,
			},
			"parents": {
				"observation_available": false,
				"status": "no observation — direct parent IDs are not recorded",
				"items": [],
			},
			"parent_differences": [],
			"network_weight_differences": [],
		},
		"summary": "",
	}

static func build_summary(p_snapshot: Dictionary) -> String:
	var decision: Dictionary = p_snapshot.get("decision", {}) as Dictionary
	var goal: Dictionary = decision.get("goal", {}) as Dictionary
	var action: Dictionary = decision.get("action", {}) as Dictionary
	var selected_score: Dictionary = decision.get("selected_score", {}) as Dictionary
	var target: Dictionary = decision.get("target", {}) as Dictionary
	var path: Dictionary = decision.get("path", {}) as Dictionary
	var network: Dictionary = p_snapshot.get("network", {}) as Dictionary
	var memory: Dictionary = p_snapshot.get("memory", {}) as Dictionary

	var goal_name: String = (
		str(goal.get("name", NO_OBSERVATION))
		if bool(goal.get("available", false))
		else NO_OBSERVATION
	)
	var score_text: String = NO_OBSERVATION
	if bool(selected_score.get("available", false)):
		score_text = format_number(selected_score.get("value", null), 2)
	var selection: String = "Selected " + goal_name.to_upper()
	if score_text != NO_OBSERVATION:
		selection += " " + score_text
	else:
		selection += " [score " + NO_OBSERVATION + "]"

	var path_text: String = _available_text(path, "reason")
	if path_text == NO_OBSERVATION and bool(path.get("observation_available", false)):
		path_text = _available_text(path, "status")
	if path_text == NO_OBSERVATION and bool(target.get("active", false)):
		var target_label: String = str(target.get("label", "target")).strip_edges()
		var target_source: String = str(target.get("source", "target")).strip_edges()
		path_text = (target_label if not target_label.is_empty() else "target") \
			+ " (" + target_source + ")"

	var outputs_raw: Variant = network.get("outputs", [])
	var outputs: Array = outputs_raw as Array if outputs_raw is Array else []
	var movement_x: String = _output_number(outputs, 0)
	var movement_y: String = _output_number(outputs, 1)
	var vector_text: String = "no observation"
	if movement_x != NO_OBSERVATION and movement_y != NO_OBSERVATION:
		vector_text = movement_x + "," + movement_y

	var action_name: String = str(action.get("name", "")).to_upper()
	var vector_clause: String = "neural vector " + vector_text
	if vector_text != NO_OBSERVATION:
		if (
			action_name == "EXPLORE"
			or action_name == "SEEK"
			or action_name == "TRAVEL"
			or action_name == "FLEE"
			or action_name == "SOCIALIZE"
			or action_name == "FOLLOW_PARTNER"
		):
			vector_clause += " modulates travel"
		else:
			vector_clause += " computed (not driving the current action)"

	var confidence: Variant = null
	var target_record: Variant = memory.get("target_record", null)
	if target_record is Dictionary:
		confidence = (target_record as Dictionary).get("confidence", null)
	if not _is_finite_number(confidence):
		confidence = memory.get("average_confidence", null)
	var confidence_text: String = (
		format_number(confidence, 2)
		if _is_finite_number(confidence)
		else NO_OBSERVATION
	)

	return selection + "; path " + path_text + "; " + vector_clause \
		+ "; memory confidence " + confidence_text + "."

static func get_sensor_definitions() -> Array[Dictionary]:
	return SENSOR_DEFINITIONS.duplicate(true)

static func get_output_definitions() -> Array[Dictionary]:
	return OUTPUT_DEFINITIONS.duplicate(true)

static func format_number(p_value: Variant, p_decimals: int = 2) -> String:
	if not _is_finite_number(p_value):
		return NO_OBSERVATION
	var decimals: int = clampi(p_decimals, 0, 4)
	var format: String = "%." + str(decimals) + "f"
	return format % float(p_value)

static func _capture_decision(
	p_creature: CreatureStateScript,
	p_trace: Dictionary
) -> Dictionary:
	var nested: Dictionary = _dictionary_value(p_trace.get("decision", {}))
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

	var raw_goal: Variant = _trace_value(p_trace, nested, "goal", null)
	if raw_goal is Dictionary:
		var goal_data: Dictionary = raw_goal as Dictionary
		goal_name = _string_or_goal_name(
			goal_data.get("name", goal_data.get("id", goal_name)),
			goal_name
		)
		if goal_data.has("score"):
			score_available = _is_finite_number(goal_data["score"])
			selected_score = float(goal_data["score"]) if score_available else 0.0
	elif raw_goal != null:
		goal_name = _string_or_goal_name(raw_goal, goal_name)

	var raw_action: Variant = _trace_value(p_trace, nested, "action", null)
	if raw_action is Dictionary:
		var action_data: Dictionary = raw_action as Dictionary
		action_name = _string_or_action_name(
			action_data.get("name", action_data.get("id", action_name)),
			action_name
		)
	elif raw_action != null:
		action_name = _string_or_action_name(raw_action, action_name)

	var raw_selected_score: Variant = _trace_value(
		p_trace,
		nested,
		"selected_score",
		null
	)
	if _is_finite_number(raw_selected_score):
		selected_score = float(raw_selected_score)
		score_available = true

	var selection_reason: String = ""
	if state != null:
		selection_reason = _selection_reason_name(
			int(state.last_selection_reason_id)
		)
	var reason_raw: Variant = _trace_value(
		p_trace,
		nested,
		"selection_reason",
		null
	)
	if reason_raw != null:
		selection_reason = str(reason_raw).strip_edges()

	var decision_reason: String = ""
	var reason_value: Variant = _trace_value(p_trace, nested, "reason", null)
	if reason_value != null:
		decision_reason = str(reason_value).strip_edges()

	var raw_scores: Variant = _trace_value(
		p_trace,
		nested,
		"top_scores",
		_trace_value(p_trace, nested, "goal_scores", [])
	)
	var top_scores: Array = _normalize_top_scores(raw_scores, goal_name)
	if decision_reason.is_empty() and not top_scores.is_empty():
		decision_reason = str(
			(top_scores[0] as Dictionary).get("reason", "")
		)

	var hysteresis_raw: Variant = _trace_value(
		p_trace,
		nested,
		"hysteresis",
		{}
	)
	var hysteresis_data: Dictionary = _dictionary_value(hysteresis_raw)
	var hysteresis_available: bool = (
		not hysteresis_data.is_empty()
		or not selection_reason.is_empty()
	)
	var hysteresis_active: Variant = hysteresis_data.get(
		"active",
		selection_reason.to_lower() == "hysteresis"
	)
	var hysteresis_bonus: Variant = _finite_or_null(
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
	var commitment_data: Dictionary = _dictionary_value(
		_trace_value(p_trace, nested, "commitment", {})
	)
	if commitment_data.has("goal_remaining"):
		goal_commit_remaining = float(
			_finite_or_null(commitment_data.get("goal_remaining", null))
		) if _is_finite_number(commitment_data.get("goal_remaining", null)) \
			else goal_commit_remaining
	if commitment_data.has("action_remaining"):
		action_commit_remaining = float(
			_finite_or_null(commitment_data.get("action_remaining", null))
		) if _is_finite_number(commitment_data.get("action_remaining", null)) \
			else action_commit_remaining

	var target_data: Dictionary = _capture_target(p_creature, p_trace, nested)
	var path_data: Dictionary = _capture_path(p_trace, nested)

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

static func _capture_target(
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

	var raw_target: Variant = _trace_value(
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
			result["position"] = _position_to_array(target["position"])
		if target.has("source"):
			result["source"] = str(target["source"])
		if target.has("reason"):
			result["reason"] = str(target["reason"])
		if target.has("creature_id"):
			result["creature_id"] = _finite_or_null(target["creature_id"])
		if target.has("memory_id"):
			result["memory_id"] = _finite_or_null(target["memory_id"])
		if target.has("is_memory"):
			result["is_memory"] = bool(target["is_memory"])
		result["observation_available"] = true
	return result

static func _capture_path(
	p_trace: Dictionary,
	p_nested_decision: Dictionary
) -> Dictionary:
	var raw_path: Variant = _trace_value(
		p_trace,
		p_nested_decision,
		"path",
		{}
	)
	var path: Dictionary = _dictionary_value(raw_path)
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

static func _capture_sensors(
	p_creature: CreatureStateScript
) -> Array:
	var values: Array = []
	for index: int in range(16):
		var value: Variant = null
		var available: bool = (
			p_creature.neural_initialized
			and index < p_creature.observations.size()
		)
		if available:
			value = _finite_or_null(p_creature.observations[index])
			available = _is_finite_number(value)
		values.append({
			"value": value,
			"available": available,
		})
	return _normalize_sensors(values)

static func _capture_network(p_creature: CreatureStateScript) -> Dictionary:
	var result: Dictionary = _empty_network()
	result["initialized"] = p_creature.neural_initialized
	var genome: GenomeScript = p_creature.genome
	if genome == null:
		return result

	result["weights_available"] = true
	result["input_weights"] = _copy_float_array(
		genome.input_weights,
		GenomeScript.INPUT_COUNT * GenomeScript.HIDDEN_COUNT
	)
	result["input_biases"] = _copy_float_array(
		genome.input_biases,
		GenomeScript.HIDDEN_COUNT
	)
	result["output_weights"] = _copy_float_array(
		genome.output_weights,
		GenomeScript.HIDDEN_COUNT * GenomeScript.OUTPUT_COUNT
	)
	result["output_biases"] = _copy_float_array(
		genome.output_biases,
		GenomeScript.OUTPUT_COUNT
	)

	var hidden: Array = []
	for index in range(GenomeScript.HIDDEN_COUNT):
		var value: Variant = null
		var available: bool = (
			p_creature.neural_initialized
			and index < p_creature.hidden_state.size()
		)
		if available:
			value = _finite_or_null(p_creature.hidden_state[index])
			available = _is_finite_number(value)
		hidden.append({
			"index": index,
			"id": "hidden_" + str(index + 1),
			"label": "Hidden " + str(index + 1),
			"value": value,
			"available": available,
		})
	result["hidden"] = hidden

	var output_values: Array = [
		p_creature.neural_decision.x,
		p_creature.neural_decision.y,
		p_creature.neural_decision.z,
		p_creature.neural_decision.w,
	]
	result["outputs"] = _normalize_outputs(output_values)
	if not p_creature.neural_initialized:
		for output: Dictionary in result["outputs"]:
			output["value"] = null
			output["available"] = false
	return result

static func _capture_memory(
	p_creature: CreatureStateScript,
	p_trace: Dictionary
) -> Dictionary:
	var result: Dictionary = (empty()["memory"] as Dictionary).duplicate(true)
	result["observation_available"] = true
	var records: Array = []
	var confidence_sum: float = 0.0
	var usefulness_sum: float = 0.0
	var success_total: int = 0
	var failure_total: int = 0
	var target_record: Dictionary = {}

	for slot in range(p_creature.memory_store.get_capacity()):
		var record = p_creature.memory_store.get_record_in_slot(slot)
		if record == null or not record.is_active:
			continue
		var item: Dictionary = {
			"slot": record.slot,
			"id": record.record_id,
			"kind": String(MemoryTypesScript.kind_name(record.kind)),
			"position": [record.position.x, record.position.y],
			"confidence": record.confidence,
			"strength": record.strength,
			"usefulness": record.usefulness,
			"safety": record.safety,
			"successes": record.successes,
			"failures": record.failures,
			"age": record.age,
			"last_updated_time": record.last_updated_time,
		}
		records.append(item)
		confidence_sum += record.confidence
		usefulness_sum += record.usefulness
		success_total += record.successes
		failure_total += record.failures
		if (
			p_creature.behavior_target_memory_id > 0
			and record.record_id == p_creature.behavior_target_memory_id
		):
			target_record = item.duplicate(true)

	records.sort_custom(_memory_record_newer_before)
	var record_count: int = records.size()
	result["active_count"] = record_count
	result["records"] = records
	result["successes"] = success_total
	result["failures"] = failure_total
	result["average_confidence"] = (
		confidence_sum / float(record_count)
		if record_count > 0
		else null
	)
	result["average_usefulness"] = (
		usefulness_sum / float(record_count)
		if record_count > 0
		else null
	)
	result["target_record"] = (
		target_record
		if not target_record.is_empty()
		else null
	)

	var trace_memory: Dictionary = _dictionary_value(p_trace.get("memory", {}))
	var habits_raw: Variant = trace_memory.get(
		"recent_habits",
		p_trace.get("recent_habits", [])
	)
	var habits: Array = _string_array(habits_raw)
	if not habits.is_empty():
		result["recent_habits"] = habits
		result["recent_habits_status"] = "observed"

	var familiar_raw: Variant = trace_memory.get(
		"familiar_places",
		p_trace.get("familiar_places", [])
	)
	var familiar: Array = _normalize_familiar_places(familiar_raw)
	if not familiar.is_empty():
		result["familiar_places"] = familiar
		result["familiar_places_status"] = "observed"

	var territory: Dictionary = _dictionary_value(
		p_trace.get("territory", trace_memory.get("territory", {}))
	)
	if not territory.is_empty():
		result["territory"] = {
			"observation_available": true,
			"status": str(territory.get("status", "observed")),
			"anchor": _position_to_array(territory.get("anchor", null)),
			"radius": _finite_or_null(territory.get("radius", null)),
			"confidence": _finite_or_null(territory.get("confidence", null)),
			"claim_strength": _finite_or_null(
				territory.get("claim_strength", null)
			),
			"familiarity": _finite_or_null(
				territory.get("familiarity", null)
			),
		}
		var territory_places: Variant = territory.get("familiar_places", [])
		var normalized_places: Array = _normalize_familiar_places(
			territory_places
		)
		if (
			normalized_places.size() > 0
			and familiar.is_empty()
		):
			result["familiar_places"] = normalized_places
			result["familiar_places_status"] = "observed"
	return result

static func _capture_evolution(
	p_creature: CreatureStateScript,
	p_trace: Dictionary
) -> Dictionary:
	var result: Dictionary = (empty()["evolution"] as Dictionary).duplicate(true)
	result["observation_available"] = p_creature.genome != null
	result["generation"] = p_creature.generation

	var genome: GenomeScript = p_creature.genome
	if genome != null:
		for definition: Dictionary in GENOTYPE_DEFINITIONS:
			var trait_id: String = str(definition["id"])
			result["genotype_traits"] = _append_dictionary(
				result["genotype_traits"],
				{
					"id": trait_id,
					"label": str(definition["label"]),
					"value": _genome_trait(genome, trait_id),
					"available": true,
				}
			)

		if genome.phenotype != null:
			var phenotype_data: Dictionary = genome.phenotype.to_data()
			for trait_name: String in phenotype_data:
				result["phenotype_traits"] = _append_dictionary(
					result["phenotype_traits"],
					{
						"id": trait_name,
						"label": trait_name.capitalize(),
						"value": _finite_or_null(phenotype_data[trait_name]),
						"available": _is_finite_number(phenotype_data[trait_name]),
					}
				)

	var evolution_trace: Dictionary = _dictionary_value(
		p_trace.get("evolution", p_trace.get("inheritance", {}))
	)
	var personality_raw: Variant = evolution_trace.get(
		"personality_traits",
		p_trace.get("personality_traits", [])
	)
	var personality_traits: Array = _normalize_traits(personality_raw)
	if not personality_traits.is_empty():
		result["personality"] = {
			"observation_available": true,
			"status": str(
				evolution_trace.get(
					"personality_status",
					"observed personality inputs"
				)
			),
			"traits": personality_traits,
		}

	var swim_raw: Variant = evolution_trace.get(
		"swim_capacity",
		p_trace.get(
			"swim_capacity",
			genome.get_swimming_capacity()
			if genome != null
			else null
		)
	)
	if _is_finite_number(swim_raw):
		result["swim_capacity"] = {
			"observation_available": true,
			"status": "observed",
			"value": float(swim_raw),
		}

	var parents_raw: Variant = evolution_trace.get(
		"parents",
		p_trace.get("parents", [])
	)
	var parents: Array = _normalize_parents(parents_raw)
	if not parents.is_empty():
		result["parents"] = {
			"observation_available": true,
			"status": "supplied by decision trace",
			"items": parents,
		}
		_build_parent_differences(result, parents, genome)
	return result

static func _build_parent_differences(
	p_result: Dictionary,
	p_parents: Array,
	p_genome: GenomeScript
) -> void:
	if p_genome == null:
		return
	var trait_differences: Array = []
	var weight_differences: Array = []
	for parent_raw: Variant in p_parents:
		var parent: Dictionary = parent_raw as Dictionary
		var parent_traits: Dictionary = parent.get("traits", {}) as Dictionary
		var parent_id: Variant = parent.get("id", null)
		for definition: Dictionary in GENOTYPE_DEFINITIONS:
			var trait_id: String = str(definition["id"])
			if not parent_traits.has(trait_id):
				continue
			var parent_value: Variant = parent_traits[trait_id]
			var current_value: float = _genome_trait(p_genome, trait_id)
			if not _is_finite_number(parent_value):
				continue
			trait_differences.append({
				"parent_id": parent_id,
				"trait": trait_id,
				"label": str(definition["label"]),
				"parent_value": float(parent_value),
				"current_value": current_value,
				"difference": current_value - float(parent_value),
			})

		var parent_input: Array = _number_array(
			parent.get("input_weights", [])
		)
		var parent_output: Array = _number_array(
			parent.get("output_weights", [])
		)
		if parent_input.size() == p_genome.input_weights.size():
			weight_differences.append(
				_weight_difference_entry(
					parent_id,
					"input_weights",
					parent_input,
					p_genome.input_weights
				)
			)
		if parent_output.size() == p_genome.output_weights.size():
			weight_differences.append(
				_weight_difference_entry(
					parent_id,
					"output_weights",
					parent_output,
					p_genome.output_weights
				)
			)
	p_result["parent_differences"] = trait_differences
	p_result["network_weight_differences"] = weight_differences

static func _weight_difference_entry(
	p_parent_id: Variant,
	p_label: String,
	p_parent_values: Array,
	p_current: PackedFloat32Array
) -> Dictionary:
	var difference_sum: float = 0.0
	var changed_count: int = 0
	for index in range(mini(p_parent_values.size(), p_current.size())):
		var difference: float = absf(
			p_current[index] - float(p_parent_values[index])
		)
		difference_sum += difference
		if difference > 0.000001:
			changed_count += 1
	return {
		"parent_id": p_parent_id,
		"label": p_label,
		"count": p_current.size(),
		"changed_count": changed_count,
		"mean_absolute_difference": (
			difference_sum / float(maxi(p_current.size(), 1))
		),
	}

static func _normalize_sensors(p_raw: Variant) -> Array:
	var raw: Array = p_raw as Array if p_raw is Array else []
	return _normalize_entries(raw, SENSOR_DEFINITIONS)

static func _normalize_outputs(p_raw: Variant) -> Array:
	var raw: Array = p_raw as Array if p_raw is Array else []
	return _normalize_entries(raw, OUTPUT_DEFINITIONS)

static func _normalize_entries(
	p_raw: Array,
	p_definitions: Array[Dictionary]
) -> Array:
	var normalized: Array = []
	for definition: Dictionary in p_definitions:
		var item: Dictionary = definition.duplicate(true)
		var index: int = int(definition["index"])
		var raw_item: Variant = null
		if index < p_raw.size():
			raw_item = p_raw[index]
		if raw_item is Dictionary:
			var supplied: Dictionary = raw_item as Dictionary
			if supplied.has("value"):
				item["value"] = supplied.get("value", null)
			if supplied.has("available"):
				item["available"] = bool(supplied.get("available", false))
		elif _is_finite_number(raw_item):
			item["value"] = float(raw_item)
			item["available"] = true
		if not item.has("value"):
			item["value"] = null
		if not item.has("available"):
			item["available"] = false
		if not _is_finite_number(item.get("value", null)):
			item["value"] = null
			item["available"] = false
		normalized.append(item)
	return normalized

static func _empty_network() -> Dictionary:
	return {
		"initialized": false,
		"architecture": [16, 6, 4],
		"weights_available": false,
		"input_weights": _null_array(16 * 6),
		"input_biases": _null_array(6),
		"hidden": [
			{
				"index": 0, "id": "hidden_1", "label": "Hidden 1",
				"value": null, "available": false,
			},
			{
				"index": 1, "id": "hidden_2", "label": "Hidden 2",
				"value": null, "available": false,
			},
			{
				"index": 2, "id": "hidden_3", "label": "Hidden 3",
				"value": null, "available": false,
			},
			{
				"index": 3, "id": "hidden_4", "label": "Hidden 4",
				"value": null, "available": false,
			},
			{
				"index": 4, "id": "hidden_5", "label": "Hidden 5",
				"value": null, "available": false,
			},
			{
				"index": 5, "id": "hidden_6", "label": "Hidden 6",
				"value": null, "available": false,
			},
		],
		"output_weights": _null_array(6 * 4),
		"output_biases": _null_array(4),
		"outputs": _normalize_outputs([]),
	}

static func _normalize_network(p_raw: Dictionary) -> Dictionary:
	var result: Dictionary = _empty_network()
	for key: String in p_raw:
		if key != "hidden" and key != "outputs":
			result[key] = p_raw[key]
	result["architecture"] = [16, 6, 4]
	result["input_weights"] = _normalize_numeric_array(
		result.get("input_weights", []),
		16 * 6
	)
	result["input_biases"] = _normalize_numeric_array(
		result.get("input_biases", []),
		6
	)
	result["output_weights"] = _normalize_numeric_array(
		result.get("output_weights", []),
		6 * 4
	)
	result["output_biases"] = _normalize_numeric_array(
		result.get("output_biases", []),
		4
	)

	var raw_hidden: Array = (
		p_raw.get("hidden", []) as Array
		if p_raw.get("hidden", []) is Array
		else []
	)
	var hidden: Array = []
	for index in range(6):
		var item: Dictionary = {
			"index": index,
			"id": "hidden_" + str(index + 1),
			"label": "Hidden " + str(index + 1),
			"value": null,
			"available": false,
		}
		if index < raw_hidden.size() and raw_hidden[index] is Dictionary:
			var supplied: Dictionary = raw_hidden[index] as Dictionary
			var value: Variant = supplied.get("value", null)
			if _is_finite_number(value):
				item["value"] = float(value)
				item["available"] = bool(supplied.get("available", true))
		hidden.append(item)
	result["hidden"] = hidden
	result["outputs"] = _normalize_outputs(p_raw.get("outputs", []))
	return result

static func _normalize_top_scores(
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
		if not _is_finite_number(score_raw):
			continue
		var name: String = _string_or_goal_name(
			item.get("goal", item.get("name", item.get("id", ""))),
			""
		)
		if name.is_empty():
			continue
		normalized.append({
			"name": name,
			"score": float(score_raw),
			"raw_score": _finite_or_null(
				item.get("raw_score", score_raw)
			),
			"effective_score": _finite_or_null(
				item.get("effective_score", score_raw)
			),
			"reason": str(item.get("reason", NO_OBSERVATION)),
			"selected": bool(
				item.get("selected", name == p_selected_goal)
			),
		})
	normalized.sort_custom(_score_entry_before)
	normalized.resize(mini(normalized.size(), 3))
	return normalized

static func _normalize_parents(p_raw: Variant) -> Array:
	if not p_raw is Array:
		return []
	var result: Array = []
	for raw_item: Variant in p_raw as Array:
		if not raw_item is Dictionary:
			continue
		var item: Dictionary = raw_item as Dictionary
		var traits_raw: Variant = item.get(
			"traits",
			item.get("genotype", item.get("genome", {}))
		)
		var traits: Dictionary = _normalize_trait_dictionary(traits_raw)
		result.append({
			"id": item.get("id", null),
			"generation": _finite_or_null(item.get("generation", null)),
			"traits": traits,
			"input_weights": _number_array(item.get("input_weights", [])),
			"output_weights": _number_array(item.get("output_weights", [])),
		})
	return result

static func _normalize_familiar_places(p_raw: Variant) -> Array:
	if not p_raw is Array:
		return []
	var result: Array = []
	for raw_item: Variant in p_raw as Array:
		var item: Dictionary = {}
		if raw_item is String or raw_item is StringName:
			item = {"label": str(raw_item), "position": null, "familiarity": null}
		elif raw_item is Dictionary:
			var source: Dictionary = raw_item as Dictionary
			item = {
				"label": str(
					source.get("label", source.get("name", "familiar place"))
				),
				"position": _position_to_array(source.get("position", null)),
				"familiarity": _finite_or_null(
					source.get("familiarity", null)
				),
			}
		if not item.is_empty():
			result.append(item)
	return result

static func _normalize_traits(p_raw: Variant) -> Array:
	if p_raw is Array:
		return p_raw.duplicate(true)
	if p_raw is Dictionary:
		var result: Array = []
		for key: Variant in (p_raw as Dictionary):
			result.append({
				"id": str(key),
				"label": str(key).capitalize(),
				"value": _finite_or_null((p_raw as Dictionary)[key]),
				"available": _is_finite_number(
					(p_raw as Dictionary)[key]
				),
			})
		return result
	return []

static func _normalize_trait_dictionary(p_raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if not p_raw is Dictionary:
		return result
	for key: Variant in p_raw as Dictionary:
		var value: Variant = (p_raw as Dictionary)[key]
		if _is_finite_number(value):
			result[str(key)] = float(value)
	return result

static func _normalize_numeric_array(
	p_raw: Variant,
	p_expected_size: int
) -> Array:
	var raw: Array = p_raw as Array if p_raw is Array else []
	var result: Array = []
	result.resize(p_expected_size)
	result.fill(null)
	for index in range(mini(raw.size(), p_expected_size)):
		if _is_finite_number(raw[index]):
			result[index] = float(raw[index])
	return result

static func _copy_float_array(
	p_source: PackedFloat32Array,
	p_expected_size: int
) -> Array:
	var result: Array = _null_array(p_expected_size)
	for index in range(mini(p_source.size(), p_expected_size)):
		result[index] = _finite_or_null(p_source[index])
	return result

static func _number_array(p_raw: Variant) -> Array:
	var result: Array = []
	if not p_raw is Array:
		return result
	for value: Variant in p_raw as Array:
		if _is_finite_number(value):
			result.append(float(value))
	return result

static func _null_array(p_size: int) -> Array:
	var result: Array = []
	result.resize(p_size)
	result.fill(null)
	return result

static func _trace_value(
	p_trace: Dictionary,
	p_nested: Dictionary,
	p_key: String,
	p_default: Variant
) -> Variant:
	if p_nested.has(p_key):
		return p_nested[p_key]
	return p_trace.get(p_key, p_default)

static func _string_or_goal_name(p_value: Variant, p_fallback: String) -> String:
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

static func _string_or_action_name(p_value: Variant, p_fallback: String) -> String:
	if p_value is int:
		var action_id: int = int(p_value)
		if BehaviorTypesScript.is_action_id(action_id):
			return String(
				BehaviorTypesScript.action_name(action_id)
			).to_upper()
	var text: String = str(p_value).strip_edges()
	return text.to_upper() if not text.is_empty() else p_fallback

static func _selection_reason_name(p_reason_id: int) -> String:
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

static func _genome_trait(p_genome: GenomeScript, p_id: String) -> float:
	match p_id:
		"speed":
			return p_genome.speed
		"metabolism":
			return p_genome.metabolism
		"perception":
			return p_genome.perception
		"lifespan":
			return p_genome.lifespan
		"disease_resistance":
			return p_genome.disease_resistance
		"rest_efficiency":
			return p_genome.rest_efficiency
	return 0.0

static func _position_to_array(p_raw: Variant) -> Variant:
	if p_raw is Vector2:
		var position: Vector2 = p_raw
		return [position.x, position.y] \
			if is_finite(position.x) and is_finite(position.y) \
			else null
	if p_raw is Vector2i:
		var position_i: Vector2i = p_raw
		return [position_i.x, position_i.y]
	if p_raw is Array:
		var coordinates: Array = p_raw
		if (
			coordinates.size() == 2
			and _is_finite_number(coordinates[0])
			and _is_finite_number(coordinates[1])
		):
			return [float(coordinates[0]), float(coordinates[1])]
	return null

static func _dictionary_value(p_value: Variant) -> Dictionary:
	return p_value as Dictionary if p_value is Dictionary else {}

static func _string_array(p_raw: Variant) -> Array:
	var result: Array = []
	if not p_raw is Array:
		return result
	for item: Variant in p_raw as Array:
		var text: String = str(item).strip_edges()
		if not text.is_empty():
			result.append(text)
	return result

static func _append_dictionary(p_raw: Variant, p_item: Dictionary) -> Array:
	var result: Array = (
		(p_raw as Array).duplicate(true)
		if p_raw is Array
		else []
	)
	result.append(p_item)
	return result

static func _available_text(
	p_data: Dictionary,
	p_key: String
) -> String:
	var available: bool = bool(
		p_data.get("observation_available", p_data.get("available", false))
	)
	var text: String = str(p_data.get(p_key, NO_OBSERVATION)).strip_edges()
	if not available or text.is_empty() or text == NO_OBSERVATION:
		return NO_OBSERVATION
	return text

static func _output_number(p_outputs: Array, p_index: int) -> String:
	if p_index < 0 or p_index >= p_outputs.size():
		return NO_OBSERVATION
	var output: Dictionary = p_outputs[p_index] as Dictionary
	if not bool(output.get("available", false)):
		return NO_OBSERVATION
	return format_number(output.get("value", null), 2)

static func _finite_or_null(p_value: Variant) -> Variant:
	return float(p_value) if _is_finite_number(p_value) else null

static func _is_finite_number(p_value: Variant) -> bool:
	if not (p_value is int or p_value is float):
		return false
	return is_finite(float(p_value))

static func _score_entry_before(p_left: Variant, p_right: Variant) -> bool:
	var left: Dictionary = p_left as Dictionary
	var right: Dictionary = p_right as Dictionary
	var left_score: float = float(left.get("score", 0.0))
	var right_score: float = float(right.get("score", 0.0))
	if not is_equal_approx(left_score, right_score):
		return left_score > right_score
	return str(left.get("name", "")) < str(right.get("name", ""))

static func _memory_record_newer_before(
	p_left: Variant,
	p_right: Variant
) -> bool:
	var left: Dictionary = p_left as Dictionary
	var right: Dictionary = p_right as Dictionary
	var left_time: float = float(left.get("last_updated_time", 0.0))
	var right_time: float = float(right.get("last_updated_time", 0.0))
	if not is_equal_approx(left_time, right_time):
		return left_time > right_time
	return int(left.get("id", 0)) < int(right.get("id", 0))
