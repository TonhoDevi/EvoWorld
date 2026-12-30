class_name CreatureSaveState
extends RefCounted

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const GenomeScript = preload("res://src/evolution/genome.gd")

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

	return {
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
	}

static func restore_system(p_creatures: Variant, p_data: Dictionary) -> bool:
	if p_creatures == null or p_data.is_empty():
		return false

	p_creatures.next_id = maxi(_variant_int(p_data.get("next_id", 1), 1), 1)
	p_creatures.max_population = maxi(_variant_int(p_data.get("max_population", 180), 180), 1)
	p_creatures._mutation_enabled = bool(p_data.get("mutation_enabled", true))
	p_creatures.birth_count = maxi(_variant_int(p_data.get("birth_count", 0), 0), 0)
	p_creatures.death_count = maxi(_variant_int(p_data.get("death_count", 0), 0), 0)
	p_creatures.food_obtained_total = maxf(float(p_data.get("food_obtained_total", 0.0)), 0.0)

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
	p_creatures.invalidate_sensor_index()
	return true

static func restore(p_creatures: Variant, p_data: Dictionary) -> bool:
	return restore_system(p_creatures, p_data)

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
	return genome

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
