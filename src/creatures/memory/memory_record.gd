class_name MemoryRecord
extends RefCounted

const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")

const MAX_OUTCOME_COUNT: int = 1_000_000_000

var slot: int = -1
var is_active: bool = false
var record_id: int = 0
var kind: int = MemoryTypesScript.MemoryKind.FOOD
var position: Vector2 = Vector2.ZERO
var has_creature_id: bool = false
var creature_id: int = 0
var confidence: float = 0.0
var strength: float = 0.0
var usefulness: float = 0.0
var safety: float = 1.0
var successes: int = 0
var failures: int = 0
var age: float = 0.0
var last_updated_time: float = 0.0

func _init(p_slot: int = -1) -> void:
	slot = p_slot

func activate(
	p_record_id: int,
	p_kind: int,
	p_position: Vector2,
	p_has_creature_id: bool,
	p_creature_id: int,
	p_confidence: float,
	p_strength: float,
	p_usefulness: float,
	p_safety: float,
	p_simulation_time: float
) -> void:
	is_active = true
	record_id = p_record_id
	kind = p_kind
	position = p_position
	has_creature_id = p_has_creature_id
	creature_id = p_creature_id if p_has_creature_id else 0
	confidence = MemoryTypesScript.clamp_unit(p_confidence)
	strength = MemoryTypesScript.clamp_unit(p_strength)
	usefulness = MemoryTypesScript.clamp_unit(p_usefulness)
	safety = MemoryTypesScript.clamp_unit(p_safety)
	successes = 0
	failures = 0
	age = 0.0
	last_updated_time = MemoryTypesScript.finite_non_negative(p_simulation_time)

func merge_observation(
	p_position: Vector2,
	p_has_creature_id: bool,
	p_creature_id: int,
	p_confidence: float,
	p_strength: float,
	p_usefulness: float,
	p_safety: float,
	p_simulation_time: float
) -> void:
	position = p_position
	if p_has_creature_id:
		has_creature_id = true
		creature_id = p_creature_id
	confidence = maxf(confidence, MemoryTypesScript.clamp_unit(p_confidence))
	strength = maxf(strength, MemoryTypesScript.clamp_unit(p_strength))
	usefulness = maxf(usefulness, MemoryTypesScript.clamp_unit(p_usefulness))
	safety = minf(safety, MemoryTypesScript.clamp_unit(p_safety))
	age = 0.0
	last_updated_time = MemoryTypesScript.finite_non_negative(p_simulation_time)

func clear() -> void:
	is_active = false
	record_id = 0
	kind = MemoryTypesScript.MemoryKind.FOOD
	position = Vector2.ZERO
	has_creature_id = false
	creature_id = 0
	confidence = 0.0
	strength = 0.0
	usefulness = 0.0
	safety = 1.0
	successes = 0
	failures = 0
	age = 0.0
	last_updated_time = 0.0

func apply_success(
	p_confidence_gain: float,
	p_strength_gain: float,
	p_usefulness_gain: float,
	p_simulation_time: float
) -> void:
	successes = mini(successes + 1, MAX_OUTCOME_COUNT)
	confidence = MemoryTypesScript.clamp_unit(confidence + p_confidence_gain)
	strength = MemoryTypesScript.clamp_unit(strength + p_strength_gain)
	usefulness = MemoryTypesScript.clamp_unit(usefulness + p_usefulness_gain)
	age = 0.0
	last_updated_time = MemoryTypesScript.finite_non_negative(p_simulation_time)

func apply_failure(
	p_usefulness_loss: float,
	p_simulation_time: float
) -> void:
	failures = mini(failures + 1, MAX_OUTCOME_COUNT)
	usefulness = MemoryTypesScript.clamp_unit(usefulness - p_usefulness_loss)
	age = 0.0
	last_updated_time = MemoryTypesScript.finite_non_negative(p_simulation_time)

func apply_danger(
	p_safety_penalty: float,
	p_simulation_time: float
) -> void:
	safety = MemoryTypesScript.clamp_unit(safety - p_safety_penalty)
	age = 0.0
	last_updated_time = MemoryTypesScript.finite_non_negative(p_simulation_time)

func decay(
	p_delta: float,
	p_confidence_rate: float,
	p_strength_rate: float,
	p_usefulness_rate: float
) -> void:
	age = MemoryTypesScript.finite_non_negative(age + p_delta)
	confidence = MemoryTypesScript.clamp_unit(
		confidence - maxf(p_confidence_rate, 0.0) * p_delta
	)
	strength = MemoryTypesScript.clamp_unit(
		strength - maxf(p_strength_rate, 0.0) * p_delta
	)
	usefulness = MemoryTypesScript.clamp_unit(
		usefulness - maxf(p_usefulness_rate, 0.0) * p_delta
	)

func eviction_value() -> float:
	return (
		confidence * 0.45
		+ usefulness * 0.45
		+ strength * 0.10
	)

func to_dictionary() -> Dictionary:
	return {
		"slot": slot,
		"record_id": record_id,
		"kind": kind,
		"position": [position.x, position.y],
		"has_creature_id": has_creature_id,
		"creature_id": creature_id,
		"confidence": confidence,
		"strength": strength,
		"usefulness": usefulness,
		"safety": safety,
		"successes": successes,
		"failures": failures,
		"age": age,
		"last_updated_time": last_updated_time,
	}

func load_dictionary(p_data: Dictionary, p_slot: int) -> bool:
	var loaded_kind: int = _read_integer(p_data.get("kind", -1), -1)
	var loaded_id: int = _read_integer(p_data.get("record_id", 0), 0)
	var loaded_slot: int = _read_integer(p_data.get("slot", p_slot), -1)
	if (
		not MemoryTypesScript.is_valid_kind(loaded_kind)
		or loaded_id <= 0
		or loaded_slot != p_slot
	):
		return false

	var loaded_position: Variant = p_data.get("position", null)
	if not loaded_position is Array:
		return false
	var coordinates: Array = loaded_position
	if coordinates.size() != 2:
		return false
	if not _is_number(coordinates[0]) or not _is_number(coordinates[1]):
		return false
	var world_position := Vector2(
		float(coordinates[0]),
		float(coordinates[1])
	)
	if not MemoryTypesScript.is_valid_position(world_position):
		return false

	var target_id_flag: Variant = p_data.get("has_creature_id", false)
	if not target_id_flag is bool:
		return false
	var has_target_id: bool = target_id_flag
	var target_id: int = _read_integer(p_data.get("creature_id", 0), -1)
	if has_target_id and target_id < 0:
		return false
	if not has_target_id:
		target_id = 0

	var loaded_confidence: float = _read_float(p_data.get("confidence"), 0.0)
	var loaded_strength: float = _read_float(p_data.get("strength"), 0.0)
	var loaded_usefulness: float = _read_float(p_data.get("usefulness"), 0.0)
	var loaded_safety: float = _read_float(p_data.get("safety"), 1.0)
	var loaded_age: float = _read_float(p_data.get("age"), -1.0)
	var loaded_updated: float = _read_float(p_data.get("last_updated_time"), -1.0)
	if loaded_age < 0.0 or loaded_updated < 0.0:
		return false

	is_active = true
	slot = p_slot
	record_id = loaded_id
	kind = loaded_kind
	position = world_position
	has_creature_id = has_target_id
	creature_id = target_id
	confidence = MemoryTypesScript.clamp_unit(loaded_confidence)
	strength = MemoryTypesScript.clamp_unit(loaded_strength)
	usefulness = MemoryTypesScript.clamp_unit(loaded_usefulness)
	safety = MemoryTypesScript.clamp_unit(loaded_safety)
	successes = _bounded_counter(p_data.get("successes", 0))
	failures = _bounded_counter(p_data.get("failures", 0))
	age = loaded_age
	last_updated_time = loaded_updated
	return true

func _bounded_counter(p_value: Variant) -> int:
	return clampi(_read_integer(p_value, 0), 0, MAX_OUTCOME_COUNT)

func _read_integer(p_value: Variant, p_fallback: int) -> int:
	if p_value is int:
		return p_value
	if p_value is float:
		var numeric: float = p_value
		if is_finite(numeric) and numeric == floorf(numeric):
			return int(numeric)
	return p_fallback

func _read_float(p_value: Variant, p_fallback: float) -> float:
	if p_value is int or p_value is float:
		var numeric: float = float(p_value)
		if is_finite(numeric):
			return numeric
	return p_fallback

func _is_number(p_value: Variant) -> bool:
	return p_value is int or p_value is float
