extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")
const NeuralLabSnapshotScript = preload(
	"res://src/ui/neural_lab/neural_lab_snapshot.gd"
)

static func build_snapshot() -> Dictionary:
	return NeuralLabSnapshotScript.from_creature(
		build_creature(),
		build_trace()
	)

static func build_creature() -> CreatureStateScript:
	var genome: GenomeScript = GenomeScript.new(null, false)
	for input_index in range(GenomeScript.INPUT_COUNT):
		for hidden_index in range(GenomeScript.HIDDEN_COUNT):
			var weight_index: int = (
				input_index * GenomeScript.HIDDEN_COUNT + hidden_index
			)
			var sign: float = -1.0 if (input_index + hidden_index) % 3 == 0 else 1.0
			genome.input_weights[weight_index] = sign * (
				0.08
				+ 0.035 * float((input_index + hidden_index * 2) % 9)
			)
	for hidden_index in range(GenomeScript.HIDDEN_COUNT):
		genome.input_biases[hidden_index] = (
			-0.12 + 0.04 * float(hidden_index)
		)
		for output_index in range(GenomeScript.OUTPUT_COUNT):
			var weight_index: int = (
				hidden_index * GenomeScript.OUTPUT_COUNT + output_index
			)
			var sign: float = (
				-1.0
				if (hidden_index * 2 + output_index) % 4 == 0
				else 1.0
			)
			genome.output_weights[weight_index] = sign * (
				0.18 + 0.07 * float((hidden_index + output_index) % 4)
			)
	for output_index in range(GenomeScript.OUTPUT_COUNT):
		genome.output_biases[output_index] = (
			-0.09 + 0.06 * float(output_index)
		)
	genome.speed = 1.13
	genome.metabolism = 0.91
	genome.perception = 1.21
	genome.lifespan = 82.0
	genome.disease_resistance = 1.18
	genome.rest_efficiency = 1.07
	genome.phenotype.body_size = 1.08
	genome.phenotype.hue = 0.34
	genome.phenotype.markings = 0.62
	genome.phenotype.leg_ratio = 1.12
	genome.phenotype.tail = 0.46
	genome.phenotype.ear = 0.71
	genome.phenotype.horn = 0.12
	genome.phenotype.coat = 0.58
	genome.phenotype.skull = 0.44
	genome.phenotype.thermal_adaptation = -0.18
	genome.phenotype.fat_reserve = 0.41

	var creature: CreatureStateScript = CreatureStateScript.new(
		73,
		Vector2(11.5, 8.25),
		genome,
		4
	)
	creature.energy = 61.0
	creature.hunger = 28.0
	creature.thirst = 82.0
	creature.tiredness = 36.0
	creature.mood = 0.64
	creature.anxiety = 0.22
	creature.disease_remaining = 8.0
	creature.age = 30.75
	creature.shelter = 0.35
	creature.partner_id = -1
	creature.observations = PackedFloat32Array([
		0.61,
		0.28,
		0.82,
		0.36,
		0.64,
		0.22,
		8.0 / 60.0,
		30.75 / 82.0,
		0.58,
		0.31,
		0.74,
		0.72,
		0.18,
		0.66,
		0.35,
		0.0,
	])
	creature.hidden_state = PackedFloat32Array([
		0.46,
		-0.28,
		0.72,
		0.19,
		-0.53,
		0.33,
	])
	creature.neural_decision = Vector4(-0.31, 0.74, 0.63, 0.44)
	creature.neural_initialized = true
	creature.current_goal = BehaviorTypesScript.GoalId.SEEK_WATER
	creature.current_action = BehaviorTypesScript.ActionId.TRAVEL
	creature.behavior_state.start_goal(
		BehaviorTypesScript.GoalId.SEEK_WATER,
		0.82,
		BehaviorTypesScript.ActionId.TRAVEL,
		1.80,
		0.60,
		BehaviorTypesScript.TransitionReasonId.GOAL_SELECTED
	)
	creature.behavior_state.last_selection_reason_id = (
		BehaviorTypesScript.SelectionReasonId.HYSTERESIS
	)

	var water_id: int = creature.memory_store.remember(
		MemoryTypesScript.MemoryKind.WATER,
		Vector2(18.5, 9.5),
		null,
		0.68,
		0.61,
		0.72,
		0.92
	)
	var water_record = creature.memory_store.get_record(water_id)
	water_record.successes = 2
	water_record.failures = 1
	water_record.last_updated_time = 18.0
	creature.behavior_target_available = true
	creature.behavior_target_goal = BehaviorTypesScript.GoalId.SEEK_WATER
	creature.behavior_target_position = Vector2(18.5, 9.5)
	creature.behavior_target_is_memory = true
	creature.behavior_target_memory_id = water_id
	creature.behavior_target_source = &"memory"

	var food_id: int = creature.memory_store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(7.5, 4.5),
		null,
		0.54,
		0.49,
		0.58,
		0.84
	)
	var food_record = creature.memory_store.get_record(food_id)
	food_record.successes = 1
	food_record.failures = 0
	food_record.last_updated_time = 7.0
	return creature

static func build_trace() -> Dictionary:
	var genome: GenomeScript = GenomeScript.new(null, false)
	genome.input_weights.fill(0.0)
	genome.output_weights.fill(0.0)
	var input_parent: Array = []
	var output_parent: Array = []
	for value in genome.input_weights:
		input_parent.append(value)
	for value in genome.output_weights:
		output_parent.append(value)

	return {
		"decision": {
			"goal": "SEEK_WATER",
			"action": "TRAVEL",
			"selected_score": 0.82,
			"selection_reason": "hysteresis",
			"reason": "thirst",
			"top_scores": [
				{"goal": "SEEK_WATER", "score": 0.82, "reason": "thirst", "selected": true},
				{"goal": "SEEK_FOOD", "score": 0.61, "reason": "hunger"},
				{"goal": "REST", "score": 0.43, "reason": "fatigue"},
				{"goal": "EXPLORE", "score": 0.18, "reason": "curiosity"},
			],
			"hysteresis": {
				"active": true,
				"bonus": 0.05,
			},
			"commitment": {
				"goal_remaining": 1.80,
				"action_remaining": 0.60,
			},
			"target": {
				"active": true,
				"label": "remembered freshwater shore",
				"position": Vector2(18.5, 9.5),
				"source": "memory",
				"memory_id": 1,
				"is_memory": true,
				"reason": "memory confidence and usefulness support this target",
			},
			"path": {
				"status": "routable to shore",
				"reason": "targets shore",
				"obstacle_source": "coast boundary",
			},
		},
		"memory": {
			"recent_habits": [
				"returns to the western basin after long dry spells",
				"rests after reaching forest shelter",
			],
		},
		"familiar_places": [
			{
				"label": "western basin",
				"position": Vector2(18.5, 9.5),
				"familiarity": 0.76,
			},
			{
				"label": "home forest",
				"position": Vector2(9.5, 7.5),
				"familiarity": 0.63,
			},
		],
		"territory": {
			"status": "observed",
			"anchor": Vector2(9.5, 7.5),
			"radius": 7.5,
			"confidence": 0.64,
			"claim_strength": 0.58,
			"familiarity": 0.71,
		},
		"parents": [
			{
				"id": 24,
				"generation": 3,
				"traits": {
					"speed": 1.05,
					"metabolism": 0.96,
					"perception": 1.10,
					"lifespan": 79.0,
					"disease_resistance": 1.08,
					"rest_efficiency": 1.02,
				},
				"input_weights": input_parent,
				"output_weights": output_parent,
			},
		],
	}
