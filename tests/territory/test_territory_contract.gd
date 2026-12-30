extends SceneTree

const PlaceFamiliarityScript = preload("res://src/ecology/territory/place_familiarity.gd")
const TerritoryStateScript = preload("res://src/ecology/territory/territory_state.gd")
const TerritorySystemScript = preload("res://src/ecology/territory/territory_system.gd")

var _passed: int = 0
var _failures: int = 0


func _initialize() -> void:
	var tests: Array[String] = [
		"_test_home_growth_and_queries",
		"_test_overlap_precedence_and_ties",
		"_test_territory_decay",
		"_test_familiarity_repetition_and_decay",
		"_test_familiarity_eviction_and_owner_bounds",
		"_test_deterministic_batching_and_queries",
		"_test_thousand_owner_local_queries",
		"_test_plain_data_round_trip",
		"_test_invalid_and_non_finite_inputs",
	]
	for test_name: String in tests:
		var result: Variant = call(test_name)
		if result != true:
			_failures += 1
			push_error("FAIL: " + test_name + " did not complete")

	print(
		"Territory contract: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)


func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
		return
	_failures += 1
	push_error("FAIL: " + p_label)


func _new_system(
	p_world_size: float = 128.0,
	p_bucket_size: float = 8.0,
	p_max_owners: int = 100,
	p_update_interval: float = 1.0,
	p_max_batch_updates: int = 64,
	p_max_familiarity: int = 32
) -> TerritorySystemScript:
	return TerritorySystemScript.new(
		Rect2(0.0, 0.0, p_world_size, p_world_size),
		p_bucket_size,
		p_max_owners,
		p_update_interval,
		p_max_batch_updates,
		p_max_familiarity,
		1.0,
		16.0
	)


func _test_home_growth_and_queries() -> bool:
	var system: TerritorySystemScript = _new_system()
	var home: Vector2 = Vector2(24.0, 24.0)
	_check(system.is_valid(), "territory system accepts a finite world rectangle")
	_check(
		system.queue_successful_visit(7, home, 1.0, 12, 30),
		"successful visits queue a deterministic owner claim"
	)
	_check(
		system.advance(0.5) == 0,
		"queued claims wait for the configured owner cadence"
	)
	_check(
		system.flush_pending_updates() == 1,
		"explicit batch flush processes one pending owner"
	)

	var state: TerritoryStateScript = system.get_owner_state(7)
	_check(
		state != null
		and state.owner_id == 7
		and state.family_id == 12
		and state.group_id == 30,
		"territory retains individual, family and group identity"
	)
	_check(
		state.has_active_claim()
		and system.is_home(7, home)
		and system.distance_from_home(7, home) == 0.0,
		"first successful visit establishes a queryable home"
	)
	var initial_radius: float = state.radius
	var initial_strength: float = state.claim_strength
	_check(
		system.queue_successful_visit(7, home, 1.5),
		"repeated productive visits can be queued"
	)
	system.flush_pending_updates()
	_check(
		state.radius > initial_radius
		and state.claim_strength > initial_strength
		and state.visit_count == 2,
		"successful visits grow radius and claim strength deterministically"
	)
	_check(
		system.influence_at_position(home, 7) > 0.0
		and system.get_familiarity_at(7, home) > 0.0,
		"territory influence and place familiarity are separately queryable"
	)
	_check(
		system.includes_position(7, home + Vector2(state.radius - 0.01, 0.0))
		and system.is_edge(7, home + Vector2(state.radius - 0.01, 0.0)),
		"territory edge state is exposed separately from home and inside"
	)
	_check(
		not system.includes_position(
			7,
			home + Vector2(state.radius + 0.01, 0.0)
		),
		"positions beyond the claim radius are outside"
	)
	return true


func _test_overlap_precedence_and_ties() -> bool:
	var precedence: TerritorySystemScript = _new_system()
	_check(
		precedence.apply_successful_visit_immediately(
			1,
			Vector2(20.0, 20.0),
			1.0
		),
		"immediate claim API commits the weaker overlap"
	)
	_check(
		precedence.apply_successful_visit_immediately(
			99,
			Vector2(20.0, 20.0),
			2.0
		),
		"immediate claim API commits the stronger overlap"
	)
	_check(
		precedence.strongest_owner_at(Vector2(20.0, 20.0)) == 99,
		"strongest influence wins even when the owner ID is higher"
	)
	_check(
		precedence.influence_at_position(Vector2(20.0, 20.0), 99)
		> precedence.influence_at_position(Vector2(20.0, 20.0), 1),
		"influence query exposes per-owner overlap scores"
	)

	var tied: TerritorySystemScript = _new_system()
	tied.apply_successful_visit_immediately(40, Vector2(30.0, 30.0), 1.0)
	tied.apply_successful_visit_immediately(3, Vector2(30.0, 30.0), 1.0)
	_check(
		tied.strongest_owner_at(Vector2(30.0, 30.0)) == 3,
		"equal overlap scores use the lowest stable owner ID"
	)
	_check(
		tied.strongest_owner_at(Vector2(30.0, 30.0)) == 3,
		"overlap tie result is stable across repeated queries"
	)
	var nearby: Array[Dictionary] = tied.query_nearby_claims(
		Vector2(30.0, 30.0),
		2.0
	)
	_check(
		nearby.size() == 2
		and int(nearby[0].get("owner_id", -1)) == 3
		and int(nearby[1].get("owner_id", -1)) == 40,
		"nearby claims sort exact distance ties by owner ID"
	)
	return true


func _test_territory_decay() -> bool:
	var system: TerritorySystemScript = _new_system()
	var home: Vector2 = Vector2(40.0, 40.0)
	system.apply_successful_visit_immediately(5, home, 1.0)
	var state: TerritoryStateScript = system.get_owner_state(5)
	var initial_strength: float = state.claim_strength
	var initial_radius: float = state.radius
	var initial_familiarity: float = state.familiarity
	var initial_place_familiarity: float = state.get_place_familiarity(home)

	_check(system.advance(10.0, 1) == 1, "due territory updates use bounded batches")
	_check(
		state.claim_strength < initial_strength
		and state.confidence < 0.24
		and state.radius < initial_radius
		and state.familiarity < initial_familiarity,
		"simulation delta deterministically decays the claim and home state"
	)
	_check(
		state.get_place_familiarity(home) < initial_place_familiarity,
		"simulation delta deterministically decays place familiarity"
	)
	var profile: Dictionary = system.get_instrumentation()
	_check(
		int(profile.get("decay_operations", 0)) == 1
		and int(profile.get("total_updates", 0)) == 2,
		"instrumentation distinguishes claims, batched updates and decay operations"
	)
	system.advance(100.0, 1)
	_check(
		state.claim_strength == 0.0
		and state.influence_at(home) == 0.0
		and not state.is_active(),
		"decay safely removes influence without deleting the owner record"
	)
	return true


func _test_familiarity_repetition_and_decay() -> bool:
	var system: TerritorySystemScript = _new_system()
	var place: Vector2 = Vector2(8.25, 12.25)
	system.queue_successful_visit(11, place, 1.0)
	system.flush_pending_updates()
	var state: TerritoryStateScript = system.get_owner_state(11)
	var first_value: float = system.get_familiarity_at(11, place)
	var first_count: int = state.place_familiarity.get_record_count()

	system.queue_successful_visit(
		11,
		Vector2(8.75, 12.75),
		1.0
	)
	system.flush_pending_updates()
	_check(
		state.place_familiarity.get_record_count() == first_count,
		"repeated visits in the same familiarity cell merge rather than append"
	)
	_check(
		system.get_familiarity_at(11, place) > first_value,
		"repeated successful visits increase familiarity in the same cell"
	)
	system.queue_successful_visit(11, Vector2(10.25, 12.25), 1.0)
	system.flush_pending_updates()
	_check(
		state.place_familiarity.get_record_count() == 2,
		"different familiarity cells remain independently queryable"
	)

	var before_decay: float = system.get_familiarity_at(11, place)
	system.advance(1.0, 1)
	_check(
		system.get_familiarity_at(11, place) < before_decay,
		"place familiarity falls gradually during batched decay"
	)
	_check(
		system.get_familiarity_at(999, place) == 0.0
		and system.get_familiarity_at(11, Vector2(NAN, 0.0)) == 0.0,
		"missing owners and invalid positions return zero familiarity"
	)
	return true


func _test_familiarity_eviction_and_owner_bounds() -> bool:
	var system: TerritorySystemScript = _new_system(
		64.0,
		8.0,
		3,
		1.0,
		8,
		4
	)
	for place_index in range(12):
		var place: Vector2 = Vector2(
			2.0 + float(place_index) * 3.0,
			8.0
		)
		_check(
			system.queue_successful_visit(1, place, 0.25),
			"bounded familiarity accepts successful visit %d" % place_index
		)
		system.flush_pending_updates()

	var state: TerritoryStateScript = system.get_owner_state(1)
	_check(
		state.place_familiarity.get_record_count() == 4,
		"familiarity eviction preserves the configured per-owner limit"
	)
	_check(
		state.place_familiarity.capture_state().get("records", []).size() == 4,
		"plain familiarity capture never exposes excess records"
	)
	_check(
		system.apply_successful_visit_immediately(
			2,
			Vector2(30.0, 30.0),
			1.0
		)
		and system.apply_successful_visit_immediately(
			3,
			Vector2(40.0, 40.0),
			1.0
		),
		"system accepts owners up to its configured capacity"
	)
	_check(
		not system.apply_successful_visit_immediately(
			4,
			Vector2(50.0, 50.0),
			1.0
		)
		and system.get_owner_count() == 3,
		"owner capacity remains bounded by the single record per owner"
	)
	return true


func _test_deterministic_batching_and_queries() -> bool:
	var first: TerritorySystemScript = _new_system()
	var second: TerritorySystemScript = _new_system()

	first.queue_successful_visit(20, Vector2(20.0, 20.0), 1.0)
	first.queue_successful_visit(4, Vector2(20.0, 20.0), 1.0)
	second.queue_successful_visit(4, Vector2(20.0, 20.0), 1.0)
	second.queue_successful_visit(20, Vector2(20.0, 20.0), 1.0)
	first.flush_pending_updates()
	second.flush_pending_updates()
	first.queue_successful_visit(4, Vector2(21.0, 20.0), 1.0)
	second.queue_successful_visit(4, Vector2(21.0, 20.0), 1.0)
	first.flush_pending_updates()
	second.flush_pending_updates()
	first.advance(4.0, 1)
	second.advance(4.0, 1)
	first.advance(4.0, 1)
	second.advance(4.0, 1)

	_check(
		_canonical(first.capture_state()) == _canonical(second.capture_state()),
		"global insertion order does not change canonical territory state"
	)
	_check(
		_canonical(first.query_nearby_claims(Vector2(20.0, 20.0), 4.0))
		== _canonical(
			second.query_nearby_claims(Vector2(20.0, 20.0), 4.0)
		),
		"nearby claim output is deterministic and independent of dictionary order"
	)
	_check(
		first.strongest_owner_at(Vector2(20.0, 20.0))
		== second.strongest_owner_at(Vector2(20.0, 20.0)),
		"strongest-owner query is deterministic across equivalent systems"
	)
	return true


func _test_thousand_owner_local_queries() -> bool:
	var system: TerritorySystemScript = _new_system(
		512.0,
		8.0,
		1000,
		1.0,
		1000,
		32
	)
	var all_queued: bool = true
	for owner_index in range(1000):
		var position: Vector2 = Vector2(
			0.5 + float(owner_index % 32) * 16.0,
			0.5 + float(owner_index / 32) * 16.0
		)
		all_queued = (
			system.queue_successful_visit(owner_index, position, 1.0)
			and all_queued
		)
	_check(all_queued, "1000-owner smoke queues all bounded owner claims")
	_check(
		not system.queue_successful_visit(
			1000,
			Vector2(511.0, 511.0),
			1.0
		),
		"hard owner capacity rejects the 1001st owner"
	)
	_check(
		system.flush_pending_updates() == 1000
		and system.get_owner_count() == 1000,
		"one owner update batch can process exactly 1000 bounded records"
	)
	system.reset_instrumentation()
	var local_position: Vector2 = Vector2(448.5, 240.5)
	_check(
		system.strongest_owner_at(local_position) >= 0,
		"1000-owner spatial index resolves the local strongest owner"
	)
	var profile: Dictionary = system.get_instrumentation()
	_check(
		int(profile.get("last_query_candidate_visits", 1001)) <= 2,
		"local strongest query visits only its coarse spatial bucket"
	)
	system.query_nearby_claims(local_position, 4.0)
	profile = system.get_instrumentation()
	_check(
		int(profile.get("last_query_candidate_visits", 1001)) <= 4,
		"nearby query candidate visits remain local instead of scanning 1000 owners"
	)
	_check(
		int(profile.get("query_candidate_visits", 0))
		<= int(profile.get("query_count", 0)) * 4,
		"aggregate query work remains bounded by local candidates, not all-pairs owners"
	)
	_check(
		system.advance(1.0, 1000) == 1000,
		"1000-owner update smoke remains one bounded pass through owner records"
	)
	return true


func _test_plain_data_round_trip() -> bool:
	var system: TerritorySystemScript = _new_system()
	system.apply_successful_visit_immediately(
		8,
		Vector2(16.0, 18.0),
		1.5,
		2,
		5
	)
	system.queue_successful_visit(
		9,
		Vector2(22.0, 18.0),
		0.75,
		2,
		5
	)
	system.advance(0.25, 1)
	var state: TerritoryStateScript = system.get_owner_state(8)
	_check(
		state is RefCounted
		and state.get_script().get_instance_base_type() == &"RefCounted",
		"individual territory state contains no scene or Node dependency"
	)

	var state_json: String = JSON.stringify(
		state.capture_state(),
		"",
		false,
		true
	)
	var parsed_state: Variant = JSON.parse_string(state_json)
	var state_restored: TerritoryStateScript = TerritoryStateScript.new()
	_check(
		typeof(parsed_state) == TYPE_DICTIONARY
		and state_restored.restore_state(parsed_state as Dictionary),
		"individual territory state restores from JSON-compatible plain data"
	)
	_check(
		_canonical(state.capture_state())
		== _canonical(state_restored.capture_state()),
		"individual territory round-trip preserves every domain field"
	)

	var system_json: String = JSON.stringify(
		system.capture_state(),
		"",
		false,
		true
	)
	var parsed_system: Variant = JSON.parse_string(system_json)
	var restored: TerritorySystemScript = TerritorySystemScript.new()
	_check(
		typeof(parsed_system) == TYPE_DICTIONARY
		and restored.restore_state(parsed_system as Dictionary),
		"shared territory system restores from JSON-compatible plain data"
	)
	_check(
		_canonical(system.capture_state())
		== _canonical(restored.capture_state()),
		"shared round-trip preserves configuration, indexes' state, pending claims and instrumentation"
	)
	system.flush_pending_updates()
	restored.flush_pending_updates()
	_check(
		_canonical(system.capture_state())
		== _canonical(restored.capture_state()),
		"restored pending claims resume with identical batched output"
	)
	return true


func _test_invalid_and_non_finite_inputs() -> bool:
	var invalid_config: TerritorySystemScript = TerritorySystemScript.new(
		Rect2(0.0, 0.0, NAN, 10.0),
		1.0
	)
	_check(
		not invalid_config.is_valid()
		and not invalid_config.queue_successful_visit(
			1,
			Vector2(1.0, 1.0),
			1.0
		),
		"invalid world configuration is rejected before state creation"
	)

	var system: TerritorySystemScript = _new_system()
	_check(
		not system.queue_successful_visit(-1, Vector2(1.0, 1.0), 1.0)
		and not system.queue_successful_visit(
			1,
			Vector2(NAN, 1.0),
			1.0
		)
		and not system.queue_successful_visit(
			1,
			Vector2(1.0, 1.0),
			INF
		)
		and not system.queue_successful_visit(
			1,
			Vector2(1.0, 1.0),
			1.0,
			-2,
			-1
		),
		"invalid owner, position, success and identity inputs are rejected"
	)
	_check(
		system.advance(NAN) == 0
		and system.advance(-1.0) == 0
		and system.strongest_owner_at(Vector2(INF, 0.0)) == -1
		and system.influence_at_position(Vector2(NAN, 0.0)) == 0.0,
		"non-finite simulation and query inputs fail safely"
	)
	_check(
		not is_finite(system.distance_from_home(999, Vector2(1.0, 1.0)))
		and system.query_nearby_claims(
			Vector2(NAN, 0.0),
			5.0
		).is_empty(),
		"invalid and absent owner queries return empty sentinel values"
	)

	var familiarity: PlaceFamiliarityScript = PlaceFamiliarityScript.new(1)
	_check(
		not familiarity.record_successful_visit(Vector2(NAN, 0.0), 1.0)
		and not familiarity.record_successful_visit(Vector2.ZERO, NAN)
		and familiarity.decay(NAN) == 0
		and familiarity.get_record_count() == 0,
		"individual familiarity rejects invalid values without mutating state"
	)
	var state: TerritoryStateScript = TerritoryStateScript.new(1)
	_check(
		not state.record_successful_visit(Vector2(INF, 0.0), 1.0)
		and state.decay(NAN) == 0
		and state.visit_count == 0,
		"individual territory rejects invalid values without mutating state"
	)

	system.apply_successful_visit_immediately(1, Vector2(12.0, 12.0), 1.0)
	var before_invalid_restore: String = _canonical(system.capture_state())
	var invalid_restore: Dictionary = system.capture_state()
	invalid_restore["world_rect"] = [0.0, 0.0, NAN, 20.0]
	_check(
		not system.restore_state(invalid_restore)
		and _canonical(system.capture_state()) == before_invalid_restore,
		"invalid shared restore is atomic and leaves the valid system unchanged"
	)
	var invalid_state_restore: Dictionary = state.capture_state()
	invalid_state_restore["anchor"] = [NAN, 0.0]
	_check(
		not state.restore_state(invalid_state_restore),
		"invalid individual restore is rejected"
	)
	return true


func _canonical(p_value: Variant) -> String:
	return JSON.stringify(p_value, "", false, true)
