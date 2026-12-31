extends RefCounted

const DefinitionsScript = preload(
	"res://src/ui/neural_lab/snapshot/snapshot_definitions.gd"
)
const ValuesScript = preload("res://src/ui/neural_lab/snapshot/snapshot_values.gd")

const NO_OBSERVATION: String = DefinitionsScript.NO_OBSERVATION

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
		score_text = ValuesScript.format_number(selected_score.get("value", null), 2)
	var selection: String = "Selected " + goal_name.to_upper()
	if score_text != NO_OBSERVATION:
		selection += " " + score_text
	else:
		selection += " [score " + NO_OBSERVATION + "]"

	var path_text: String = available_text(path, "reason")
	if path_text == NO_OBSERVATION and bool(path.get("observation_available", false)):
		path_text = available_text(path, "status")
	if path_text == NO_OBSERVATION and bool(target.get("active", false)):
		var target_label: String = str(target.get("label", "target")).strip_edges()
		var target_source: String = str(target.get("source", "target")).strip_edges()
		path_text = (target_label if not target_label.is_empty() else "target") \
			+ " (" + target_source + ")"

	var outputs_raw: Variant = network.get("outputs", [])
	var outputs: Array = outputs_raw as Array if outputs_raw is Array else []
	var movement_x: String = output_number(outputs, 0)
	var movement_y: String = output_number(outputs, 1)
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
	if not ValuesScript.is_finite_number(confidence):
		confidence = memory.get("average_confidence", null)
	var confidence_text: String = (
		ValuesScript.format_number(confidence, 2)
		if ValuesScript.is_finite_number(confidence)
		else NO_OBSERVATION
	)

	return selection + "; path " + path_text + "; " + vector_clause \
		+ "; memory confidence " + confidence_text + "."

static func available_text(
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

static func output_number(p_outputs: Array, p_index: int) -> String:
	if p_index < 0 or p_index >= p_outputs.size():
		return NO_OBSERVATION
	var output: Dictionary = p_outputs[p_index] as Dictionary
	if not bool(output.get("available", false)):
		return NO_OBSERVATION
	return ValuesScript.format_number(output.get("value", null), 2)
