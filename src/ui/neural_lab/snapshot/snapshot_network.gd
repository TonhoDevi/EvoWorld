extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const DefinitionsScript = preload(
	"res://src/ui/neural_lab/snapshot/snapshot_definitions.gd"
)
const ValuesScript = preload("res://src/ui/neural_lab/snapshot/snapshot_values.gd")

static func normalize_sensors(p_raw: Variant) -> Array:
	var raw: Array = p_raw as Array if p_raw is Array else []
	return normalize_entries(raw, DefinitionsScript.SENSOR_DEFINITIONS)

static func normalize_outputs(p_raw: Variant) -> Array:
	var raw: Array = p_raw as Array if p_raw is Array else []
	return normalize_entries(raw, DefinitionsScript.OUTPUT_DEFINITIONS)

static func normalize_entries(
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
		elif ValuesScript.is_finite_number(raw_item):
			item["value"] = float(raw_item)
			item["available"] = true
		if not item.has("value"):
			item["value"] = null
		if not item.has("available"):
			item["available"] = false
		if not ValuesScript.is_finite_number(item.get("value", null)):
			item["value"] = null
			item["available"] = false
		normalized.append(item)
	return normalized

static func empty_network() -> Dictionary:
	return {
		"initialized": false,
		"architecture": [16, 6, 4],
		"weights_available": false,
		"input_weights": ValuesScript.null_array(16 * 6),
		"input_biases": ValuesScript.null_array(6),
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
		"output_weights": ValuesScript.null_array(6 * 4),
		"output_biases": ValuesScript.null_array(4),
		"outputs": normalize_outputs([]),
	}

static func normalize_network(p_raw: Dictionary) -> Dictionary:
	var result: Dictionary = empty_network()
	for key: String in p_raw:
		if key != "hidden" and key != "outputs":
			result[key] = p_raw[key]
	result["architecture"] = [16, 6, 4]
	result["input_weights"] = ValuesScript.normalize_numeric_array(
		result.get("input_weights", []),
		16 * 6
	)
	result["input_biases"] = ValuesScript.normalize_numeric_array(
		result.get("input_biases", []),
		6
	)
	result["output_weights"] = ValuesScript.normalize_numeric_array(
		result.get("output_weights", []),
		6 * 4
	)
	result["output_biases"] = ValuesScript.normalize_numeric_array(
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
			if ValuesScript.is_finite_number(value):
				item["value"] = float(value)
				item["available"] = bool(supplied.get("available", true))
		hidden.append(item)
	result["hidden"] = hidden
	result["outputs"] = normalize_outputs(p_raw.get("outputs", []))
	return result

static func capture_sensors(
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
			value = ValuesScript.finite_or_null(p_creature.observations[index])
			available = ValuesScript.is_finite_number(value)
		values.append({
			"value": value,
			"available": available,
		})
	return normalize_sensors(values)

static func capture_network(p_creature: CreatureStateScript) -> Dictionary:
	var result: Dictionary = empty_network()
	result["initialized"] = p_creature.neural_initialized
	var genome: GenomeScript = p_creature.genome
	if genome == null:
		return result

	result["weights_available"] = true
	result["input_weights"] = ValuesScript.copy_float_array(
		genome.input_weights,
		GenomeScript.INPUT_COUNT * GenomeScript.HIDDEN_COUNT
	)
	result["input_biases"] = ValuesScript.copy_float_array(
		genome.input_biases,
		GenomeScript.HIDDEN_COUNT
	)
	result["output_weights"] = ValuesScript.copy_float_array(
		genome.output_weights,
		GenomeScript.HIDDEN_COUNT * GenomeScript.OUTPUT_COUNT
	)
	result["output_biases"] = ValuesScript.copy_float_array(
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
			value = ValuesScript.finite_or_null(p_creature.hidden_state[index])
			available = ValuesScript.is_finite_number(value)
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
	result["outputs"] = normalize_outputs(output_values)
	if not p_creature.neural_initialized:
		for output: Dictionary in result["outputs"]:
			output["value"] = null
			output["available"] = false
	return result
