extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const DefinitionsScript = preload(
	"res://src/ui/neural_lab/snapshot/snapshot_definitions.gd"
)
const SchemaScript = preload("res://src/ui/neural_lab/snapshot/snapshot_schema.gd")
const ValuesScript = preload("res://src/ui/neural_lab/snapshot/snapshot_values.gd")

static func capture_evolution(
	p_creature: CreatureStateScript,
	p_trace: Dictionary
) -> Dictionary:
	var result: Dictionary = (SchemaScript.empty()["evolution"] as Dictionary).duplicate(true)
	result["observation_available"] = p_creature.genome != null
	result["generation"] = p_creature.generation

	var genome: GenomeScript = p_creature.genome
	if genome != null:
		for definition: Dictionary in DefinitionsScript.GENOTYPE_DEFINITIONS:
			var trait_id: String = str(definition["id"])
			result["genotype_traits"] = ValuesScript.append_dictionary(
				result["genotype_traits"],
				{
					"id": trait_id,
					"label": str(definition["label"]),
					"value": genome_trait(genome, trait_id),
					"available": true,
				}
			)

		if genome.phenotype != null:
			var phenotype_data: Dictionary = genome.phenotype.to_data()
			for trait_name: String in phenotype_data:
				result["phenotype_traits"] = ValuesScript.append_dictionary(
					result["phenotype_traits"],
					{
						"id": trait_name,
						"label": trait_name.capitalize(),
						"value": ValuesScript.finite_or_null(phenotype_data[trait_name]),
						"available": ValuesScript.is_finite_number(
							phenotype_data[trait_name]
						),
					}
				)

	var evolution_trace: Dictionary = ValuesScript.dictionary_value(
		p_trace.get("evolution", p_trace.get("inheritance", {}))
	)
	var personality_raw: Variant = evolution_trace.get(
		"personality_traits",
		p_trace.get("personality_traits", [])
	)
	var personality_traits: Array = normalize_traits(personality_raw)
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
	if ValuesScript.is_finite_number(swim_raw):
		result["swim_capacity"] = {
			"observation_available": true,
			"status": "observed",
			"value": float(swim_raw),
		}

	var parents_raw: Variant = evolution_trace.get(
		"parents",
		p_trace.get("parents", [])
	)
	var parents: Array = normalize_parents(parents_raw)
	if not parents.is_empty():
		result["parents"] = {
			"observation_available": true,
			"status": "supplied by decision trace",
			"items": parents,
		}
		build_parent_differences(result, parents, genome)
	return result

static func build_parent_differences(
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
		for definition: Dictionary in DefinitionsScript.GENOTYPE_DEFINITIONS:
			var trait_id: String = str(definition["id"])
			if not parent_traits.has(trait_id):
				continue
			var parent_value: Variant = parent_traits[trait_id]
			var current_value: float = genome_trait(p_genome, trait_id)
			if not ValuesScript.is_finite_number(parent_value):
				continue
			trait_differences.append({
				"parent_id": parent_id,
				"trait": trait_id,
				"label": str(definition["label"]),
				"parent_value": float(parent_value),
				"current_value": current_value,
				"difference": current_value - float(parent_value),
			})

		var parent_input: Array = ValuesScript.number_array(
			parent.get("input_weights", [])
		)
		var parent_output: Array = ValuesScript.number_array(
			parent.get("output_weights", [])
		)
		if parent_input.size() == p_genome.input_weights.size():
			weight_differences.append(
				weight_difference_entry(
					parent_id,
					"input_weights",
					parent_input,
					p_genome.input_weights
				)
			)
		if parent_output.size() == p_genome.output_weights.size():
			weight_differences.append(
				weight_difference_entry(
					parent_id,
					"output_weights",
					parent_output,
					p_genome.output_weights
				)
			)
	p_result["parent_differences"] = trait_differences
	p_result["network_weight_differences"] = weight_differences

static func weight_difference_entry(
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

static func normalize_parents(p_raw: Variant) -> Array:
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
		var traits: Dictionary = normalize_trait_dictionary(traits_raw)
		result.append({
			"id": item.get("id", null),
			"generation": ValuesScript.finite_or_null(item.get("generation", null)),
			"traits": traits,
			"input_weights": ValuesScript.number_array(item.get("input_weights", [])),
			"output_weights": ValuesScript.number_array(item.get("output_weights", [])),
		})
	return result

static func normalize_traits(p_raw: Variant) -> Array:
	if p_raw is Array:
		return p_raw.duplicate(true)
	if p_raw is Dictionary:
		var result: Array = []
		for key: Variant in (p_raw as Dictionary):
			result.append({
				"id": str(key),
				"label": str(key).capitalize(),
				"value": ValuesScript.finite_or_null((p_raw as Dictionary)[key]),
				"available": ValuesScript.is_finite_number(
					(p_raw as Dictionary)[key]
				),
			})
		return result
	return []

static func normalize_trait_dictionary(p_raw: Variant) -> Dictionary:
	var result: Dictionary = {}
	if not p_raw is Dictionary:
		return result
	for key: Variant in p_raw as Dictionary:
		var value: Variant = (p_raw as Dictionary)[key]
		if ValuesScript.is_finite_number(value):
			result[str(key)] = float(value)
	return result

static func genome_trait(p_genome: GenomeScript, p_id: String) -> float:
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
