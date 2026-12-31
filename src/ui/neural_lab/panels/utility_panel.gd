extends RefCounted

const NeuralLabSnapshotScript = preload(
	"res://src/ui/neural_lab/neural_lab_snapshot.gd"
)
const LabWidgetsScript = preload("res://src/ui/neural_lab/panels/lab_widgets.gd")
const LabTextScript = preload("res://src/ui/neural_lab/panels/lab_text_format.gd")

var _choice_label: Label = null
var _scores_label: Label = null
var _commitment_label: Label = null
var _target_label: Label = null

func build(p_row: Container) -> void:
	var utility_scroll := LabWidgetsScript.build_scroll_card(
		p_row,
		"UtilityAiPanel",
		"UTILITY AI CHOOSES THE GOAL",
		1.0,
		280.0
	)
	var utility_column: VBoxContainer = LabWidgetsScript.scroll_content(
		utility_scroll
	)

	_choice_label = LabWidgetsScript.make_section_text(
		utility_column,
		"UtilityChoiceLabel",
		"Utility AI is the top-level chooser. The neural network does not choose the goal."
	)
	_scores_label = LabWidgetsScript.make_section_text(
		utility_column,
		"UtilityTopScores",
		""
	)
	_commitment_label = LabWidgetsScript.make_section_text(
		utility_column,
		"UtilityCommitment",
		""
	)
	_target_label = LabWidgetsScript.make_section_text(
		utility_column,
		"UtilityTargetPath",
		""
	)

func refresh(p_snapshot: Dictionary) -> void:
	var decision: Dictionary = p_snapshot.get("decision", {}) as Dictionary
	var goal: Dictionary = decision.get("goal", {}) as Dictionary
	var action: Dictionary = decision.get("action", {}) as Dictionary
	var score: Dictionary = decision.get("selected_score", {}) as Dictionary
	var reason: Dictionary = decision.get("selection_reason", {}) as Dictionary
	var decision_reason: Dictionary = decision.get(
		"decision_reason",
		{}
	) as Dictionary
	_choice_label.text = (
		"CURRENT CHOICE\n"
		+ "Goal: " + LabTextScript.named_entry_text(goal)
		+ "\nAction: " + LabTextScript.named_entry_text(action)
		+ "\nScore: " + LabTextScript.numeric_entry_text(score, 2)
		+ "\nSelection: " + LabTextScript.named_entry_text(reason)
		+ "\nReason: " + LabTextScript.named_entry_text(decision_reason)
		+ "\n\nUtility AI is the top-level goal/action chooser. "
		+ "The neural network is not the top-level chooser."
	)

	var scores: Array = decision.get("top_scores", []) as Array
	var score_lines: Array[String] = ["TOP 3 UTILITY SCORES"]
	if scores.is_empty():
		score_lines.append("no observation — no Utility AI trace was supplied")
	else:
		for index in range(mini(scores.size(), 3)):
			var item: Dictionary = scores[index] as Dictionary
			score_lines.append(
				"%d. %s  %s  (%s)%s" % [
					index + 1,
					str(item.get("name", "unknown")).to_upper(),
					NeuralLabSnapshotScript.format_number(
						item.get("score", null),
						2
					),
					str(item.get("reason", "no observation")),
					"  SELECTED" if bool(item.get("selected", false)) else "",
				]
			)
	_scores_label.text = "\n".join(score_lines)

	var hysteresis: Dictionary = decision.get("hysteresis", {}) as Dictionary
	var commitment: Dictionary = decision.get("commitment", {}) as Dictionary
	_commitment_label.text = (
		"HYSTERESIS & COMMITMENT\n"
		+ "Hysteresis: " + LabTextScript.hysteresis_text(hysteresis)
		+ "\nCommitment: " + LabTextScript.commitment_text(commitment)
	)

	var target: Dictionary = decision.get("target", {}) as Dictionary
	var path: Dictionary = decision.get("path", {}) as Dictionary
	_target_label.text = (
		"TARGET, PATH & OBSTACLE SOURCE\n"
		+ "Target: " + LabTextScript.target_text(target)
		+ "\nTarget reason: " + LabTextScript.available_field_text(
			target,
			"reason"
		)
		+ "\nPath status: " + LabTextScript.available_field_text(path, "status")
		+ "\nPath/memory reason: " + LabTextScript.available_field_text(
			path,
			"reason"
		)
		+ "\nObstacle source: " + LabTextScript.available_field_text(
			path,
			"obstacle_source"
		)
	)
