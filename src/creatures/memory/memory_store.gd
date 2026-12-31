class_name MemoryStore
extends RefCounted

const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")
const MemoryRecordScript = preload("res://src/creatures/memory/memory_record.gd")

const SCHEMA: String = "evoworld.creature_memory"
const SCHEMA_VERSION: int = 1
const DEFAULT_CAPACITY: int = 12
const HARD_MAX_CAPACITY: int = 16
const MIN_CAPACITY: int = 1

const MIN_RETAINED_CONFIDENCE: float = 0.05
const CONFIDENCE_DECAY_PER_SIMULATION_SECOND: float = 0.01
const STRENGTH_DECAY_PER_SIMULATION_SECOND: float = 0.006
const USEFULNESS_DECAY_PER_SIMULATION_SECOND: float = 0.004

const DEFAULT_OBSERVATION_CONFIDENCE: float = 0.65
const DEFAULT_OBSERVATION_STRENGTH: float = 0.50
const DEFAULT_OBSERVATION_USEFULNESS: float = 0.55
const DEFAULT_OBSERVATION_SAFETY: float = 1.0
const TARGET_POSITION_MERGE_DISTANCE: float = 0.05
const DANGER_ASSOCIATION_DISTANCE: float = 3.0

const SUCCESS_CONFIDENCE_GAIN: float = 0.12
const SUCCESS_STRENGTH_GAIN: float = 0.05
const SUCCESS_USEFULNESS_GAIN: float = 0.15
const FAILURE_USEFULNESS_LOSS: float = 0.18
const DANGER_SAFETY_PENALTY: float = 0.45
const DANGER_SAFETY_TRANSFER: float = 0.80
const DANGER_KIND_MAX_SAFETY: float = 0.10
const HOSTILE_KIND_MAX_SAFETY: float = 0.25
const DANGEROUS_SAFETY_CUTOFF: float = 0.60
const DEFAULT_DANGER_AVOIDANCE_RADIUS: float = 4.0
const DANGER_AVOIDANCE_THRESHOLD: float = 0.25

const SCORE_CONFIDENCE_WEIGHT: float = 0.30
const SCORE_STRENGTH_WEIGHT: float = 0.15
const SCORE_USEFULNESS_WEIGHT: float = 0.25
const SCORE_SAFETY_WEIGHT: float = 0.20
const SCORE_RECENCY_WEIGHT: float = 0.10
const SCORE_DISTANCE_BLEND: float = 0.15
const AGE_SCORE_FALLOFF_PER_SECOND: float = 0.01
const DISTANCE_SCORE_SCALE: float = 4.0
const SCORE_EPSILON: float = 0.000001
const NO_DISTANCE_LIMIT: float = -1.0
const NO_AGE_LIMIT: float = -1.0
const MAX_RECORD_ID: int = 9_223_372_036_854_775_806

var _capacity: int = DEFAULT_CAPACITY
var capacity: int:
	get:
		return _capacity
var _records: Array[MemoryRecordScript] = []
var _active_count: int = 0
var _simulation_time: float = 0.0
var _next_record_id: int = 1
var _last_update_visit_count: int = 0
var _last_query_visit_count: int = 0
var _last_decay_visit_count: int = 0
var _last_query_score: float = 0.0

func _init(p_capacity: int = DEFAULT_CAPACITY) -> void:
	_capacity = clampi(p_capacity, MIN_CAPACITY, HARD_MAX_CAPACITY)
	_records.resize(_capacity)
	for slot in range(_capacity):
		_records[slot] = MemoryRecordScript.new(slot)

static func from_dictionary(p_data: Variant) -> MemoryStore:
	if not p_data is Dictionary:
		return null
	var data: Dictionary = p_data
	var capacity_value: Variant = data.get("capacity", DEFAULT_CAPACITY)
	var requested_capacity: int = DEFAULT_CAPACITY
	if capacity_value is int:
		requested_capacity = capacity_value
	elif capacity_value is float:
		var numeric_capacity: float = capacity_value
		if (
			not is_finite(numeric_capacity)
			or numeric_capacity != floorf(numeric_capacity)
		):
			return null
		requested_capacity = int(numeric_capacity)
	else:
		return null
	var result: MemoryStore = MemoryStore.new(requested_capacity)
	if not result.load_dictionary(data):
		return null
	return result

func remember(
	p_kind: int,
	p_position: Vector2,
	p_creature_id: Variant = null,
	p_confidence: float = DEFAULT_OBSERVATION_CONFIDENCE,
	p_strength: float = DEFAULT_OBSERVATION_STRENGTH,
	p_usefulness: float = DEFAULT_OBSERVATION_USEFULNESS,
	p_safety: float = DEFAULT_OBSERVATION_SAFETY
) -> int:
	if (
		not MemoryTypesScript.is_valid_kind(p_kind)
		or not MemoryTypesScript.is_valid_position(p_position)
	):
		return 0

	var has_target_id: bool = false
	var target_id: int = 0
	if _is_valid_creature_id(p_creature_id):
		has_target_id = true
		target_id = int(p_creature_id)

	var confidence: float = MemoryTypesScript.clamp_unit(p_confidence)
	var strength: float = MemoryTypesScript.clamp_unit(p_strength)
	var usefulness: float = MemoryTypesScript.clamp_unit(p_usefulness)
	var safety: float = MemoryTypesScript.clamp_unit(p_safety)
	if confidence < MIN_RETAINED_CONFIDENCE:
		return 0
	if p_kind == MemoryTypesScript.MemoryKind.DANGER:
		safety = minf(safety, DANGER_KIND_MAX_SAFETY)
	elif p_kind == MemoryTypesScript.MemoryKind.HOSTILE:
		safety = minf(safety, HOSTILE_KIND_MAX_SAFETY)

	_last_update_visit_count = capacity
	var matching_slot: int = -1
	var first_free_slot: int = -1
	var eviction_slot: int = -1
	var associated_safety: float = safety
	var incoming_is_hazard: bool = MemoryTypesScript.is_hazard_kind(p_kind)

	for slot in range(capacity):
		var record: MemoryRecordScript = _records[slot]
		if not record.is_active:
			if first_free_slot < 0:
				first_free_slot = slot
			continue

		if (
			matching_slot < 0
			and record.kind == p_kind
			and _same_target(
				record,
				p_position,
				has_target_id,
				target_id,
				TARGET_POSITION_MERGE_DISTANCE
			)
		):
			matching_slot = slot

		if (
			incoming_is_hazard
			and _hazard_related(
				record,
				p_position,
				has_target_id,
				target_id
			)
		):
			var transferred_safety: float = minf(
				record.safety,
				_hazard_transferred_safety(
					record.safety,
					confidence,
					strength
				)
			)
			if transferred_safety < record.safety - SCORE_EPSILON:
				record.safety = transferred_safety
				record.age = 0.0
				record.last_updated_time = _simulation_time
		elif (
			_is_avoidance_record(record)
			and _hazard_related(
				record,
				p_position,
				has_target_id,
				target_id
			)
		):
			associated_safety = minf(
				associated_safety,
				_hazard_transferred_safety(
					associated_safety,
					record.confidence,
					record.strength
				)
			)

		if (
			eviction_slot < 0
			or _is_weaker_for_eviction(record, _records[eviction_slot])
		):
			eviction_slot = slot

	if matching_slot >= 0:
		var matched: MemoryRecordScript = _records[matching_slot]
		matched.merge_observation(
			p_position,
			has_target_id,
			target_id,
			confidence,
			strength,
			usefulness,
			associated_safety,
			_simulation_time
		)
		return matched.record_id

	var destination_slot: int = first_free_slot
	if destination_slot < 0:
		destination_slot = eviction_slot
		_records[destination_slot].clear()

	var record_id: int = _allocate_record_id()
	_records[destination_slot].activate(
		record_id,
		p_kind,
		p_position,
		has_target_id,
		target_id,
		confidence,
		strength,
		usefulness,
		associated_safety,
		_simulation_time
	)
	if first_free_slot >= 0:
		_active_count += 1
	return record_id

func update_memory(
	p_kind: int,
	p_position: Vector2,
	p_creature_id: Variant = null,
	p_confidence: float = DEFAULT_OBSERVATION_CONFIDENCE,
	p_strength: float = DEFAULT_OBSERVATION_STRENGTH,
	p_usefulness: float = DEFAULT_OBSERVATION_USEFULNESS,
	p_safety: float = DEFAULT_OBSERVATION_SAFETY
) -> int:
	return remember(
		p_kind,
		p_position,
		p_creature_id,
		p_confidence,
		p_strength,
		p_usefulness,
		p_safety
	)

func update(
	p_kind: int,
	p_position: Vector2,
	p_creature_id: Variant = null,
	p_confidence: float = DEFAULT_OBSERVATION_CONFIDENCE,
	p_strength: float = DEFAULT_OBSERVATION_STRENGTH,
	p_usefulness: float = DEFAULT_OBSERVATION_USEFULNESS,
	p_safety: float = DEFAULT_OBSERVATION_SAFETY
) -> int:
	return update_memory(
		p_kind,
		p_position,
		p_creature_id,
		p_confidence,
		p_strength,
		p_usefulness,
		p_safety
	)

func remember_danger(
	p_position: Vector2,
	p_creature_id: Variant = null,
	p_confidence: float = 0.90,
	p_strength: float = 0.90
) -> int:
	return remember(
		MemoryTypesScript.MemoryKind.DANGER,
		p_position,
		p_creature_id,
		p_confidence,
		p_strength,
		1.0,
		0.0
	)

func record_action_outcome(
	p_record_id: int,
	p_succeeded: bool,
	p_was_dangerous: bool = false
) -> bool:
	_last_update_visit_count = capacity
	var record: MemoryRecordScript = _find_record_by_id(p_record_id)
	if record == null:
		return false

	if p_succeeded:
		record.apply_success(
			SUCCESS_CONFIDENCE_GAIN,
			SUCCESS_STRENGTH_GAIN,
			SUCCESS_USEFULNESS_GAIN,
			_simulation_time
		)
	else:
		record.apply_failure(FAILURE_USEFULNESS_LOSS, _simulation_time)
	if p_was_dangerous:
		record.apply_danger(DANGER_SAFETY_PENALTY, _simulation_time)
	return true

func record_outcome(
	p_record_id: int,
	p_succeeded: bool,
	p_was_dangerous: bool = false
) -> bool:
	return record_action_outcome(p_record_id, p_succeeded, p_was_dangerous)

func record_success(p_record_id: int) -> bool:
	return record_action_outcome(p_record_id, true)

func record_failure(p_record_id: int) -> bool:
	return record_action_outcome(p_record_id, false)

func record_danger_outcome(p_record_id: int) -> bool:
	return record_action_outcome(p_record_id, false, true)

func advance_simulation(p_delta: float) -> int:
	if not is_finite(p_delta) or p_delta <= 0.0:
		return 0
	var advanced_time: float = _simulation_time + p_delta
	if not is_finite(advanced_time):
		return 0

	_simulation_time = advanced_time
	if _active_count == 0:
		_last_decay_visit_count = 0
		return 0
	_last_decay_visit_count = capacity
	var removed_count: int = 0
	for slot in range(capacity):
		var record: MemoryRecordScript = _records[slot]
		if not record.is_active:
			continue
		record.decay(
			p_delta,
			CONFIDENCE_DECAY_PER_SIMULATION_SECOND,
			STRENGTH_DECAY_PER_SIMULATION_SECOND,
			USEFULNESS_DECAY_PER_SIMULATION_SECOND
		)
		if record.confidence < MIN_RETAINED_CONFIDENCE:
			record.clear()
			_active_count -= 1
			removed_count += 1
	return removed_count

func decay(p_simulation_delta: float) -> int:
	return advance_simulation(p_simulation_delta)

func query_best(
	p_kind: int,
	p_origin: Variant = null,
	p_max_distance: float = NO_DISTANCE_LIMIT,
	p_min_safety: float = 0.0,
	p_max_age: float = NO_AGE_LIMIT
) -> MemoryRecordScript:
	_last_query_score = 0.0
	_last_query_visit_count = capacity
	if not MemoryTypesScript.is_valid_kind(p_kind):
		return null

	var has_origin: bool = p_origin is Vector2
	var origin := Vector2.ZERO
	if has_origin:
		origin = p_origin
		has_origin = MemoryTypesScript.is_valid_position(origin)

	var max_distance: float = (
		p_max_distance if is_finite(p_max_distance) else NO_DISTANCE_LIMIT
	)
	var max_age: float = p_max_age if is_finite(p_max_age) else NO_AGE_LIMIT
	var minimum_safety: float = MemoryTypesScript.clamp_unit(p_min_safety)
	var best: MemoryRecordScript = null
	var best_score: float = -1.0

	for slot in range(capacity):
		var record: MemoryRecordScript = _records[slot]
		if not record.is_active or record.kind != p_kind:
			continue
		if record.safety + SCORE_EPSILON < minimum_safety:
			continue
		if max_age >= 0.0 and record.age > max_age:
			continue

		var distance: float = 0.0
		var distance_available: bool = false
		if has_origin:
			distance = record.position.distance_to(origin)
			distance_available = true
			if max_distance >= 0.0 and distance > max_distance:
				continue

		var score: float = _score_record(
			record,
			distance_available,
			distance,
			max_distance
		)
		var is_better: bool = score > best_score + SCORE_EPSILON
		if absf(score - best_score) <= SCORE_EPSILON:
			is_better = (
				best == null
				or record.record_id < best.record_id
			)
		if is_better:
			best = record
			best_score = score

	_last_query_score = maxf(best_score, 0.0)
	return best

func query_best_kind(
	p_kind: int,
	p_origin: Variant = null,
	p_max_distance: float = NO_DISTANCE_LIMIT,
	p_min_safety: float = 0.0,
	p_max_age: float = NO_AGE_LIMIT
) -> MemoryRecordScript:
	return query_best(
		p_kind,
		p_origin,
		p_max_distance,
		p_min_safety,
		p_max_age
	)

func find_best(
	p_kind: int,
	p_origin: Variant = null,
	p_max_distance: float = NO_DISTANCE_LIMIT,
	p_min_safety: float = 0.0,
	p_max_age: float = NO_AGE_LIMIT
) -> MemoryRecordScript:
	return query_best(
		p_kind,
		p_origin,
		p_max_distance,
		p_min_safety,
		p_max_age
	)

func get_avoidance_score(
	p_position: Vector2,
	p_creature_id: Variant = null,
	p_radius: float = DEFAULT_DANGER_AVOIDANCE_RADIUS
) -> float:
	if _active_count == 0:
		return 0.0
	var has_position: bool = MemoryTypesScript.is_valid_position(p_position)
	var has_target_id: bool = _is_valid_creature_id(p_creature_id)
	if not has_position and not has_target_id:
		return 0.0

	var radius: float = (
		maxf(p_radius, 0.0)
		if is_finite(p_radius)
		else DEFAULT_DANGER_AVOIDANCE_RADIUS
	)
	var target_id: int = int(p_creature_id) if has_target_id else 0
	var best_avoidance: float = 0.0

	for slot in range(capacity):
		var record: MemoryRecordScript = _records[slot]
		if not record.is_active or not _is_avoidance_record(record):
			continue

		var proximity: float = 0.0
		if (
			has_target_id
			and record.has_creature_id
			and record.creature_id == target_id
		):
			proximity = 1.0
		elif has_position:
			var distance: float = record.position.distance_to(p_position)
			if distance > radius:
				continue
			proximity = (
				1.0
				if radius <= SCORE_EPSILON
				else 1.0 - distance / radius
			)
		else:
			continue

		var severity: float = clampf(
			record.confidence * 0.55
			+ record.strength * 0.25
			+ (1.0 - record.safety) * 0.20,
			0.0,
			1.0
		)
		best_avoidance = maxf(best_avoidance, severity * proximity)

	return MemoryTypesScript.clamp_unit(best_avoidance)

func should_avoid_position(
	p_position: Vector2,
	p_creature_id: Variant = null,
	p_radius: float = DEFAULT_DANGER_AVOIDANCE_RADIUS
) -> bool:
	return (
		get_avoidance_score(p_position, p_creature_id, p_radius)
		>= DANGER_AVOIDANCE_THRESHOLD
	)

func should_avoid_target(
	p_position: Vector2,
	p_creature_id: Variant = null,
	p_radius: float = DEFAULT_DANGER_AVOIDANCE_RADIUS
) -> bool:
	return should_avoid_position(p_position, p_creature_id, p_radius)

func get_record(p_record_id: int) -> MemoryRecordScript:
	return _find_record_by_id(p_record_id)

func get_record_in_slot(p_slot: int) -> MemoryRecordScript:
	if p_slot < 0 or p_slot >= capacity:
		return null
	return _records[p_slot]

func active_record_count() -> int:
	return _active_count

func get_capacity() -> int:
	return capacity

func get_simulation_time() -> float:
	return _simulation_time

func get_last_query_score() -> float:
	return _last_query_score

func get_last_update_visit_count() -> int:
	return _last_update_visit_count

func get_last_query_visit_count() -> int:
	return _last_query_visit_count

func get_last_decay_visit_count() -> int:
	return _last_decay_visit_count

func to_dictionary() -> Dictionary:
	var serialized_records: Array[Dictionary] = []
	for slot in range(capacity):
		var record: MemoryRecordScript = _records[slot]
		if record.is_active:
			serialized_records.append(record.to_dictionary())
	return {
		"schema": SCHEMA,
		"version": SCHEMA_VERSION,
		"capacity": capacity,
		"simulation_time": _simulation_time,
		"next_record_id": _next_record_id,
		"records": serialized_records,
	}

func to_json_safe_data() -> Dictionary:
	return to_dictionary()

func serialize() -> Dictionary:
	return to_dictionary()

func load_dictionary(p_data: Dictionary) -> bool:
	if (
		str(p_data.get("schema", SCHEMA)) != SCHEMA
		or _read_integer(p_data.get("version", SCHEMA_VERSION), -1)
		!= SCHEMA_VERSION
	):
		return false

	var serialized_capacity: int = _read_integer(
		p_data.get("capacity", capacity),
		-1
	)
	if (
		serialized_capacity < MIN_CAPACITY
		or serialized_capacity > HARD_MAX_CAPACITY
		or serialized_capacity != capacity
	):
		return false

	var serialized_records: Variant = p_data.get("records", null)
	if not serialized_records is Array:
		return false
	var record_data: Array = serialized_records
	if record_data.size() > capacity:
		return false

	var pending: Array[Dictionary] = []
	var occupied_slots: PackedInt32Array = PackedInt32Array()
	occupied_slots.resize(capacity)
	for index in range(capacity):
		occupied_slots[index] = 0
	var record_ids: Array[int] = []
	var maximum_id: int = 0

	for item: Variant in record_data:
		if not item is Dictionary:
			return false
		var entry: Dictionary = item
		var slot: int = _read_integer(entry.get("slot", -1), -1)
		var record_id: int = _read_integer(entry.get("record_id", 0), 0)
		if (
			slot < 0
			or slot >= capacity
			or occupied_slots[slot] != 0
			or record_id <= 0
			or record_id >= MAX_RECORD_ID
			or record_ids.has(record_id)
		):
			return false
		occupied_slots[slot] = 1
		record_ids.append(record_id)
		maximum_id = maxi(maximum_id, record_id)
		pending.append(entry)

	var simulation_time: float = _read_float(
		p_data.get("simulation_time", 0.0),
		-1.0
	)
	if simulation_time < 0.0:
		return false

	var serialized_next_id: int = _read_integer(
		p_data.get("next_record_id", maximum_id + 1),
		maximum_id + 1
	)
	if serialized_next_id <= 0 or serialized_next_id > MAX_RECORD_ID:
		return false
	var next_record_id: int = maxi(serialized_next_id, maximum_id + 1)

	_reset_pool()
	for entry: Dictionary in pending:
		var slot: int = int(entry["slot"])
		var record: MemoryRecordScript = _records[slot]
		if not record.load_dictionary(entry, slot):
			_reset_pool()
			return false
		if record.confidence < MIN_RETAINED_CONFIDENCE:
			_reset_pool()
			return false
		_active_count += 1

	_simulation_time = simulation_time
	_next_record_id = next_record_id
	return true

func _score_record(
	p_record: MemoryRecordScript,
	p_has_distance: bool,
	p_distance: float,
	p_max_distance: float
) -> float:
	var safety_component: float = p_record.safety
	if MemoryTypesScript.is_hazard_kind(p_record.kind):
		safety_component = 1.0 - p_record.safety
	var recency: float = 1.0 / (
		1.0 + p_record.age * AGE_SCORE_FALLOFF_PER_SECOND
	)
	var score: float = (
		p_record.confidence * SCORE_CONFIDENCE_WEIGHT
		+ p_record.strength * SCORE_STRENGTH_WEIGHT
		+ p_record.usefulness * SCORE_USEFULNESS_WEIGHT
		+ safety_component * SCORE_SAFETY_WEIGHT
		+ recency * SCORE_RECENCY_WEIGHT
	)

	if p_has_distance:
		var distance_score: float = 0.0
		if p_max_distance >= 0.0 and p_max_distance <= SCORE_EPSILON:
			distance_score = 1.0
		elif p_max_distance >= 0.0:
			distance_score = 1.0 - clampf(p_distance / p_max_distance, 0.0, 1.0)
		else:
			distance_score = 1.0 / (
				1.0 + p_distance / DISTANCE_SCORE_SCALE
			)
		score = (
			score * (1.0 - SCORE_DISTANCE_BLEND)
			+ distance_score * SCORE_DISTANCE_BLEND
		)
	return MemoryTypesScript.clamp_unit(score)

func _same_target(
	p_record: MemoryRecordScript,
	p_position: Vector2,
	p_has_creature_id: bool,
	p_creature_id: int,
	p_distance_tolerance: float
) -> bool:
	if (
		p_record.has_creature_id
		and p_has_creature_id
		and p_record.creature_id != p_creature_id
	):
		return false
	if (
		p_record.has_creature_id
		and p_has_creature_id
		and p_record.creature_id == p_creature_id
	):
		return true
	return (
		p_record.position.distance_squared_to(p_position)
		<= p_distance_tolerance * p_distance_tolerance
	)

func _hazard_related(
	p_record: MemoryRecordScript,
	p_position: Vector2,
	p_has_creature_id: bool,
	p_creature_id: int
) -> bool:
	if (
		p_record.has_creature_id
		and p_has_creature_id
		and p_record.creature_id == p_creature_id
	):
		return true
	if (
		p_record.has_creature_id
		and p_has_creature_id
		and p_record.creature_id != p_creature_id
	):
		return false
	return (
		p_record.position.distance_squared_to(p_position)
		<= DANGER_ASSOCIATION_DISTANCE * DANGER_ASSOCIATION_DISTANCE
	)

func _hazard_transferred_safety(
	p_current_safety: float,
	p_confidence: float,
	p_strength: float
) -> float:
	var hazard_severity: float = (
		p_confidence * 0.65 + p_strength * 0.35
	)
	return MemoryTypesScript.clamp_unit(
		minf(
			p_current_safety,
			1.0 - hazard_severity * DANGER_SAFETY_TRANSFER
		)
	)

func _is_avoidance_record(p_record: MemoryRecordScript) -> bool:
	return (
		MemoryTypesScript.is_hazard_kind(p_record.kind)
		or p_record.safety <= DANGEROUS_SAFETY_CUTOFF
	)

func _is_weaker_for_eviction(
	p_candidate: MemoryRecordScript,
	p_current: MemoryRecordScript
) -> bool:
	var candidate_value: float = p_candidate.eviction_value()
	var current_value: float = p_current.eviction_value()
	if candidate_value < current_value - SCORE_EPSILON:
		return true
	if absf(candidate_value - current_value) > SCORE_EPSILON:
		return false
	if p_candidate.age > p_current.age + SCORE_EPSILON:
		return true
	if absf(p_candidate.age - p_current.age) > SCORE_EPSILON:
		return false
	if p_candidate.record_id != p_current.record_id:
		return p_candidate.record_id < p_current.record_id
	return p_candidate.slot < p_current.slot

func _find_record_by_id(p_record_id: int) -> MemoryRecordScript:
	if p_record_id <= 0:
		return null
	for slot in range(capacity):
		var record: MemoryRecordScript = _records[slot]
		if record.is_active and record.record_id == p_record_id:
			return record
	return null

func _allocate_record_id() -> int:
	if _next_record_id >= MAX_RECORD_ID:
		_next_record_id = 1
		while _record_id_is_active(_next_record_id):
			_next_record_id += 1
	var allocated: int = maxi(_next_record_id, 1)
	_next_record_id = allocated + 1
	return allocated

func _record_id_is_active(p_record_id: int) -> bool:
	for slot in range(capacity):
		var record: MemoryRecordScript = _records[slot]
		if record.is_active and record.record_id == p_record_id:
			return true
	return false

func _reset_pool() -> void:
	for slot in range(capacity):
		_records[slot].clear()
	_active_count = 0
	_simulation_time = 0.0
	_next_record_id = 1
	_last_update_visit_count = 0
	_last_query_visit_count = 0
	_last_decay_visit_count = 0
	_last_query_score = 0.0

func _is_valid_creature_id(p_value: Variant) -> bool:
	if p_value == null:
		return false
	if p_value is int:
		return int(p_value) >= 0
	if p_value is float:
		var numeric: float = p_value
		return (
			is_finite(numeric)
			and numeric >= 0.0
			and numeric == floorf(numeric)
		)
	return false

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
