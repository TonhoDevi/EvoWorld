class_name SimulationMetrics
extends RefCounted

var history: Array[Dictionary] = []

func clear() -> void:
	history.clear()

func record(p_step: int, p_snapshot: Dictionary) -> void:
	var entry: Dictionary = p_snapshot.duplicate(true)
	entry["step"] = p_step
	history.append(entry)

func export_json() -> String:
	return JSON.stringify({
		"history": history,
	})
