class_name NeuralLabSnapshot
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const DefinitionsScript = preload(
	"res://src/ui/neural_lab/snapshot/snapshot_definitions.gd"
)
const ValuesScript = preload("res://src/ui/neural_lab/snapshot/snapshot_values.gd")
const SchemaScript = preload("res://src/ui/neural_lab/snapshot/snapshot_schema.gd")
const NetworkScript = preload("res://src/ui/neural_lab/snapshot/snapshot_network.gd")
const DecisionScript = preload("res://src/ui/neural_lab/snapshot/snapshot_decision.gd")
const MemoryScript = preload("res://src/ui/neural_lab/snapshot/snapshot_memory.gd")
const EvolutionScript = preload("res://src/ui/neural_lab/snapshot/snapshot_evolution.gd")
const SummaryScript = preload("res://src/ui/neural_lab/snapshot/snapshot_summary.gd")

const SCHEMA: String = DefinitionsScript.SCHEMA
const SCHEMA_VERSION: int = DefinitionsScript.SCHEMA_VERSION
const NO_OBSERVATION: String = DefinitionsScript.NO_OBSERVATION
const NOT_IMPLEMENTED: String = DefinitionsScript.NOT_IMPLEMENTED
const SENSOR_DEFINITIONS: Array[Dictionary] = DefinitionsScript.SENSOR_DEFINITIONS
const OUTPUT_DEFINITIONS: Array[Dictionary] = DefinitionsScript.OUTPUT_DEFINITIONS
const GENOTYPE_DEFINITIONS: Array[Dictionary] = DefinitionsScript.GENOTYPE_DEFINITIONS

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
		"age": ValuesScript.finite_or_null(p_creature.age),
	}
	snapshot["decision"] = DecisionScript.capture_decision(
		p_creature,
		p_decision_trace
	)
	snapshot["sensors"] = NetworkScript.capture_sensors(p_creature)
	snapshot["network"] = NetworkScript.capture_network(p_creature)
	snapshot["memory"] = MemoryScript.capture_memory(p_creature, p_decision_trace)
	snapshot["evolution"] = EvolutionScript.capture_evolution(
		p_creature,
		p_decision_trace
	)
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

	normalized["sensors"] = NetworkScript.normalize_sensors(
		normalized.get("sensors", [])
	)
	normalized["network"] = NetworkScript.normalize_network(
		normalized.get("network", {}) as Dictionary
	)
	normalized["summary"] = build_summary(normalized)
	return normalized

static func empty() -> Dictionary:
	return SchemaScript.empty()

static func build_summary(p_snapshot: Dictionary) -> String:
	return SummaryScript.build_summary(p_snapshot)

static func get_sensor_definitions() -> Array[Dictionary]:
	return SENSOR_DEFINITIONS.duplicate(true)

static func get_output_definitions() -> Array[Dictionary]:
	return OUTPUT_DEFINITIONS.duplicate(true)

static func format_number(p_value: Variant, p_decimals: int = 2) -> String:
	return ValuesScript.format_number(p_value, p_decimals)
