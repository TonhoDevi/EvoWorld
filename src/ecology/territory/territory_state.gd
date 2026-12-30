class_name TerritoryState
extends RefCounted

const PlaceFamiliarityScript = preload("res://src/ecology/territory/place_familiarity.gd")
const STATE_SCHEMA: int = 1
const DEFAULT_MAX_RADIUS: float = 16.0
const INITIAL_RADIUS: float = 1.5
const MIN_ACTIVE_RADIUS: float = 0.25
const RADIUS_GROWTH_PER_SUCCESS: float = 0.65
const RADIUS_DECAY_PER_SECOND: float = 0.012
const CONFIDENCE_DECAY_PER_SECOND: float = 0.003
const CLAIM_DECAY_PER_SECOND: float = 0.018
const TERRITORY_FAMILIARITY_DECAY_PER_SECOND: float = 0.008
const HOME_RADIUS_RATIO: float = 0.20
const EDGE_WIDTH_RATIO: float = 0.12
const MAX_SUCCESS_VALUE: float = 16.0

enum HomeZone {
	OUTSIDE,
	EDGE,
	INSIDE,
	HOME,
}

var owner_id: int = 0
var family_id: int = -1
var group_id: int = -1
var anchor: Vector2 = Vector2.ZERO
var radius: float = 0.0
var confidence: float = 0.0
var claim_strength: float = 0.0
var familiarity: float = 0.0
var last_update: float = 0.0
var visit_count: int = 0
var successful_value: float = 0.0
var has_claim: bool = false
var max_radius: float = DEFAULT_MAX_RADIUS
var place_familiarity: PlaceFamiliarityScript = null


func _init(
	p_owner_id: int = 0,
	p_familiarity_cell_size: float = PlaceFamiliarityScript.DEFAULT_CELL_SIZE,
	p_max_familiarity_records: int = PlaceFamiliarityScript.DEFAULT_MAX_RECORDS,
	p_max_radius: float = DEFAULT_MAX_RADIUS
) -> void:
	owner_id = maxi(p_owner_id, 0)
	max_radius = (
		p_max_radius
		if is_finite(p_max_radius) and p_max_radius > 0.0
		else DEFAULT_MAX_RADIUS
	)
	place_familiarity = PlaceFamiliarityScript.new(
		owner_id,
		p_familiarity_cell_size,
		p_max_familiarity_records
	)


func set_identity(p_family_id: int = -1, p_group_id: int = -1) -> bool:
	if (
		(p_family_id < -1)
		or (p_group_id < -1)
	):
		return false
	family_id = p_family_id
	group_id = p_group_id
	return true


func set_max_radius(p_max_radius: float) -> bool:
	if not is_finite(p_max_radius) or p_max_radius <= 0.0:
		return false
	max_radius = p_max_radius
	radius = minf(radius, max_radius)
	return true


func apply_successful_claim(
	p_position: Vector2,
	p_success: float = 1.0,
	p_simulation_time: float = 0.0,
	p_record_place_familiarity: bool = true
) -> bool:
	if not _is_valid_success(p_position, p_success, p_simulation_time):
		return false

	var gain: float = minf(p_success, MAX_SUCCESS_VALUE)
	if not has_claim:
		anchor = p_position
		radius = minf(INITIAL_RADIUS, max_radius)
		claim_strength = clampf(0.22 + 0.08 * gain, 0.0, 1.0)
		confidence = clampf(0.18 + 0.06 * gain, 0.0, 1.0)
		familiarity = clampf(0.15 + 0.08 * gain, 0.0, 1.0)
		has_claim = true
	else:
		var anchor_shift: float = clampf(0.04 + 0.018 * gain, 0.0, 0.24)
		anchor = anchor.lerp(p_position, anchor_shift)
		radius = minf(
			max_radius,
			maxf(radius, MIN_ACTIVE_RADIUS)
			+ RADIUS_GROWTH_PER_SUCCESS * gain
		)
		claim_strength = clampf(
			claim_strength
			+ (1.0 - claim_strength) * minf(0.10 * gain, 0.60),
			0.0,
			1.0
		)
		confidence = clampf(
			confidence
			+ (1.0 - confidence) * minf(0.07 * gain, 0.45),
			0.0,
			1.0
		)
		familiarity = clampf(
			familiarity
			+ (1.0 - familiarity) * minf(0.09 * gain, 0.50),
			0.0,
			1.0
		)

	visit_count += 1
	successful_value = minf(
		MAX_SUCCESS_VALUE * float(PlaceFamiliarityScript.MAX_CONFIGURED_RECORDS),
		successful_value + gain
	)
	last_update = p_simulation_time
	if p_record_place_familiarity:
		return place_familiarity.record_successful_visit(
			p_position,
			gain,
			p_simulation_time
		)
	return true


func record_successful_visit(
	p_position: Vector2,
	p_success: float = 1.0,
	p_simulation_time: float = 0.0
) -> bool:
	return apply_successful_claim(
		p_position,
		p_success,
		p_simulation_time,
		true
	)


func record_place_success(
	p_position: Vector2,
	p_success: float = 1.0,
	p_simulation_time: float = 0.0
) -> bool:
	return place_familiarity.record_successful_visit(
		p_position,
		p_success,
		p_simulation_time
	)


func decay(p_delta: float) -> int:
	if not is_finite(p_delta) or p_delta < 0.0:
		return 0
	if p_delta <= 0.0:
		return 0

	claim_strength = maxf(
		claim_strength - CLAIM_DECAY_PER_SECOND * p_delta,
		0.0
	)
	confidence = maxf(
		confidence - CONFIDENCE_DECAY_PER_SECOND * p_delta,
		0.0
	)
	familiarity = maxf(
		familiarity - TERRITORY_FAMILIARITY_DECAY_PER_SECOND * p_delta,
		0.0
	)
	radius = maxf(radius - RADIUS_DECAY_PER_SECOND * p_delta, 0.0)
	last_update += p_delta
	return 1 + place_familiarity.decay(p_delta)


func advance(p_delta: float) -> int:
	return decay(p_delta)


func influence_at(p_position: Vector2) -> float:
	if not is_active() or not _is_finite_position(p_position):
		return 0.0
	var distance: float = p_position.distance_to(anchor)
	if distance > radius:
		return 0.0

	var radial_falloff: float = clampf(
		1.0 - distance / maxf(radius, 0.0000001),
		0.0,
		1.0
	)
	var place_memory: float = place_familiarity.familiarity_at(p_position)
	var memory_factor: float = (
		0.35 + 0.40 * familiarity + 0.25 * place_memory
	)
	return clampf(
		claim_strength * confidence * memory_factor * radial_falloff,
		0.0,
		1.0
	)


func get_influence(p_position: Vector2) -> float:
	return influence_at(p_position)


func home_zone_at(p_position: Vector2) -> HomeZone:
	if not is_active() or not _is_finite_position(p_position):
		return HomeZone.OUTSIDE

	var distance: float = p_position.distance_to(anchor)
	if distance > radius:
		return HomeZone.OUTSIDE
	var home_radius: float = minf(
		maxf(radius * HOME_RADIUS_RATIO, 0.001),
		maxf(radius, 0.001)
	)
	if distance <= home_radius:
		return HomeZone.HOME
	var edge_start: float = radius * (1.0 - EDGE_WIDTH_RATIO)
	if distance >= edge_start:
		return HomeZone.EDGE
	return HomeZone.INSIDE


func is_home(p_position: Vector2) -> bool:
	return home_zone_at(p_position) == HomeZone.HOME


func is_inside(p_position: Vector2) -> bool:
	var zone: HomeZone = home_zone_at(p_position)
	return zone == HomeZone.INSIDE or zone == HomeZone.HOME


func includes(p_position: Vector2) -> bool:
	return home_zone_at(p_position) != HomeZone.OUTSIDE


func distance_from_home(p_position: Vector2) -> float:
	if not has_claim or not _is_finite_position(p_position):
		return INF
	return p_position.distance_to(anchor)


func get_place_familiarity(p_position: Vector2) -> float:
	return place_familiarity.familiarity_at(p_position)


func is_active() -> bool:
	return (
		has_claim
		and radius > 0.0
		and claim_strength > 0.0
		and confidence > 0.0
	)


func has_active_claim() -> bool:
	return is_active()


func capture_state() -> Dictionary:
	return {
		"schema": STATE_SCHEMA,
		"owner_id": owner_id,
		"family_id": family_id,
		"group_id": group_id,
		"anchor": [anchor.x, anchor.y],
		"radius": radius,
		"confidence": confidence,
		"claim_strength": claim_strength,
		"familiarity": familiarity,
		"last_update": last_update,
		"visit_count": visit_count,
		"successful_value": successful_value,
		"has_claim": has_claim,
		"max_radius": max_radius,
		"place_familiarity": place_familiarity.capture_state(),
	}


func capture_data() -> Dictionary:
	return capture_state()


func to_dictionary() -> Dictionary:
	return capture_state()


func restore_state(p_data: Dictionary) -> bool:
	if int(p_data.get("schema", 0)) != STATE_SCHEMA:
		return false

	var raw_anchor: Variant = p_data.get("anchor", null)
	var restored_anchor: Vector2 = _parse_position(raw_anchor)
	var restored_owner_id: int = int(p_data.get("owner_id", -1))
	var restored_family_id: int = int(p_data.get("family_id", -1))
	var restored_group_id: int = int(p_data.get("group_id", -1))
	var restored_radius: float = float(p_data.get("radius", NAN))
	var restored_confidence: float = float(p_data.get("confidence", NAN))
	var restored_strength: float = float(p_data.get("claim_strength", NAN))
	var restored_familiarity: float = float(p_data.get("familiarity", NAN))
	var restored_last_update: float = float(p_data.get("last_update", NAN))
	var restored_visit_count: int = int(p_data.get("visit_count", -1))
	var restored_successful_value: float = float(
		p_data.get("successful_value", NAN)
	)
	var restored_max_radius: float = float(p_data.get("max_radius", NAN))
	var restored_has_claim: bool = bool(p_data.get("has_claim", false))
	var raw_place_familiarity: Variant = p_data.get("place_familiarity", null)
	if (
		restored_owner_id < 0
		or restored_family_id < -1
		or restored_group_id < -1
		or not _is_finite_position(restored_anchor)
		or not is_finite(restored_radius)
		or restored_radius < 0.0
		or not is_finite(restored_max_radius)
		or restored_max_radius <= 0.0
		or restored_radius > restored_max_radius
		or not _is_normalized(restored_confidence)
		or not _is_normalized(restored_strength)
		or not _is_normalized(restored_familiarity)
		or not is_finite(restored_last_update)
		or restored_last_update < 0.0
		or restored_visit_count < 0
		or not is_finite(restored_successful_value)
		or restored_successful_value < 0.0
		or typeof(raw_place_familiarity) != TYPE_DICTIONARY
	):
		return false

	var restored_place: PlaceFamiliarityScript = PlaceFamiliarityScript.new()
	if not restored_place.restore_state(raw_place_familiarity as Dictionary):
		return false
	if restored_place.owner_id != restored_owner_id:
		return false

	owner_id = restored_owner_id
	family_id = restored_family_id
	group_id = restored_group_id
	anchor = restored_anchor
	radius = restored_radius
	confidence = restored_confidence
	claim_strength = restored_strength
	familiarity = restored_familiarity
	last_update = restored_last_update
	visit_count = restored_visit_count
	successful_value = restored_successful_value
	has_claim = restored_has_claim
	max_radius = restored_max_radius
	place_familiarity = restored_place
	return true


func restore_data(p_data: Dictionary) -> bool:
	return restore_state(p_data)


func from_dictionary(p_data: Dictionary) -> bool:
	return restore_state(p_data)


func reset(p_owner_id: int = owner_id) -> void:
	owner_id = maxi(p_owner_id, 0)
	family_id = -1
	group_id = -1
	anchor = Vector2.ZERO
	radius = 0.0
	confidence = 0.0
	claim_strength = 0.0
	familiarity = 0.0
	last_update = 0.0
	visit_count = 0
	successful_value = 0.0
	has_claim = false
	place_familiarity = PlaceFamiliarityScript.new(
		owner_id,
		place_familiarity.cell_size,
		place_familiarity.max_records
	)


func _is_valid_success(
	p_position: Vector2,
	p_success: float,
	p_simulation_time: float
) -> bool:
	return (
		_is_finite_position(p_position)
		and is_finite(p_success)
		and p_success > 0.0
		and is_finite(p_simulation_time)
		and p_simulation_time >= 0.0
	)


func _is_finite_position(p_position: Vector2) -> bool:
	return is_finite(p_position.x) and is_finite(p_position.y)


func _is_normalized(p_value: float) -> bool:
	return is_finite(p_value) and p_value >= 0.0 and p_value <= 1.0


func _parse_position(p_raw: Variant) -> Vector2:
	if typeof(p_raw) != TYPE_ARRAY:
		return Vector2(INF, INF)
	var values: Array = p_raw
	if values.size() != 2:
		return Vector2(INF, INF)
	return Vector2(float(values[0]), float(values[1]))
