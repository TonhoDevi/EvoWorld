class_name SimulationMetrics
extends RefCounted

var history: Array[Dictionary] = []
var max_history_entries: int = 3600

func clear() -> void:
	history.clear()

func record(p_step: int, p_snapshot: Dictionary) -> void:
	var entry: Dictionary = p_snapshot.duplicate(true)
	entry["step"] = p_step
	history.append(entry)
	var limit: int = maxi(max_history_entries, 1)
	var excess: int = history.size() - limit
	if excess > 0:
		history = history.slice(excess, history.size())

func export_json(p_metadata: Dictionary = {}) -> String:
	var payload: Dictionary = p_metadata.duplicate(true)
	payload["history"] = history
	return JSON.stringify(payload, "\t", true)

func export_csv() -> String:
	if history.is_empty():
		return "step\n"

	var headers: Array[String] = [
		"step",
		"population",
		"average_energy",
		"average_thirst",
		"average_hunger",
		"average_tiredness",
		"average_mood",
		"average_anxiety",
		"births",
		"deaths",
		"food_obtained",
	]

	for entry in history:
		for key_variant in entry.keys():
			var key: String = str(key_variant)
			if not headers.has(key):
				headers.append(key)

	var lines: Array[String] = [_csv_row(headers)]
	for entry in history:
		var values: Array[String] = []
		for header in headers:
			values.append(_csv_escape(str(entry.get(header, ""))))
		lines.append(_csv_row(values))
	return "\n".join(lines) + "\n"

func _csv_row(p_values: Array[String]) -> String:
	return ",".join(p_values)

func _csv_escape(p_value: String) -> String:
	if p_value.find(",") >= 0 or p_value.find("\"") >= 0 or p_value.find("\n") >= 0:
		return "\"" + p_value.replace("\"", "\"\"") + "\""
	return p_value
