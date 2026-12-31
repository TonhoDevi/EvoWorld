extends RefCounted

const DefinitionsScript = preload(
	"res://src/ui/neural_lab/snapshot/snapshot_definitions.gd"
)
const NetworkScript = preload("res://src/ui/neural_lab/snapshot/snapshot_network.gd")

static func empty() -> Dictionary:
	var no_observation: String = DefinitionsScript.NO_OBSERVATION
	var not_implemented: String = DefinitionsScript.NOT_IMPLEMENTED
	return {
		"schema": DefinitionsScript.SCHEMA,
		"schema_version": DefinitionsScript.SCHEMA_VERSION,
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
			"goal": {"available": false, "name": no_observation},
			"action": {"available": false, "name": no_observation},
			"selected_score": {"available": false, "value": null},
			"selection_reason": {"available": false, "name": no_observation},
			"decision_reason": {"available": false, "name": no_observation},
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
				"label": no_observation,
				"position": null,
				"source": no_observation,
				"reason": no_observation,
				"creature_id": null,
				"memory_id": null,
				"is_memory": false,
			},
			"path": {
				"observation_available": false,
				"status": no_observation,
				"reason": no_observation,
				"obstacle_source": no_observation,
			},
		},
		"sensors": NetworkScript.normalize_sensors([]),
		"network": NetworkScript.empty_network(),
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
			"recent_habits_status": not_implemented,
			"familiar_places": [],
			"familiar_places_status": no_observation,
			"territory": {
				"observation_available": false,
				"status": no_observation,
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
				"status": not_implemented,
				"traits": [],
			},
			"swim_capacity": {
				"observation_available": false,
				"status": not_implemented,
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
