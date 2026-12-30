class_name TerritorySystem
extends RefCounted

const TerritoryStateScript = preload("res://src/ecology/territory/territory_state.gd")
const STATE_SCHEMA: int = 1
const DEFAULT_WORLD_RECT: Rect2 = Rect2(0.0, 0.0, 96.0, 96.0)
const DEFAULT_BUCKET_SIZE: float = 8.0
const DEFAULT_MAX_OWNERS: int = 1000
const HARD_MAX_OWNERS: int = 1000
const DEFAULT_UPDATE_INTERVAL: float = 1.0
const DEFAULT_MAX_UPDATES_PER_BATCH: int = 64
const MAX_CONFIGURED_UPDATES_PER_BATCH: int = 1000
const DEFAULT_MAX_FAMILIARITY_RECORDS: int = 32
const DEFAULT_FAMILIARITY_CELL_SIZE: float = 1.0
const DEFAULT_MAX_CLAIM_RADIUS: float = 16.0
const MAX_SPATIAL_BUCKETS: int = 262144
const SCORE_TIE_EPSILON: float = 0.000000001
const HOME_STATE_OUTSIDE: int = TerritoryStateScript.HomeZone.OUTSIDE
const HOME_STATE_EDGE: int = TerritoryStateScript.HomeZone.EDGE
const HOME_STATE_INSIDE: int = TerritoryStateScript.HomeZone.INSIDE
const HOME_STATE_HOME: int = TerritoryStateScript.HomeZone.HOME

var world_rect: Rect2 = DEFAULT_WORLD_RECT
var bucket_size: float = DEFAULT_BUCKET_SIZE
var max_owners: int = DEFAULT_MAX_OWNERS
var update_interval: float = DEFAULT_UPDATE_INTERVAL
var max_updates_per_batch: int = DEFAULT_MAX_UPDATES_PER_BATCH
var max_familiarity_records: int = DEFAULT_MAX_FAMILIARITY_RECORDS
var familiarity_cell_size: float = DEFAULT_FAMILIARITY_CELL_SIZE
var max_claim_radius: float = DEFAULT_MAX_CLAIM_RADIUS
var simulation_time: float = 0.0

var _configuration_valid: bool = false
var _states: Dictionary = {}
var _owner_ids: Array[int] = []
var _pending: Dictionary = {}
var _coverage_buckets: Array = []
var _anchor_buckets: Array = []
var _owner_coverage_buckets: Dictionary = {}
var _owner_anchor_bucket: Dictionary = {}
var _bucket_columns: int = 1
var _bucket_rows: int = 1
var _bucket_count: int = 1
var _batch_cursor: int = 0

var _total_claims: int = 0
var _total_updates: int = 0
var _total_decay_operations: int = 0
var _query_candidate_visits: int = 0
var _query_count: int = 0
var _last_query_candidate_visits: int = 0
var _max_query_candidate_visits: int = 0


func _init(
	p_world_rect: Rect2 = DEFAULT_WORLD_RECT,
	p_bucket_size: float = DEFAULT_BUCKET_SIZE,
	p_max_owners: int = DEFAULT_MAX_OWNERS,
	p_update_interval: float = DEFAULT_UPDATE_INTERVAL,
	p_max_updates_per_batch: int = DEFAULT_MAX_UPDATES_PER_BATCH,
	p_max_familiarity_records: int = DEFAULT_MAX_FAMILIARITY_RECORDS,
	p_familiarity_cell_size: float = DEFAULT_FAMILIARITY_CELL_SIZE,
	p_max_claim_radius: float = DEFAULT_MAX_CLAIM_RADIUS
) -> void:
	configure(
		p_world_rect,
		p_bucket_size,
		p_max_owners,
		p_update_interval,
		p_max_updates_per_batch,
		p_max_familiarity_records,
		p_familiarity_cell_size,
		p_max_claim_radius
	)


func configure(
	p_world_rect: Rect2,
	p_bucket_size: float = DEFAULT_BUCKET_SIZE,
	p_max_owners: int = DEFAULT_MAX_OWNERS,
	p_update_interval: float = DEFAULT_UPDATE_INTERVAL,
	p_max_updates_per_batch: int = DEFAULT_MAX_UPDATES_PER_BATCH,
	p_max_familiarity_records: int = DEFAULT_MAX_FAMILIARITY_RECORDS,
	p_familiarity_cell_size: float = DEFAULT_FAMILIARITY_CELL_SIZE,
	p_max_claim_radius: float = DEFAULT_MAX_CLAIM_RADIUS
) -> bool:
	if not _configuration_is_valid(
		p_world_rect,
		p_bucket_size,
		p_max_owners,
		p_update_interval,
		p_max_updates_per_batch,
		p_max_familiarity_records,
		p_familiarity_cell_size,
		p_max_claim_radius
	):
		_configuration_valid = false
		return false

	_apply_configuration(
		p_world_rect,
		p_bucket_size,
		p_max_owners,
		p_update_interval,
		p_max_updates_per_batch,
		p_max_familiarity_records,
		p_familiarity_cell_size,
		p_max_claim_radius
	)
	clear()
	return true


func is_valid() -> bool:
	return _configuration_valid


func get_owner_count() -> int:
	return _states.size()


func get_owner_ids() -> Array[int]:
	return _owner_ids.duplicate()


func has_owner(p_owner_id: int) -> bool:
	return p_owner_id >= 0 and _states.has(p_owner_id)


func get_owner_state(p_owner_id: int) -> TerritoryStateScript:
	if p_owner_id < 0:
		return null
	return _states.get(p_owner_id, null) as TerritoryStateScript


func get_territory(p_owner_id: int) -> TerritoryStateScript:
	return get_owner_state(p_owner_id)


func register_owner(
	p_owner_id: int,
	p_family_id: int = -1,
	p_group_id: int = -1
) -> bool:
	return _ensure_owner(p_owner_id, p_family_id, p_group_id) != null


func queue_successful_visit(
	p_owner_id: int,
	p_position: Vector2,
	p_success: float = 1.0,
	p_family_id: int = -1,
	p_group_id: int = -1
) -> bool:
	if not _is_valid_claim_input(
		p_owner_id,
		p_position,
		p_success,
		p_family_id,
		p_group_id
	):
		return false

	var state: TerritoryStateScript = _ensure_owner(
		p_owner_id,
		p_family_id,
		p_group_id
	)
	if state == null:
		return false

	var bounded_success: float = minf(
		p_success,
		TerritoryStateScript.MAX_SUCCESS_VALUE
	)
	var pending: Dictionary = _pending.get(p_owner_id, {}) as Dictionary
	var previous_gain: float = maxf(float(pending.get("success", 0.0)), 0.0)
	var pending_x: float = (
		float(pending.get("weighted_x", 0.0))
		+ p_position.x * bounded_success
	)
	var pending_y: float = (
		float(pending.get("weighted_y", 0.0))
		+ p_position.y * bounded_success
	)
	pending["success"] = previous_gain + bounded_success
	pending["weighted_x"] = pending_x
	pending["weighted_y"] = pending_y
	if p_family_id >= 0:
		pending["family_id"] = p_family_id
	else:
		pending["family_id"] = state.family_id
	if p_group_id >= 0:
		pending["group_id"] = p_group_id
	else:
		pending["group_id"] = state.group_id

	var places: Dictionary = pending.get("places", {}) as Dictionary
	var cell: Vector2i = state.place_familiarity.get_cell_at(p_position)
	var place: Dictionary = places.get(cell, {}) as Dictionary
	var place_gain: float = maxf(float(place.get("success", 0.0)), 0.0)
	place["success"] = place_gain + bounded_success
	place["weighted_x"] = (
		float(place.get("weighted_x", 0.0))
		+ p_position.x * bounded_success
	)
	place["weighted_y"] = (
		float(place.get("weighted_y", 0.0))
		+ p_position.y * bounded_success
	)
	places[cell] = place
	_trim_pending_places(places, max_familiarity_records)
	pending["places"] = places
	_pending[p_owner_id] = pending
	_total_claims += 1
	return true


func record_successful_visit(
	p_owner_id: int,
	p_position: Vector2,
	p_success: float = 1.0,
	p_family_id: int = -1,
	p_group_id: int = -1
) -> bool:
	return queue_successful_visit(
		p_owner_id,
		p_position,
		p_success,
		p_family_id,
		p_group_id
	)


func queue_claim_update(
	p_owner_id: int,
	p_position: Vector2,
	p_success: float = 1.0,
	p_family_id: int = -1,
	p_group_id: int = -1
) -> bool:
	return queue_successful_visit(
		p_owner_id,
		p_position,
		p_success,
		p_family_id,
		p_group_id
	)


func apply_successful_visit_immediately(
	p_owner_id: int,
	p_position: Vector2,
	p_success: float = 1.0,
	p_family_id: int = -1,
	p_group_id: int = -1
) -> bool:
	if not _is_valid_claim_input(
		p_owner_id,
		p_position,
		p_success,
		p_family_id,
		p_group_id
	):
		return false
	var state: TerritoryStateScript = _ensure_owner(
		p_owner_id,
		p_family_id,
		p_group_id
	)
	if state == null:
		return false
	if not state.apply_successful_claim(
		p_position,
		p_success,
		simulation_time
	):
		return false
	_total_claims += 1
	_total_updates += 1
	_reindex_owner(p_owner_id, state)
	return true


func commit_successful_visit(
	p_owner_id: int,
	p_position: Vector2,
	p_success: float = 1.0,
	p_family_id: int = -1,
	p_group_id: int = -1
) -> bool:
	return apply_successful_visit_immediately(
		p_owner_id,
		p_position,
		p_success,
		p_family_id,
		p_group_id
	)


func advance(p_delta: float, p_max_updates: int = 0) -> int:
	if (
		not _configuration_valid
		or not is_finite(p_delta)
		or p_delta < 0.0
	):
		return 0
	simulation_time += p_delta
	return process_update_batch(p_max_updates)


func step(p_delta: float, p_max_updates: int = 0) -> int:
	return advance(p_delta, p_max_updates)


func update(p_delta: float, p_max_updates: int = 0) -> int:
	return advance(p_delta, p_max_updates)


func process_update_batch(p_max_updates: int = 0) -> int:
	if not _configuration_valid or _owner_ids.is_empty():
		return 0
	var budget: int = (
		max_updates_per_batch
		if p_max_updates <= 0
		else clampi(p_max_updates, 1, MAX_CONFIGURED_UPDATES_PER_BATCH)
	)
	var scans: int = mini(budget, _owner_ids.size())
	var processed: int = 0
	for _scan in range(scans):
		_batch_cursor %= _owner_ids.size()
		var owner_id: int = _owner_ids[_batch_cursor]
		_batch_cursor = (_batch_cursor + 1) % _owner_ids.size()
		var state: TerritoryStateScript = get_owner_state(owner_id)
		if state == null:
			continue
		var elapsed: float = maxf(simulation_time - state.last_update, 0.0)
		if elapsed + SCORE_TIE_EPSILON < update_interval:
			continue
		_apply_owner_update(owner_id, state)
		processed += 1
	return processed


func flush_pending_updates(p_max_updates: int = -1) -> int:
	var pending_ids: Array[int] = _sorted_pending_owner_ids()
	var limit: int = (
		pending_ids.size()
		if p_max_updates < 0
		else mini(p_max_updates, pending_ids.size())
	)
	var processed: int = 0
	for index in range(limit):
		var owner_id: int = pending_ids[index]
		var state: TerritoryStateScript = get_owner_state(owner_id)
		if state == null or not _pending.has(owner_id):
			continue
		_apply_owner_update(owner_id, state)
		processed += 1
	return processed


func process_pending_updates(p_max_updates: int = -1) -> int:
	return flush_pending_updates(p_max_updates)


func remove_owner(p_owner_id: int) -> bool:
	var state: TerritoryStateScript = get_owner_state(p_owner_id)
	if state == null:
		return false
	_remove_owner_from_indexes(p_owner_id)
	_states.erase(p_owner_id)
	_pending.erase(p_owner_id)
	var index: int = _owner_ids.find(p_owner_id)
	if index >= 0:
		_owner_ids.remove_at(index)
	_batch_cursor = 0 if _owner_ids.is_empty() else _batch_cursor % _owner_ids.size()
	return true


func influence_at_position(
	p_position: Vector2,
	p_owner_id: int = -1
) -> float:
	if not _configuration_valid or not _contains_position(p_position):
		return 0.0
	if p_owner_id >= 0:
		var state: TerritoryStateScript = get_owner_state(p_owner_id)
		return 0.0 if state == null else state.influence_at(p_position)
	return float(query_strongest_owner_at(p_position).get("influence", 0.0))


func get_influence_at(
	p_position: Vector2,
	p_owner_id: int = -1
) -> float:
	return influence_at_position(p_position, p_owner_id)


func get_owner_influence(
	p_owner_id: int,
	p_position: Vector2
) -> float:
	return influence_at_position(p_position, p_owner_id)


func strongest_owner_at(p_position: Vector2) -> int:
	return int(query_strongest_owner_at(p_position).get("owner_id", -1))


func get_strongest_owner(p_position: Vector2) -> int:
	return strongest_owner_at(p_position)


func query_strongest_owner_at(p_position: Vector2) -> Dictionary:
	if not _configuration_valid or not _contains_position(p_position):
		_record_query_candidates(0)
		return _empty_strongest_result()

	var bucket_index: int = _bucket_index_at(p_position)
	var candidates: PackedInt64Array = _coverage_buckets[bucket_index]
	var best_owner_id: int = -1
	var best_score: float = 0.0
	var visits: int = 0
	for owner_value: int in candidates:
		var owner_id: int = int(owner_value)
		visits += 1
		var state: TerritoryStateScript = get_owner_state(owner_id)
		if state == null:
			continue
		var score: float = state.influence_at(p_position)
		if (
			score > best_score + SCORE_TIE_EPSILON
			or (
				absf(score - best_score) <= SCORE_TIE_EPSILON
				and score > 0.0
				and (best_owner_id < 0 or owner_id < best_owner_id)
			)
		):
			best_score = score
			best_owner_id = owner_id

	_record_query_candidates(visits)
	if best_owner_id < 0:
		return _empty_strongest_result()
	return {
		"owner_id": best_owner_id,
		"influence": best_score,
		"zone": get_home_state(best_owner_id, p_position),
		"distance_from_home": distance_from_home(
			best_owner_id,
			p_position
		),
		"candidate_visits": visits,
	}


func query_strongest(p_position: Vector2) -> Dictionary:
	return query_strongest_owner_at(p_position)


func get_home_state(
	p_owner_id: int,
	p_position: Vector2
) -> TerritoryStateScript.HomeZone:
	var state: TerritoryStateScript = get_owner_state(p_owner_id)
	if state == null or not _contains_position(p_position):
		return TerritoryStateScript.HomeZone.OUTSIDE
	return state.home_zone_at(p_position)


func home_state_at(
	p_owner_id: int,
	p_position: Vector2
) -> TerritoryStateScript.HomeZone:
	return get_home_state(p_owner_id, p_position)


func is_home(p_owner_id: int, p_position: Vector2) -> bool:
	return get_home_state(
		p_owner_id,
		p_position
	) == TerritoryStateScript.HomeZone.HOME


func is_inside(
	p_owner_id: int,
	p_position: Vector2
) -> bool:
	var zone: TerritoryStateScript.HomeZone = get_home_state(
		p_owner_id,
		p_position
	)
	return (
		zone == TerritoryStateScript.HomeZone.HOME
		or zone == TerritoryStateScript.HomeZone.INSIDE
	)


func is_edge(
	p_owner_id: int,
	p_position: Vector2
) -> bool:
	return get_home_state(
		p_owner_id,
		p_position
	) == TerritoryStateScript.HomeZone.EDGE


func includes_position(p_owner_id: int, p_position: Vector2) -> bool:
	return get_home_state(
		p_owner_id,
		p_position
	) != TerritoryStateScript.HomeZone.OUTSIDE


func distance_from_home(p_owner_id: int, p_position: Vector2) -> float:
	var state: TerritoryStateScript = get_owner_state(p_owner_id)
	if (
		state == null
		or not _contains_position(p_position)
		or not state.has_claim
	):
		return INF
	return state.distance_from_home(p_position)


func get_familiarity_at(
	p_owner_id: int,
	p_position: Vector2
) -> float:
	var state: TerritoryStateScript = get_owner_state(p_owner_id)
	if state == null or not _contains_position(p_position):
		return 0.0
	return state.get_place_familiarity(p_position)


func familiarity_at_position(
	p_owner_id: int,
	p_position: Vector2
) -> float:
	return get_familiarity_at(p_owner_id, p_position)


func query_nearby_claims(
	p_position: Vector2,
	p_radius: float,
	p_max_results: int = 64
) -> Array[Dictionary]:
	var empty: Array[Dictionary] = []
	if (
		not _configuration_valid
		or not _contains_position(p_position)
		or not is_finite(p_radius)
		or p_radius < 0.0
		or p_max_results <= 0
	):
		_record_query_candidates(0)
		return empty

	var range_buckets: Array[int] = _bucket_range_for(
		p_position,
		p_radius
	)
	var candidates: Dictionary = {}
	var visits: int = 0
	for bucket_y in range(range_buckets[1], range_buckets[3] + 1):
		for bucket_x in range(range_buckets[0], range_buckets[2] + 1):
			var bucket_index: int = (
				bucket_y * _bucket_columns + bucket_x
			)
			var owners: PackedInt64Array = _anchor_buckets[bucket_index]
			for owner_value: int in owners:
				visits += 1
				var owner_id: int = int(owner_value)
				candidates[owner_id] = true

	var nearby: Array[Dictionary] = []
	var radius_squared: float = p_radius * p_radius
	for owner_value: Variant in candidates.keys():
		var owner_id: int = int(owner_value)
		var state: TerritoryStateScript = get_owner_state(owner_id)
		if state == null or not state.has_active_claim():
			continue
		var distance_squared: float = state.anchor.distance_squared_to(
			p_position
		)
		if distance_squared > radius_squared:
			continue
		nearby.append(
			{
				"owner_id": owner_id,
				"position": state.anchor,
				"distance": sqrt(distance_squared),
				"claim_strength": state.claim_strength,
				"influence_at_query": state.influence_at(p_position),
				"family_id": state.family_id,
				"group_id": state.group_id,
			}
		)
	nearby.sort_custom(_nearby_claim_before)
	if nearby.size() > p_max_results:
		nearby.resize(p_max_results)
	_record_query_candidates(visits)
	return nearby


func nearby_claimed_positions(
	p_position: Vector2,
	p_radius: float,
	p_max_results: int = 64
) -> Array[Vector2]:
	var result: Array[Vector2] = []
	for claim: Dictionary in query_nearby_claims(
		p_position,
		p_radius,
		p_max_results
	):
		result.append(claim.get("position", Vector2.ZERO) as Vector2)
	return result


func get_nearby_claims(
	p_position: Vector2,
	p_radius: float,
	p_max_results: int = 64
) -> Array[Dictionary]:
	return query_nearby_claims(
		p_position,
		p_radius,
		p_max_results
	)


func get_instrumentation() -> Dictionary:
	return {
		"total_claims": _total_claims,
		"total_updates": _total_updates,
		"decay_operations": _total_decay_operations,
		"query_candidate_visits": _query_candidate_visits,
		"query_count": _query_count,
		"last_query_candidate_visits": _last_query_candidate_visits,
		"max_query_candidate_visits": _max_query_candidate_visits,
		"owner_count": _states.size(),
	}


func get_performance_profile() -> Dictionary:
	return get_instrumentation()


func get_metrics() -> Dictionary:
	return get_instrumentation()


func reset_instrumentation() -> void:
	_total_claims = 0
	_total_updates = 0
	_total_decay_operations = 0
	_query_candidate_visits = 0
	_query_count = 0
	_last_query_candidate_visits = 0
	_max_query_candidate_visits = 0


func capture_state() -> Dictionary:
	var owners: Array = []
	for owner_id: int in _owner_ids:
		var state: TerritoryStateScript = get_owner_state(owner_id)
		if state != null:
			owners.append(state.capture_state())
	return {
		"schema": STATE_SCHEMA,
		"world_rect": [
			world_rect.position.x,
			world_rect.position.y,
			world_rect.size.x,
			world_rect.size.y,
		],
		"bucket_size": bucket_size,
		"max_owners": max_owners,
		"update_interval": update_interval,
		"max_updates_per_batch": max_updates_per_batch,
		"max_familiarity_records": max_familiarity_records,
		"familiarity_cell_size": familiarity_cell_size,
		"max_claim_radius": max_claim_radius,
		"simulation_time": simulation_time,
		"batch_cursor": _batch_cursor,
		"owners": owners,
		"pending": _capture_pending(),
		"instrumentation": _capture_instrumentation(),
	}


func capture_data() -> Dictionary:
	return capture_state()


func to_dictionary() -> Dictionary:
	return capture_state()


func restore_state(p_data: Dictionary) -> bool:
	if int(p_data.get("schema", 0)) != STATE_SCHEMA:
		return false

	var restored_rect: Rect2 = _parse_world_rect(
		p_data.get("world_rect", null)
	)
	var restored_bucket_size: float = float(
		p_data.get("bucket_size", 0.0)
	)
	var restored_max_owners: int = int(p_data.get("max_owners", 0))
	var restored_update_interval: float = float(
		p_data.get("update_interval", -1.0)
	)
	var restored_batch_size: int = int(
		p_data.get("max_updates_per_batch", 0)
	)
	var restored_max_familiarity: int = int(
		p_data.get("max_familiarity_records", 0)
	)
	var restored_familiarity_cell_size: float = float(
		p_data.get("familiarity_cell_size", 0.0)
	)
	var restored_max_claim_radius: float = float(
		p_data.get("max_claim_radius", 0.0)
	)
	var restored_simulation_time: float = float(
		p_data.get("simulation_time", NAN)
	)
	var restored_batch_cursor: int = int(
		p_data.get("batch_cursor", -1)
	)
	var raw_owners: Variant = p_data.get("owners", null)
	var raw_pending: Variant = p_data.get("pending", null)
	var raw_instrumentation: Variant = p_data.get(
		"instrumentation",
		null
	)
	if (
		not _configuration_is_valid(
			restored_rect,
			restored_bucket_size,
			restored_max_owners,
			restored_update_interval,
			restored_batch_size,
			restored_max_familiarity,
			restored_familiarity_cell_size,
			restored_max_claim_radius
		)
		or not is_finite(restored_simulation_time)
		or restored_simulation_time < 0.0
		or restored_batch_cursor < 0
		or typeof(raw_owners) != TYPE_ARRAY
		or typeof(raw_pending) != TYPE_ARRAY
		or typeof(raw_instrumentation) != TYPE_DICTIONARY
	):
		return false

	var owner_states: Dictionary = {}
	var owner_ids: Array[int] = []
	for raw_owner: Variant in raw_owners as Array:
		if typeof(raw_owner) != TYPE_DICTIONARY:
			return false
		var state: TerritoryStateScript = TerritoryStateScript.new()
		if not state.restore_state(raw_owner as Dictionary):
			return false
		if (
			owner_states.has(state.owner_id)
			or owner_states.size() >= restored_max_owners
			or state.last_update > restored_simulation_time
			or (
				state.has_claim
				and not _rect_contains(
					restored_rect,
					state.anchor
				)
			)
		):
			return false
		owner_states[state.owner_id] = state
		owner_ids.append(state.owner_id)
	owner_ids.sort()

	var pending: Dictionary = {}
	for raw_pending_value: Variant in raw_pending as Array:
		if typeof(raw_pending_value) != TYPE_DICTIONARY:
			return false
		var parsed_pending: Dictionary = _parse_pending(
			raw_pending_value as Dictionary,
			owner_states,
			restored_max_familiarity
		)
		if parsed_pending.is_empty():
			return false
		var owner_id: int = int(parsed_pending["owner_id"])
		if pending.has(owner_id):
			return false
		parsed_pending.erase("owner_id")
		pending[owner_id] = parsed_pending

	var instrumentation: Dictionary = raw_instrumentation as Dictionary
	var restored_claims: int = int(instrumentation.get("total_claims", -1))
	var restored_updates: int = int(instrumentation.get("total_updates", -1))
	var restored_decays: int = int(
		instrumentation.get("decay_operations", -1)
	)
	var restored_candidate_visits: int = int(
		instrumentation.get("query_candidate_visits", -1)
	)
	var restored_query_count: int = int(
		instrumentation.get("query_count", -1)
	)
	var restored_last_visits: int = int(
		instrumentation.get("last_query_candidate_visits", -1)
	)
	var restored_max_visits: int = int(
		instrumentation.get("max_query_candidate_visits", -1)
	)
	if (
		restored_claims < 0
		or restored_updates < 0
		or restored_decays < 0
		or restored_candidate_visits < 0
		or restored_query_count < 0
		or restored_last_visits < 0
		or restored_max_visits < 0
	):
		return false

	_apply_configuration(
		restored_rect,
		restored_bucket_size,
		restored_max_owners,
		restored_update_interval,
		restored_batch_size,
		restored_max_familiarity,
		restored_familiarity_cell_size,
		restored_max_claim_radius
	)
	_states = owner_states
	_owner_ids = owner_ids
	_pending = pending
	simulation_time = restored_simulation_time
	_batch_cursor = (
		0
		if _owner_ids.is_empty()
		else restored_batch_cursor % _owner_ids.size()
	)
	_total_claims = restored_claims
	_total_updates = restored_updates
	_total_decay_operations = restored_decays
	_query_candidate_visits = restored_candidate_visits
	_query_count = restored_query_count
	_last_query_candidate_visits = restored_last_visits
	_max_query_candidate_visits = restored_max_visits
	_rebuild_spatial_indexes()
	return true


func restore_data(p_data: Dictionary) -> bool:
	return restore_state(p_data)


func clear() -> void:
	_states.clear()
	_owner_ids.clear()
	_pending.clear()
	_owner_coverage_buckets.clear()
	_owner_anchor_bucket.clear()
	_batch_cursor = 0
	simulation_time = 0.0
	reset_instrumentation()
	_allocate_spatial_buckets()


func get_world_rect() -> Rect2:
	return world_rect


func get_bucket_count() -> int:
	return _bucket_count


func _apply_configuration(
	p_world_rect: Rect2,
	p_bucket_size: float,
	p_max_owners: int,
	p_update_interval: float,
	p_max_updates_per_batch: int,
	p_max_familiarity_records: int,
	p_familiarity_cell_size: float,
	p_max_claim_radius: float
) -> void:
	world_rect = p_world_rect
	bucket_size = p_bucket_size
	max_owners = mini(p_max_owners, HARD_MAX_OWNERS)
	update_interval = p_update_interval
	max_updates_per_batch = mini(
		p_max_updates_per_batch,
		MAX_CONFIGURED_UPDATES_PER_BATCH
	)
	max_familiarity_records = p_max_familiarity_records
	familiarity_cell_size = p_familiarity_cell_size
	max_claim_radius = p_max_claim_radius
	_bucket_columns = maxi(
		ceili(world_rect.size.x / bucket_size),
		1
	)
	_bucket_rows = maxi(
		ceili(world_rect.size.y / bucket_size),
		1
	)
	_bucket_count = _bucket_columns * _bucket_rows
	_configuration_valid = true
	_allocate_spatial_buckets()


func _configuration_is_valid(
	p_world_rect: Rect2,
	p_bucket_size: float,
	p_max_owners: int,
	p_update_interval: float,
	p_max_updates_per_batch: int,
	p_max_familiarity_records: int,
	p_familiarity_cell_size: float,
	p_max_claim_radius: float
) -> bool:
	if (
		not _is_finite_rect(p_world_rect)
		or p_world_rect.size.x <= 0.0
		or p_world_rect.size.y <= 0.0
		or not is_finite(p_bucket_size)
		or p_bucket_size <= 0.0
		or p_max_owners < 1
		or not is_finite(p_update_interval)
		or p_update_interval < 0.0
		or p_max_updates_per_batch < 1
		or p_max_familiarity_records < 1
		or p_max_familiarity_records > 256
		or not is_finite(p_familiarity_cell_size)
		or p_familiarity_cell_size <= 0.0
		or not is_finite(p_max_claim_radius)
		or p_max_claim_radius <= 0.0
	):
		return false
	var columns: float = ceilf(p_world_rect.size.x / p_bucket_size)
	var rows: float = ceilf(p_world_rect.size.y / p_bucket_size)
	return (
		is_finite(columns)
		and is_finite(rows)
		and columns >= 1.0
		and rows >= 1.0
		and columns * rows <= float(MAX_SPATIAL_BUCKETS)
	)


func _ensure_owner(
	p_owner_id: int,
	p_family_id: int,
	p_group_id: int
) -> TerritoryStateScript:
	if (
		not _configuration_valid
		or p_owner_id < 0
		or p_family_id < -1
		or p_group_id < -1
	):
		return null
	var existing: TerritoryStateScript = get_owner_state(p_owner_id)
	if existing != null:
		if p_family_id >= 0:
			existing.family_id = p_family_id
		if p_group_id >= 0:
			existing.group_id = p_group_id
		return existing
	if _states.size() >= max_owners:
		return null

	var state: TerritoryStateScript = TerritoryStateScript.new(
		p_owner_id,
		familiarity_cell_size,
		max_familiarity_records,
		max_claim_radius
	)
	state.family_id = p_family_id
	state.group_id = p_group_id
	state.last_update = simulation_time
	_states[p_owner_id] = state
	_owner_ids.append(p_owner_id)
	_owner_ids.sort()
	_batch_cursor = 0 if _owner_ids.is_empty() else _batch_cursor % _owner_ids.size()
	return state


func _apply_owner_update(
	p_owner_id: int,
	p_state: TerritoryStateScript
) -> void:
	var elapsed: float = maxf(simulation_time - p_state.last_update, 0.0)
	if elapsed > 0.0:
		p_state.decay(elapsed)
		_total_decay_operations += 1

	var pending: Dictionary = _pending.get(p_owner_id, {}) as Dictionary
	if not pending.is_empty():
		var success: float = maxf(float(pending.get("success", 0.0)), 0.0)
		if success > 0.0 and is_finite(success):
			var position: Vector2 = Vector2(
				float(pending.get("weighted_x", 0.0)) / success,
				float(pending.get("weighted_y", 0.0)) / success
			)
			if _contains_position(position):
				p_state.family_id = int(
					pending.get("family_id", p_state.family_id)
				)
				p_state.group_id = int(
					pending.get("group_id", p_state.group_id)
				)
				p_state.apply_successful_claim(
					position,
					success,
					simulation_time,
					false
				)
				var places: Dictionary = pending.get("places", {}) as Dictionary
				for cell: Variant in _sorted_cells_from_dictionary(places):
					var place: Dictionary = places[cell] as Dictionary
					var place_success: float = maxf(
						float(place.get("success", 0.0)),
						0.0
					)
					if place_success <= 0.0:
						continue
					p_state.record_place_success(
						Vector2(
							float(place.get("weighted_x", 0.0))
							/ place_success,
							float(place.get("weighted_y", 0.0))
							/ place_success
						),
						place_success,
						simulation_time
					)
		_pending.erase(p_owner_id)

	p_state.last_update = simulation_time
	_total_updates += 1
	_reindex_owner(p_owner_id, p_state)


func _allocate_spatial_buckets() -> void:
	_coverage_buckets.clear()
	_anchor_buckets.clear()
	_coverage_buckets.resize(_bucket_count)
	_anchor_buckets.resize(_bucket_count)
	for bucket_index in range(_bucket_count):
		_coverage_buckets[bucket_index] = PackedInt64Array()
		_anchor_buckets[bucket_index] = PackedInt64Array()


func _rebuild_spatial_indexes() -> void:
	_allocate_spatial_buckets()
	_owner_coverage_buckets.clear()
	_owner_anchor_bucket.clear()
	for owner_id: int in _owner_ids:
		var state: TerritoryStateScript = get_owner_state(owner_id)
		if state != null:
			_index_owner(owner_id, state)


func _reindex_owner(
	p_owner_id: int,
	p_state: TerritoryStateScript
) -> void:
	_remove_owner_from_indexes(p_owner_id)
	_index_owner(p_owner_id, p_state)


func _index_owner(
	p_owner_id: int,
	p_state: TerritoryStateScript
) -> void:
	if not p_state.has_active_claim() or not _contains_position(p_state.anchor):
		return

	var coverage_range: Array[int] = _bucket_range_for(
		p_state.anchor,
		p_state.radius
	)
	var owner_buckets: PackedInt64Array = PackedInt64Array()
	for bucket_y in range(coverage_range[1], coverage_range[3] + 1):
		for bucket_x in range(coverage_range[0], coverage_range[2] + 1):
			var bucket_index: int = bucket_y * _bucket_columns + bucket_x
			var bucket: PackedInt64Array = _coverage_buckets[bucket_index]
			bucket.append(p_owner_id)
			bucket.sort()
			_coverage_buckets[bucket_index] = bucket
			owner_buckets.append(bucket_index)
	_owner_coverage_buckets[p_owner_id] = owner_buckets

	var anchor_bucket_index: int = _bucket_index_at(p_state.anchor)
	var anchor_bucket: PackedInt64Array = _anchor_buckets[anchor_bucket_index]
	anchor_bucket.append(p_owner_id)
	anchor_bucket.sort()
	_anchor_buckets[anchor_bucket_index] = anchor_bucket
	_owner_anchor_bucket[p_owner_id] = anchor_bucket_index


func _remove_owner_from_indexes(p_owner_id: int) -> void:
	var coverage: PackedInt64Array = _owner_coverage_buckets.get(
		p_owner_id,
		PackedInt64Array()
	) as PackedInt64Array
	for bucket_index_value: int in coverage:
		var bucket_index: int = int(bucket_index_value)
		var bucket: PackedInt64Array = _coverage_buckets[bucket_index]
		var owner_index: int = bucket.find(p_owner_id)
		if owner_index >= 0:
			bucket.remove_at(owner_index)
			_coverage_buckets[bucket_index] = bucket
	_owner_coverage_buckets.erase(p_owner_id)

	if _owner_anchor_bucket.has(p_owner_id):
		var anchor_index: int = int(_owner_anchor_bucket[p_owner_id])
		var anchor_bucket: PackedInt64Array = _anchor_buckets[anchor_index]
		var owner_index: int = anchor_bucket.find(p_owner_id)
		if owner_index >= 0:
			anchor_bucket.remove_at(owner_index)
			_anchor_buckets[anchor_index] = anchor_bucket
		_owner_anchor_bucket.erase(p_owner_id)


func _bucket_index_at(p_position: Vector2) -> int:
	var local_x: float = maxf(p_position.x - world_rect.position.x, 0.0)
	var local_y: float = maxf(p_position.y - world_rect.position.y, 0.0)
	var bucket_x: int = clampi(
		floori(local_x / bucket_size),
		0,
		_bucket_columns - 1
	)
	var bucket_y: int = clampi(
		floori(local_y / bucket_size),
		0,
		_bucket_rows - 1
	)
	return bucket_y * _bucket_columns + bucket_x


func _bucket_range_for(
	p_position: Vector2,
	p_radius: float
) -> Array[int]:
	var radius: float = minf(
		maxf(p_radius, 0.0),
		world_rect.size.length()
	)
	var min_position: Vector2 = p_position - Vector2(radius, radius)
	var max_position: Vector2 = p_position + Vector2(radius, radius)
	var min_bucket: int = _bucket_index_at(min_position)
	var max_bucket: int = _bucket_index_at(max_position)
	var min_x: int = min_bucket % _bucket_columns
	var min_y: int = min_bucket / _bucket_columns
	var max_x: int = max_bucket % _bucket_columns
	var max_y: int = max_bucket / _bucket_columns
	return [min_x, min_y, max_x, max_y]


func _contains_position(p_position: Vector2) -> bool:
	return (
		_configuration_valid
		and is_finite(p_position.x)
		and is_finite(p_position.y)
		and _rect_contains(world_rect, p_position)
	)


func _rect_contains(p_rect: Rect2, p_position: Vector2) -> bool:
	return (
		is_finite(p_position.x)
		and is_finite(p_position.y)
		and p_position.x >= p_rect.position.x
		and p_position.y >= p_rect.position.y
		and p_position.x <= p_rect.end.x
		and p_position.y <= p_rect.end.y
	)


func _is_valid_claim_input(
	p_owner_id: int,
	p_position: Vector2,
	p_success: float,
	p_family_id: int,
	p_group_id: int
) -> bool:
	return (
		_configuration_valid
		and p_owner_id >= 0
		and _contains_position(p_position)
		and is_finite(p_success)
		and p_success > 0.0
		and p_family_id >= -1
		and p_group_id >= -1
	)


func _is_finite_rect(p_rect: Rect2) -> bool:
	return (
		is_finite(p_rect.position.x)
		and is_finite(p_rect.position.y)
		and is_finite(p_rect.size.x)
		and is_finite(p_rect.size.y)
	)


func _record_query_candidates(p_visits: int) -> void:
	var visits: int = maxi(p_visits, 0)
	_query_count += 1
	_query_candidate_visits += visits
	_last_query_candidate_visits = visits
	_max_query_candidate_visits = maxi(
		_max_query_candidate_visits,
		visits
	)


func _empty_strongest_result() -> Dictionary:
	return {
		"owner_id": -1,
		"influence": 0.0,
		"zone": TerritoryStateScript.HomeZone.OUTSIDE,
		"distance_from_home": INF,
		"candidate_visits": _last_query_candidate_visits,
	}


func _nearby_claim_before(p_left: Dictionary, p_right: Dictionary) -> bool:
	var left_distance: float = float(p_left.get("distance", INF))
	var right_distance: float = float(p_right.get("distance", INF))
	if not is_equal_approx(left_distance, right_distance):
		return left_distance < right_distance
	return int(p_left.get("owner_id", 0)) < int(
		p_right.get("owner_id", 0)
	)


func _trim_pending_places(
	p_places: Dictionary,
	p_limit: int
) -> void:
	while p_places.size() > p_limit:
		var weakest: Variant = null
		var weakest_success: float = INF
		for raw_cell: Variant in p_places.keys():
			if not raw_cell is Vector2i:
				weakest = raw_cell
				break
			var record: Dictionary = p_places[raw_cell] as Dictionary
			var record_success: float = float(record.get("success", 0.0))
			var cell: Vector2i = raw_cell as Vector2i
			var weakest_cell: Vector2i = (
				weakest as Vector2i
				if weakest is Vector2i
				else Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
			)
			if (
				record_success < weakest_success
				or (
					is_equal_approx(record_success, weakest_success)
					and _cell_before(cell, weakest_cell)
				)
			):
				weakest = cell
				weakest_success = record_success
		if weakest == null:
			break
		p_places.erase(weakest)


func _sorted_pending_owner_ids() -> Array[int]:
	var ids: Array[int] = []
	for raw_id: Variant in _pending.keys():
		ids.append(int(raw_id))
	ids.sort()
	return ids


func _sorted_cells_from_dictionary(
	p_data: Dictionary
) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	for raw_cell: Variant in p_data.keys():
		if raw_cell is Vector2i:
			cells.append(raw_cell as Vector2i)
	cells.sort_custom(_cell_before)
	return cells


func _cell_before(p_left: Vector2i, p_right: Vector2i) -> bool:
	if p_left.x != p_right.x:
		return p_left.x < p_right.x
	return p_left.y < p_right.y


func _capture_pending() -> Array:
	var result: Array = []
	for owner_id: int in _sorted_pending_owner_ids():
		var pending: Dictionary = _pending[owner_id] as Dictionary
		var places: Array = []
		var place_map: Dictionary = pending.get("places", {}) as Dictionary
		for cell: Vector2i in _sorted_cells_from_dictionary(place_map):
			var place: Dictionary = place_map[cell] as Dictionary
			places.append(
				{
					"cell": [cell.x, cell.y],
					"success": float(place.get("success", 0.0)),
					"weighted_x": float(place.get("weighted_x", 0.0)),
					"weighted_y": float(place.get("weighted_y", 0.0)),
				}
			)
		result.append(
			{
				"owner_id": owner_id,
				"success": float(pending.get("success", 0.0)),
				"weighted_x": float(pending.get("weighted_x", 0.0)),
				"weighted_y": float(pending.get("weighted_y", 0.0)),
				"family_id": int(pending.get("family_id", -1)),
				"group_id": int(pending.get("group_id", -1)),
				"places": places,
			}
		)
	return result


func _capture_instrumentation() -> Dictionary:
	return {
		"total_claims": _total_claims,
		"total_updates": _total_updates,
		"decay_operations": _total_decay_operations,
		"query_candidate_visits": _query_candidate_visits,
		"query_count": _query_count,
		"last_query_candidate_visits": _last_query_candidate_visits,
		"max_query_candidate_visits": _max_query_candidate_visits,
	}


func _parse_pending(
	p_raw: Dictionary,
	p_owner_states: Dictionary,
	p_max_familiarity_records: int
) -> Dictionary:
	var owner_id: int = int(p_raw.get("owner_id", -1))
	var success: float = float(p_raw.get("success", NAN))
	var weighted_x: float = float(p_raw.get("weighted_x", NAN))
	var weighted_y: float = float(p_raw.get("weighted_y", NAN))
	var family_id: int = int(p_raw.get("family_id", -1))
	var group_id: int = int(p_raw.get("group_id", -1))
	var raw_places: Variant = p_raw.get("places", null)
	if (
		owner_id < 0
		or not p_owner_states.has(owner_id)
		or not is_finite(success)
		or success <= 0.0
		or not is_finite(weighted_x)
		or not is_finite(weighted_y)
		or family_id < -1
		or group_id < -1
		or typeof(raw_places) != TYPE_ARRAY
	):
		return {}

	var places: Dictionary = {}
	for raw_place_value: Variant in raw_places as Array:
		if typeof(raw_place_value) != TYPE_DICTIONARY:
			return {}
		var raw_place: Dictionary = raw_place_value
		var cell: Vector2i = _parse_cell(raw_place.get("cell", null))
		var place_success: float = float(
			raw_place.get("success", NAN)
		)
		var place_x: float = float(
			raw_place.get("weighted_x", NAN)
		)
		var place_y: float = float(
			raw_place.get("weighted_y", NAN)
		)
		if (
			cell == Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
			or places.has(cell)
			or not is_finite(place_success)
			or place_success <= 0.0
			or not is_finite(place_x)
			or not is_finite(place_y)
		):
			return {}
		places[cell] = {
			"success": place_success,
			"weighted_x": place_x,
			"weighted_y": place_y,
		}
	_trim_pending_places(places, p_max_familiarity_records)
	return {
		"owner_id": owner_id,
		"success": success,
		"weighted_x": weighted_x,
		"weighted_y": weighted_y,
		"family_id": family_id,
		"group_id": group_id,
		"places": places,
	}


func _parse_world_rect(p_raw: Variant) -> Rect2:
	if typeof(p_raw) != TYPE_ARRAY:
		return Rect2(INF, INF, INF, INF)
	var values: Array = p_raw
	if values.size() != 4:
		return Rect2(INF, INF, INF, INF)
	return Rect2(
		float(values[0]),
		float(values[1]),
		float(values[2]),
		float(values[3])
	)


func _parse_cell(p_raw: Variant) -> Vector2i:
	if typeof(p_raw) != TYPE_ARRAY:
		return Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
	var values: Array = p_raw
	if values.size() != 2:
		return Vector2i(0x7FFFFFFF, 0x7FFFFFFF)
	return Vector2i(int(values[0]), int(values[1]))
