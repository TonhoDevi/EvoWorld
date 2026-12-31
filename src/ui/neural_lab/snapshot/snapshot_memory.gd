extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")
const SchemaScript = preload("res://src/ui/neural_lab/snapshot/snapshot_schema.gd")
const ValuesScript = preload("res://src/ui/neural_lab/snapshot/snapshot_values.gd")

static func capture_memory(
	p_creature: CreatureStateScript,
	p_trace: Dictionary
) -> Dictionary:
	var result: Dictionary = (SchemaScript.empty()["memory"] as Dictionary).duplicate(true)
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

	records.sort_custom(memory_record_newer_before)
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

	var trace_memory: Dictionary = ValuesScript.dictionary_value(
		p_trace.get("memory", {})
	)
	var habits_raw: Variant = trace_memory.get(
		"recent_habits",
		p_trace.get("recent_habits", [])
	)
	var habits: Array = ValuesScript.string_array(habits_raw)
	if not habits.is_empty():
		result["recent_habits"] = habits
		result["recent_habits_status"] = "observed"

	var familiar_raw: Variant = trace_memory.get(
		"familiar_places",
		p_trace.get("familiar_places", [])
	)
	var familiar: Array = normalize_familiar_places(familiar_raw)
	if not familiar.is_empty():
		result["familiar_places"] = familiar
		result["familiar_places_status"] = "observed"

	var territory: Dictionary = ValuesScript.dictionary_value(
		p_trace.get("territory", trace_memory.get("territory", {}))
	)
	if not territory.is_empty():
		result["territory"] = {
			"observation_available": true,
			"status": str(territory.get("status", "observed")),
			"anchor": ValuesScript.position_to_array(territory.get("anchor", null)),
			"radius": ValuesScript.finite_or_null(territory.get("radius", null)),
			"confidence": ValuesScript.finite_or_null(
				territory.get("confidence", null)
			),
			"claim_strength": ValuesScript.finite_or_null(
				territory.get("claim_strength", null)
			),
			"familiarity": ValuesScript.finite_or_null(
				territory.get("familiarity", null)
			),
		}
		var territory_places: Variant = territory.get("familiar_places", [])
		var normalized_places: Array = normalize_familiar_places(
			territory_places
		)
		if (
			normalized_places.size() > 0
			and familiar.is_empty()
		):
			result["familiar_places"] = normalized_places
			result["familiar_places_status"] = "observed"
	return result

static func normalize_familiar_places(p_raw: Variant) -> Array:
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
				"position": ValuesScript.position_to_array(
					source.get("position", null)
				),
				"familiarity": ValuesScript.finite_or_null(
					source.get("familiarity", null)
				),
			}
		if not item.is_empty():
			result.append(item)
	return result

static func memory_record_newer_before(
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
