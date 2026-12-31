class_name CreatureSaveState
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")
const ActionStateScript = preload("res://src/creatures/behavior/action_state.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")
const MemoryStoreScript = preload("res://src/creatures/memory/memory_store.gd")
const TerritorySystemScript = preload("res://src/ecology/territory/territory_system.gd")

static func capture_system(p_creatures: Variant) -> Dictionary:
	if p_creatures == null:
		return {}

	var creature_data: Array = []
	for creature in p_creatures.creatures:
		creature_data.append(capture_creature(creature))

	var genetics_data: Dictionary = {}
	if p_creatures._genetics != null:
		genetics_data = {
			"mutation_rate": float(p_creatures._genetics.mutation_rate),
			"mutation_strength": float(p_creatures._genetics.mutation_strength),
			"rng": _capture_rng(p_creatures._genetics._rng),
		}

	return {
		"next_id": int(p_creatures.next_id),
		"max_population": int(p_creatures.max_population),
		"rng": _capture_rng(p_creatures._rng),
		"genetics": genetics_data,
		"mutation_enabled": bool(p_creatures._mutation_enabled),
		"birth_count": int(p_creatures.birth_count),
		"death_count": int(p_creatures.death_count),
		"food_obtained_total": float(p_creatures.food_obtained_total),
		"sensor_cache": p_creatures._sensor_system.capture_state(),
		"territory": p_creatures.capture_territory_state(),
		"lineages": p_creatures.lineages.capture_state(),
		"creatures": creature_data,
	}

static func capture(p_creatures: Variant) -> Dictionary:
	return capture_system(p_creatures)

static func capture_creature(p_creature: Variant) -> Dictionary:
	if p_creature == null:
		return {}

	var hidden_state: Array = []
	for value in p_creature.hidden_state:
		hidden_state.append(float(value))
	var observations: Array = []
	for value in p_creature.observations:
		observations.append(float(value))

	var data: Dictionary = {
		"id": int(p_creature.id),
		"position": [float(p_creature.position.x), float(p_creature.position.y)],
		"energy": float(p_creature.energy),
		"thirst": float(p_creature.thirst),
		"age": float(p_creature.age),
		"hunger": float(p_creature.hunger),
		"tiredness": float(p_creature.tiredness),
		"mood": float(p_creature.mood),
		"anxiety": float(p_creature.anxiety),
		"body_temperature": float(p_creature.body_temperature),
		"shelter": float(p_creature.shelter),
		"disease_remaining": float(p_creature.disease_remaining),
		"immunity_remaining": float(p_creature.immunity_remaining),
		"health": float(p_creature.health),
		"resting": bool(p_creature.resting),
		"navigation_stuck_seconds": float(p_creature.navigation_stuck_seconds),
		"navigation_repath_count": int(p_creature.navigation_repath_count),
		"behavior": _capture_behavior(p_creature),
		"memory": p_creature.memory.to_json_safe_data(),
		"hidden_state": hidden_state,
		"observations": observations,
		"neural_decision": [
			float(p_creature.neural_decision.x),
			float(p_creature.neural_decision.y),
			float(p_creature.neural_decision.z),
			float(p_creature.neural_decision.w),
		],
		"neural_initialized": bool(p_creature.neural_initialized),
		"neural_update_counter": int(p_creature.neural_update_counter),
		"brain_activity": float(p_creature.brain_activity),
		"pregnant": bool(p_creature.pregnant),
		"gestation_remaining": float(p_creature.gestation_remaining),
		"partner_id": int(p_creature.partner_id),
		"generation": int(p_creature.generation),
		"genome": capture_genome(p_creature.genome),
		"reproduction_cooldown": float(p_creature.reproduction_cooldown),
		"wander_angle": float(p_creature.wander_angle),
		"last_movement": [float(p_creature.last_movement.x), float(p_creature.last_movement.y)],
		"food_obtained": float(p_creature.food_obtained),
		"alive": bool(p_creature.alive),
	}
	data.merge(capture_life_state(p_creature))
	return data

static func capture_life_state(p_creature: CreatureStateScript) -> Dictionary:
	return {
		"parent_a_id": p_creature.parent_a_id,
		"parent_b_id": p_creature.parent_b_id,
		"founder_id": p_creature.founder_id,
		"lineage_id": p_creature.lineage_id,
		"branch_id": p_creature.branch_id,
		"birth_step": p_creature.birth_step,
		"ancestry_incomplete": p_creature.ancestry_incomplete,
		"ancestral_distance": p_creature.ancestral_distance,
		"water_obtained": p_creature.water_obtained,
		"movement_energy": p_creature.movement_energy,
		"distance_travelled": p_creature.distance_travelled,
		"offspring_count": p_creature.offspring_count,
	}

static func capture_genome(p_genome: Variant) -> Dictionary:
	if p_genome == null:
		return {}

	return {
		"input_weights": _capture_float_array(p_genome.input_weights),
		"input_biases": _capture_float_array(p_genome.input_biases),
		"output_weights": _capture_float_array(p_genome.output_weights),
		"output_biases": _capture_float_array(p_genome.output_biases),
		"speed": float(p_genome.speed),
		"metabolism": float(p_genome.metabolism),
		"perception": float(p_genome.perception),
		"sex": float(p_genome.sex),
		"lifespan": float(p_genome.lifespan),
		"disease_resistance": float(p_genome.disease_resistance),
		"rest_efficiency": float(p_genome.rest_efficiency),
		"swimming_capacity": float(p_genome.get_swimming_capacity()),
		"phenotype": p_genome.capture_phenotype(),
	}

static func restore_system(
	p_creatures: Variant,
	p_data: Dictionary,
	p_world: Variant = null
) -> bool:
	if p_creatures == null or p_data.is_empty():
		return false

	p_creatures.next_id = maxi(_variant_int(p_data.get("next_id", 1), 1), 1)
	p_creatures.max_population = clampi(
		_variant_int(p_data.get("max_population", 180), 180),
		1,
		TerritorySystemScript.HARD_MAX_OWNERS
	)
	p_creatures._mutation_enabled = bool(p_data.get("mutation_enabled", true))
	p_creatures.birth_count = maxi(_variant_int(p_data.get("birth_count", 0), 0), 0)
	p_creatures.death_count = maxi(_variant_int(p_data.get("death_count", 0), 0), 0)
	p_creatures.food_obtained_total = maxf(float(p_data.get("food_obtained_total", 0.0)), 0.0)
	p_creatures.water_obtained_total = 0.0

	var genetics_data: Dictionary = p_data.get("genetics", {})
	if p_creatures._genetics != null:
		p_creatures._genetics.mutation_rate = clampf(
			float(genetics_data.get("mutation_rate", p_creatures._genetics.mutation_rate)),
			0.0,
			1.0
		)
		p_creatures._genetics.mutation_strength = maxf(
			float(genetics_data.get("mutation_strength", p_creatures._genetics.mutation_strength)),
			0.0
		)
		_restore_rng(p_creatures._genetics._rng, genetics_data.get("rng", {}))

	p_creatures.creatures.clear()
	var creature_data: Array = p_data.get("creatures", [])
	for raw_creature in creature_data:
		if typeof(raw_creature) != TYPE_DICTIONARY:
			return false
		var creature: CreatureStateScript = restore_creature(raw_creature)
		if creature == null:
			return false
		p_creatures.creatures.append(creature)

	_restore_rng(p_creatures._rng, p_data.get("rng", {}))
	p_creatures._creature_buckets_current = false
	p_creatures._bucket_population_count = 0
	p_creatures._dead_count_pending = -1
	p_creatures.configure_for_world(p_world)
	p_creatures.invalidate_navigation_index()
	var territory_data: Dictionary = p_data.get("territory", {})
	if (
		not p_creatures.restore_territory_state(
			p_world,
			territory_data
		)
	):
		return false
	var sensor_cache: Dictionary = p_data.get("sensor_cache", {})
	if p_world == null or not p_creatures._sensor_system.restore_state(p_world, sensor_cache):
		p_creatures.invalidate_sensor_index()
	return p_creatures.lineages.restore_state(p_data["lineages"], p_creatures.creatures)

static func restore(
	p_creatures: Variant,
	p_data: Dictionary,
	p_world: Variant = null
) -> bool:
	return restore_system(p_creatures, p_data, p_world)

static func restore_creature(p_data: Dictionary) -> CreatureStateScript:
	var genome: GenomeScript = restore_genome(p_data.get("genome", {}))
	if genome == null:
		return null

	var position_data: Array = p_data.get("position", [0.5, 0.5])
	if position_data.size() != 2:
		return null
	var position: Vector2 = Vector2(float(position_data[0]), float(position_data[1]))
	var creature: CreatureStateScript = CreatureStateScript.new(
		_variant_int(p_data.get("id", 0), 0),
		position,
		genome,
		_variant_int(p_data.get("generation", 0), 0)
	)

	creature.position = position
	creature.energy = float(p_data.get("energy", 100.0))
	creature.thirst = float(p_data.get("thirst", 0.0))
	creature.age = float(p_data.get("age", 0.0))
	creature.hunger = float(p_data.get("hunger", 0.0))
	creature.tiredness = float(p_data.get("tiredness", 0.0))
	creature.mood = float(p_data.get("mood", 0.75))
	creature.anxiety = float(p_data.get("anxiety", 0.10))
	creature.body_temperature = float(p_data.get("body_temperature", 22.0))
	creature.shelter = float(p_data.get("shelter", 0.0))
	creature.disease_remaining = float(p_data.get("disease_remaining", 0.0))
	creature.immunity_remaining = float(p_data.get("immunity_remaining", 0.0))
	creature.health = float(p_data.get("health", 1.0))
	creature.resting = bool(p_data.get("resting", false))
	creature.navigation_stuck_seconds = clampf(
		float(p_data.get("navigation_stuck_seconds", 0.0)),
		0.0,
		60.0
	)
	creature.navigation_repath_count = maxi(
		_variant_int(p_data.get("navigation_repath_count", 0), 0),
		0
	)
	_restore_behavior(creature, p_data.get("behavior", {}))
	var restored_memory: MemoryStoreScript = MemoryStoreScript.from_dictionary(
		p_data.get("memory", {})
	)
	if restored_memory == null:
		return null
	creature.memory = restored_memory

	var hidden_data: Array = p_data.get("hidden_state", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	creature.hidden_state.resize(6)
	for i in range(6):
		creature.hidden_state[i] = float(hidden_data[i]) if i < hidden_data.size() else 0.0

	creature.brain_activity = float(p_data.get("brain_activity", 0.0))
	var observation_data: Array = p_data.get("observations", [])
	creature.observations.resize(16)
	for i in range(16):
		creature.observations[i] = float(observation_data[i]) if i < observation_data.size() else 0.0
	var decision_data: Array = p_data.get("neural_decision", [])
	creature.neural_decision = (
		Vector4(
			float(decision_data[0]),
			float(decision_data[1]),
			float(decision_data[2]),
			float(decision_data[3])
		)
		if decision_data.size() >= 4
		else Vector4.ZERO
	)
	creature.neural_initialized = bool(p_data.get("neural_initialized", false))
	creature.neural_update_counter = maxi(
		_variant_int(p_data.get("neural_update_counter", 0), 0),
		0
	)
	creature.pregnant = bool(p_data.get("pregnant", false))
	creature.gestation_remaining = float(p_data.get("gestation_remaining", 0.0))
	creature.partner_id = _variant_int(p_data.get("partner_id", -1), -1)
	creature.parent_a_id = int(p_data["parent_a_id"])
	creature.parent_b_id = int(p_data["parent_b_id"])
	creature.founder_id = int(p_data["founder_id"])
	creature.lineage_id = int(p_data["lineage_id"])
	creature.branch_id = int(p_data["branch_id"])
	creature.birth_step = int(p_data["birth_step"])
	creature.ancestry_incomplete = bool(p_data["ancestry_incomplete"])
	creature.ancestral_distance = float(p_data["ancestral_distance"])
	creature.water_obtained = float(p_data["water_obtained"])
	creature.movement_energy = float(p_data["movement_energy"])
	creature.distance_travelled = float(p_data["distance_travelled"])
	creature.offspring_count = int(p_data["offspring_count"])
	creature.reproduction_cooldown = float(p_data.get("reproduction_cooldown", 0.0))
	creature.wander_angle = float(p_data.get("wander_angle", 0.0))

	var movement_data: Array = p_data.get("last_movement", [0.0, 0.0])
	if movement_data.size() == 2:
		creature.last_movement = Vector2(float(movement_data[0]), float(movement_data[1]))
	creature.food_obtained = float(p_data.get("food_obtained", 0.0))
	creature.alive = bool(p_data.get("alive", true))
	return creature

static func restore_genome(p_data: Dictionary) -> GenomeScript:
	if p_data.is_empty():
		return null

	var genome: GenomeScript = GenomeScript.new(null, false)
	genome.input_weights = _packed_float_array(p_data.get("input_weights", []), GenomeScript.INPUT_COUNT * GenomeScript.HIDDEN_COUNT)
	genome.input_biases = _packed_float_array(p_data.get("input_biases", []), GenomeScript.HIDDEN_COUNT)
	genome.output_weights = _packed_float_array(p_data.get("output_weights", []), GenomeScript.HIDDEN_COUNT * GenomeScript.OUTPUT_COUNT)
	genome.output_biases = _packed_float_array(p_data.get("output_biases", []), GenomeScript.OUTPUT_COUNT)
	genome.speed = float(p_data.get("speed", 1.0))
	genome.metabolism = float(p_data.get("metabolism", 0.9))
	genome.perception = float(p_data.get("perception", 1.0))
	genome.sex = float(p_data.get("sex", 1.0))
	genome.lifespan = float(p_data.get("lifespan", 70.0))
	genome.disease_resistance = float(p_data.get("disease_resistance", 1.0))
	genome.rest_efficiency = float(p_data.get("rest_efficiency", 1.0))
	genome.swimming_capacity = float(p_data.get("swimming_capacity", 0.0))
	genome.apply_phenotype(p_data.get("phenotype", {}))
	return genome

static func _capture_behavior(p_creature: Variant) -> Dictionary:
	var state: ActionStateScript = p_creature.behavior_state
	if state == null:
		state = ActionStateScript.new()
	var target_available: bool = bool(p_creature.behavior_target_available)
	var target_position: Vector2 = (
		p_creature.behavior_target_position
		if target_available
		else Vector2.ZERO
	)
	return {
		"goal_id": int(state.goal_id),
		"action_id": int(state.action_id),
		"goal_score": float(state.goal_score),
		"goal_elapsed": float(state.goal_elapsed),
		"action_elapsed": float(state.action_elapsed),
		"goal_commit_remaining": float(state.goal_commit_remaining),
		"action_commit_remaining": float(state.action_commit_remaining),
		"transition_count": int(state.transition_count),
		"last_selection_reason_id": int(state.last_selection_reason_id),
		"last_transition_reason_id": int(state.last_transition_reason_id),
		"last_event_id": int(state.last_event_id),
		"reevaluation_remaining": float(p_creature.behavior_reevaluation_remaining),
		"reevaluation_count": int(p_creature.behavior_reevaluation_count),
		"attention_creature_id": int(p_creature.attention_creature_id),
		"attention_remaining": maxf(float(p_creature.attention_remaining), 0.0),
		"attention_cooldown": maxf(float(p_creature.attention_cooldown), 0.0),
		"target_available": target_available,
		"target_goal_id": int(p_creature.behavior_target_goal),
		"target_position": [float(target_position.x), float(target_position.y)],
		"target_creature_id": int(p_creature.behavior_target_creature_id),
		"target_is_memory": bool(p_creature.behavior_target_is_memory),
		"target_memory_id": int(p_creature.behavior_target_memory_id),
		"target_source": (
			"memory"
			if target_available and p_creature.behavior_target_is_memory
			else "direct"
			if target_available
			else "none"
		),
	}

static func _restore_behavior(
	p_creature: CreatureStateScript,
	p_data: Dictionary
) -> void:
	var state: ActionStateScript = ActionStateScript.new()
	state.goal_id = int(p_data.get("goal_id", BehaviorTypesScript.GoalId.NONE))
	state.action_id = int(p_data.get("action_id", BehaviorTypesScript.ActionId.IDLE))
	state.goal_score = clampf(float(p_data.get("goal_score", 0.0)), 0.0, 1.0)
	state.goal_elapsed = maxf(float(p_data.get("goal_elapsed", 0.0)), 0.0)
	state.action_elapsed = maxf(float(p_data.get("action_elapsed", 0.0)), 0.0)
	state.goal_commit_remaining = maxf(
		float(p_data.get("goal_commit_remaining", 0.0)),
		0.0
	)
	state.action_commit_remaining = maxf(
		float(p_data.get("action_commit_remaining", 0.0)),
		0.0
	)
	state.transition_count = maxi(_variant_int(p_data.get("transition_count", 0), 0), 0)
	state.last_selection_reason_id = int(
		p_data.get("last_selection_reason_id", BehaviorTypesScript.SelectionReasonId.NONE)
	)
	state.last_transition_reason_id = int(
		p_data.get("last_transition_reason_id", BehaviorTypesScript.TransitionReasonId.NONE)
	)
	state.last_event_id = int(
		p_data.get("last_event_id", BehaviorTypesScript.ActionEventId.NONE)
	)
	p_creature.behavior_state = state
	p_creature.current_goal = state.goal_id
	p_creature.current_action = state.action_id
	p_creature.behavior_reevaluation_remaining = clampf(
		float(p_data.get("reevaluation_remaining", 0.0)),
		0.0,
		6.0
	)
	p_creature.behavior_reevaluation_count = maxi(
		_variant_int(p_data.get("reevaluation_count", 0), 0),
		0
	)
	p_creature.attention_creature_id = _variant_int(
		p_data.get("attention_creature_id", -1),
		-1
	)
	p_creature.attention_remaining = maxf(
		float(p_data.get("attention_remaining", 0.0)),
		0.0
	)
	p_creature.attention_cooldown = maxf(
		float(p_data.get("attention_cooldown", 0.0)),
		0.0
	)
	p_creature.behavior_target_available = bool(p_data.get("target_available", false))
	p_creature.behavior_target_goal = int(
		p_data.get("target_goal_id", BehaviorTypesScript.GoalId.NONE)
	)
	var target_position: Array = p_data.get("target_position", [0.0, 0.0])
	p_creature.behavior_target_position = (
		Vector2(float(target_position[0]), float(target_position[1]))
		if p_creature.behavior_target_available and target_position.size() == 2
		else Vector2(-INF, -INF)
	)
	p_creature.behavior_target_creature_id = _variant_int(
		p_data.get("target_creature_id", -1),
		-1
	)
	p_creature.behavior_target_is_memory = bool(
		p_data.get("target_is_memory", false)
	)
	p_creature.behavior_target_memory_id = maxi(
		_variant_int(p_data.get("target_memory_id", 0), 0),
		0
	)
	p_creature.behavior_target_source = StringName(
		str(p_data.get("target_source", "none"))
	)

static func _capture_float_array(p_values: Variant) -> Array:
	var result: Array = []
	for value in p_values:
		result.append(float(value))
	return result

static func _packed_float_array(p_values: Array, p_expected_size: int) -> PackedFloat32Array:
	var result: PackedFloat32Array = PackedFloat32Array()
	result.resize(p_expected_size)
	result.fill(0.0)
	for i in range(mini(p_values.size(), p_expected_size)):
		result[i] = float(p_values[i])
	return result

static func _capture_rng(p_rng: Variant) -> Dictionary:
	var seed_text: String = "0"
	var state_text: String = "0"
	if p_rng != null:
		var seed_value: Variant = p_rng.get("seed")
		if seed_value != null:
			seed_text = str(seed_value)
		var state_value: Variant = p_rng.get("state")
		if state_value != null:
			state_text = str(state_value)
	return {
		"seed": seed_text,
		"state": state_text,
	}

static func _restore_rng(p_rng: Variant, p_data: Dictionary) -> void:
	if p_rng == null:
		return
	p_rng.set("seed", _variant_int(p_data.get("seed", 0), 0))
	p_rng.set("state", _variant_int(p_data.get("state", 0), 0))

static func _variant_int(p_value: Variant, p_default: int) -> int:
	match typeof(p_value):
		TYPE_INT:
			return int(p_value)
		TYPE_FLOAT:
			return int(p_value)
		TYPE_STRING:
			var text: String = str(p_value)
			if text.is_valid_int():
				return int(text)
	return p_default
