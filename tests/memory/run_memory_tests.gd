extends SceneTree

const MemoryTypesScript = preload("res://src/creatures/memory/memory_types.gd")
const MemoryRecordScript = preload("res://src/creatures/memory/memory_record.gd")
const MemoryStoreScript = preload("res://src/creatures/memory/memory_store.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	var tests: Array[String] = [
		"_test_contract_kinds_and_capacity",
		"_test_same_target_merges_deterministically",
		"_test_eviction_is_deterministic",
		"_test_decay_uses_simulation_delta",
		"_test_action_outcomes_and_danger",
		"_test_query_distance_and_staleness",
		"_test_capacity_stays_fixed_under_stress",
		"_test_plain_data_roundtrip",
		"_test_same_inputs_have_same_output",
		"_test_thousand_creature_repeated_update_smoke",
		"_test_numeric_and_invalid_position_boundaries",
	]
	for test_name: String in tests:
		var result: Variant = call(test_name)
		if result != true:
			_failures += 1
			push_error("FAIL: " + test_name + " did not complete")

	print("Memory contract: %d passed, %d failures" % [_passed, _failures])
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
		return
	_failures += 1
	push_error("FAIL: " + p_label)

func _test_contract_kinds_and_capacity() -> bool:
	var store: MemoryStoreScript = MemoryStoreScript.new()
	_check(store.get_capacity() == 12, "memory capacity defaults to 12")
	_check(
		MemoryStoreScript.new(0).get_capacity() == 1
		and MemoryStoreScript.new(99).get_capacity() == 16,
		"memory capacity clamps to one through the hard maximum of 16"
	)
	_check(
		MemoryTypesScript.MemoryKind.FAMILY == 5
		and MemoryTypesScript.MemoryKind.FRIENDLY == 6
		and MemoryTypesScript.MemoryKind.HOSTILE == 7,
		"memory kind identifiers are stable and explicit"
	)

	var supported_names: Array[StringName] = []
	var all_supported: bool = true
	for kind_id in range(MemoryTypesScript.KIND_COUNT):
		var record_id: int = store.remember(
			kind_id,
			Vector2(float(kind_id * 10), float(kind_id * 3)),
			kind_id + 100
		)
		supported_names.append(MemoryTypesScript.kind_name(kind_id))
		if record_id <= 0 or store.query_best(kind_id) == null:
			all_supported = false
	_check(all_supported, "all required memory kinds can be stored and recalled")
	_check(
		supported_names == [
			&"food",
			&"water",
			&"shelter",
			&"danger",
			&"mate",
			&"family",
			&"friendly",
			&"hostile",
		],
		"memory kinds have stable readable names"
	)
	return true

func _test_same_target_merges_deterministically() -> bool:
	var store: MemoryStoreScript = MemoryStoreScript.new(4)
	var first_id: int = store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(4.0, 5.0),
		null,
		0.40,
		0.30,
		0.35,
		0.95
	)
	var original_record: MemoryRecordScript = store.get_record(first_id)
	var original_instance_id: int = original_record.get_instance_id()
	var second_id: int = store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(4.02, 5.01),
		null,
		0.80,
		0.70,
		0.60,
		0.55
	)
	_check(
		first_id == second_id
		and store.active_record_count() == 1
		and original_record.get_instance_id() == original_instance_id,
		"same kind and near position merge into a reused stable slot"
	)
	_check(
		is_equal_approx(original_record.confidence, 0.80)
		and is_equal_approx(original_record.strength, 0.70)
		and is_equal_approx(original_record.usefulness, 0.60)
		and is_equal_approx(original_record.safety, 0.55),
		"merge keeps strongest evidence and conservative safety"
	)

	var friend_id: int = store.remember(
		MemoryTypesScript.MemoryKind.FRIENDLY,
		Vector2(1.0, 1.0),
		42
	)
	var moved_id: int = store.remember(
		MemoryTypesScript.MemoryKind.FRIENDLY,
		Vector2(20.0, 20.0),
		42,
		0.90
	)
	_check(
		friend_id == moved_id
		and store.get_record(friend_id).position == Vector2(20.0, 20.0)
		and store.active_record_count() == 2,
		"stable creature target merges even when its position changes"
	)
	_check(
		store.remember(
			MemoryTypesScript.MemoryKind.FRIENDLY,
			Vector2(20.0, 20.0),
			43
		) != friend_id
		and store.active_record_count() == 3,
		"different creature IDs never merge by coincident position"
	)

	var left: MemoryStoreScript = MemoryStoreScript.new(6)
	var right: MemoryStoreScript = MemoryStoreScript.new(6)
	_merge_sequence(left)
	_merge_sequence(right)
	_check(
		_json(left.to_dictionary()) == _json(right.to_dictionary()),
		"the same merge sequence produces the same IDs and record data"
	)
	return true

func _test_eviction_is_deterministic() -> bool:
	var left: MemoryStoreScript = MemoryStoreScript.new(2)
	var right: MemoryStoreScript = MemoryStoreScript.new(2)
	_apply_eviction_sequence(left)
	_apply_eviction_sequence(right)
	_check(
		_json(left.to_dictionary()) == _json(right.to_dictionary()),
		"equal full stores evict the same slot for equal inputs"
	)

	var strong_id: int = left.remember(
		MemoryTypesScript.MemoryKind.MATE,
		Vector2(-50.0, 0.0),
		null,
		0.95,
		0.90,
		0.95,
		1.0
	)
	var weak_id: int = left.remember(
		MemoryTypesScript.MemoryKind.MATE,
		Vector2(50.0, 0.0),
		null,
		0.10,
		0.10,
		0.10,
		1.0
	)
	var replacement_id: int = left.remember(
		MemoryTypesScript.MemoryKind.FAMILY,
		Vector2(0.0, 50.0),
		null,
		0.80,
		0.80,
		0.80,
		1.0
	)
	_check(
		left.active_record_count() == 2
		and left.get_record(replacement_id) != null,
		"replacement reuses a bounded slot instead of growing storage"
	)
	_check(
		(
			left.get_record(strong_id) != null
			or weak_id != strong_id
		)
		and left.get_last_update_visit_count() == 2,
		"full-store update cost remains capped at the configured capacity"
	)

	var tied: MemoryStoreScript = MemoryStoreScript.new(2)
	var oldest_id: int = tied.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(1.0, 0.0),
		null,
		0.50,
		0.50,
		0.50,
		0.50
	)
	var newest_id: int = tied.remember(
		MemoryTypesScript.MemoryKind.WATER,
		Vector2(2.0, 0.0),
		null,
		0.50,
		0.50,
		0.50,
		0.50
	)
	tied.remember(
		MemoryTypesScript.MemoryKind.SHELTER,
		Vector2(3.0, 0.0),
		null,
		0.90,
		0.90,
		0.90,
		1.0
	)
	_check(
		tied.get_record(oldest_id) == null
		and tied.get_record(newest_id) != null,
		"eviction ties use stable record ID order after usefulness and confidence"
	)
	return true

func _test_decay_uses_simulation_delta() -> bool:
	var store: MemoryStoreScript = MemoryStoreScript.new(2)
	var record_id: int = store.remember(
		MemoryTypesScript.MemoryKind.WATER,
		Vector2(3.0, 4.0),
		null,
		0.12,
		0.20,
		0.30,
		0.80
	)
	var record: MemoryRecordScript = store.get_record(record_id)
	var initial_confidence: float = record.confidence
	var removed: int = store.advance_simulation(2.0)
	_check(
		removed == 0
		and is_equal_approx(record.age, 2.0)
		and record.confidence < initial_confidence
		and is_equal_approx(store.get_simulation_time(), 2.0),
		"decay advances only by the supplied simulation delta"
	)
	_check(
		record_id == store.get_record(record_id).record_id
		and store.active_record_count() == 1,
		"gradual decay retains records above the explicit threshold"
	)

	var unchanged: String = _json(store.to_dictionary())
	_check(
		store.decay(-1.0) == 0
		and store.decay(NAN) == 0
		and store.decay(INF) == 0
		and _json(store.to_dictionary()) == unchanged,
		"non-positive and non-finite simulation deltas are ignored"
	)
	_check(
		store.decay(5.1) == 1
		and store.active_record_count() == 0
		and store.get_record(record_id) == null,
		"records are removed when confidence falls below the explicit threshold"
	)

	var boundary: MemoryStoreScript = MemoryStoreScript.new(1)
	var boundary_id: int = boundary.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2.ZERO,
		null,
		MemoryStoreScript.MIN_RETAINED_CONFIDENCE + 0.001
	)
	_check(
		boundary_id > 0
		and boundary.advance_simulation(0.0999) == 0
		and boundary.active_record_count() == 1,
		"confidence exactly around the retention boundary is handled without early removal"
	)
	return true

func _test_action_outcomes_and_danger() -> bool:
	var store: MemoryStoreScript = MemoryStoreScript.new(5)
	var safe_id: int = store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(-2.0, 0.0),
		null,
		0.80,
		0.80,
		0.80,
		1.0
	)
	var risky_id: int = store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(2.0, 0.0),
		null,
		0.80,
		0.80,
		0.80,
		1.0
	)
	var dangerous_id: int = store.remember_danger(
		Vector2(2.0, 0.0),
		99,
		0.95,
		0.95
	)
	var safe_record: MemoryRecordScript = store.get_record(safe_id)
	var risky_record: MemoryRecordScript = store.get_record(risky_id)
	_check(
		safe_record.safety > risky_record.safety,
		"remembered danger lowers safety for a related remembered target"
	)
	_check(
		store.query_best(MemoryTypesScript.MemoryKind.FOOD, Vector2.ZERO)
		== safe_record,
		"recall prefers a safe candidate when confidence and distance are equal"
	)
	_check(
		store.should_avoid_position(Vector2(2.0, 0.0), null, 1.0)
		and not store.should_avoid_position(Vector2(-2.0, 0.0), null, 0.1),
		"danger can veto a nearby position without selecting a goal"
	)
	_check(
		store.should_avoid_target(Vector2(NAN, INF), 99),
		"dangerous creature IDs can be avoided independently of a stale position"
	)

	var usefulness_before: float = risky_record.usefulness
	var failures_before: int = risky_record.failures
	_check(
		store.record_failure(risky_id)
		and risky_record.failures == failures_before + 1
		and risky_record.usefulness < usefulness_before,
		"failed actions increase failure count and reduce usefulness"
	)
	var confidence_before: float = risky_record.confidence
	_check(
		store.record_success(risky_id)
		and risky_record.successes == 1
		and risky_record.confidence > confidence_before
		and risky_record.usefulness > 0.0,
		"successful actions increase confidence and usefulness"
	)
	var safety_before: float = safe_record.safety
	_check(
		store.record_danger_outcome(safe_id)
		and safe_record.safety < safety_before
		and store.should_avoid_position(safe_record.position, null, 0.1),
		"danger outcomes lower safety and make a previously safe position avoidable"
	)
	_check(
		store.get_record(dangerous_id) != null
		and not is_nan(store.get_avoidance_score(Vector2(2.0, 0.0))),
		"avoidance scores remain finite domain proposals"
	)
	return true

func _test_query_distance_and_staleness() -> bool:
	var store: MemoryStoreScript = MemoryStoreScript.new(4)
	var far_id: int = store.remember(
		MemoryTypesScript.MemoryKind.SHELTER,
		Vector2(8.0, 0.0),
		null,
		0.80,
		0.80,
		0.80,
		1.0
	)
	var near_id: int = store.remember(
		MemoryTypesScript.MemoryKind.SHELTER,
		Vector2(1.0, 0.0),
		null,
		0.80,
		0.80,
		0.80,
		1.0
	)
	var near: MemoryRecordScript = store.query_best(
		MemoryTypesScript.MemoryKind.SHELTER,
		Vector2.ZERO,
		MemoryStoreScript.NO_DISTANCE_LIMIT
	)
	_check(
		near != null and near.record_id == near_id,
		"optional distance breaks otherwise equal recall scores toward the nearer memory"
	)
	_check(
		store.query_best(
			MemoryTypesScript.MemoryKind.SHELTER,
			Vector2.ZERO,
			0.5
		) == null
		and store.get_record(far_id) != null,
		"distance limits return explicit no-memory while retaining stale candidates"
	)

	store.advance_simulation(1.0)
	_check(
		store.query_best(
			MemoryTypesScript.MemoryKind.SHELTER,
			Vector2.ZERO,
			MemoryStoreScript.NO_DISTANCE_LIMIT,
			0.0,
			0.5
		) == null
		and store.active_record_count() == 2,
		"stale-query filtering does not remove records for age alone"
	)
	_check(
		store.query_best(
			MemoryTypesScript.MemoryKind.SHELTER,
			Vector2(NAN, INF)
		) != null
		and is_finite(store.get_last_query_score()),
		"invalid optional origins safely fall back to non-distance scoring"
	)
	_check(
		store.query_best(999) == null
		and store.get_last_query_score() == 0.0,
		"unknown kinds return explicit no-memory"
	)
	return true

func _test_capacity_stays_fixed_under_stress() -> bool:
	var store: MemoryStoreScript = MemoryStoreScript.new(16)
	var slot_instances: PackedInt64Array = PackedInt64Array()
	slot_instances.resize(store.get_capacity())
	for slot in range(store.get_capacity()):
		slot_instances[slot] = store.get_record_in_slot(slot).get_instance_id()

	var early_visit_count: int = 0
	for update_index in range(10000):
		store.remember(
			update_index % MemoryTypesScript.KIND_COUNT,
			Vector2(
				float(update_index * 17 + 1),
				float((update_index % 101) * 19 + 1)
			),
			null,
			0.10 + float(update_index % 9) * 0.10,
			0.10 + float(update_index % 7) * 0.10,
			0.10 + float(update_index % 5) * 0.10,
			1.0
		)
		if update_index == 100:
			early_visit_count = store.get_last_update_visit_count()
		_check_if_bounded(store.active_record_count())

	var stable_pool: bool = true
	for slot in range(store.get_capacity()):
		if store.get_record_in_slot(slot).get_instance_id() != slot_instances[slot]:
			stable_pool = false
	_check(
		store.active_record_count() <= MemoryStoreScript.HARD_MAX_CAPACITY
		and stable_pool,
		"10000 unique updates never exceed 16 records and reuse preallocated objects"
	)
	_check(
		early_visit_count == 16
		and store.get_last_update_visit_count() == 16
		and store.get_last_query_visit_count() >= 0,
		"update visit count is independent of external history length"
	)
	_check(
		store.query_best(MemoryTypesScript.MemoryKind.FOOD) != null
		and store.get_last_query_visit_count() == 16,
		"query visit count remains bounded by the fixed pool"
	)
	_check(
		store.to_dictionary()["records"].size() == 16,
		"serialized history remains fixed at the active capacity"
	)
	return true

func _test_plain_data_roundtrip() -> bool:
	var original: MemoryStoreScript = _deterministic_store(3)
	var payload: Dictionary = original.to_dictionary()
	var encoded: String = JSON.stringify(payload, "", false, true)
	var decoded: Variant = JSON.parse_string(encoded)
	_check(
		decoded is Dictionary
		and _is_plain_json_value(decoded)
		and not encoded.contains("res://")
		and not encoded.contains("node_path"),
		"serialization contains only plain JSON-safe data"
	)

	var restored: MemoryStoreScript = MemoryStoreScript.from_dictionary(decoded)
	_check(
		restored != null
		and _json(restored.to_dictionary()) == _json(payload),
		"plain-data roundtrip preserves records, IDs, order, and clocks"
	)
	_check(
		restored.get_record(int(payload["records"][0]["record_id"])) != null
		and restored.get_record(int(payload["records"][0]["record_id"])).record_id
		== int(payload["records"][0]["record_id"]),
		"roundtrip keeps stable record IDs on preallocated slots"
	)

	var invalid_position: Dictionary = payload.duplicate(true)
	invalid_position["records"][0]["position"] = [NAN, 3.0]
	_check(
		MemoryStoreScript.from_dictionary(invalid_position) == null,
		"invalid stored positions are rejected without engine objects or crashes"
	)
	var oversized: Dictionary = payload.duplicate(true)
	oversized["capacity"] = 17
	_check(
		MemoryStoreScript.from_dictionary(oversized) == null,
		"plain-data load rejects capacity beyond the hard maximum"
	)
	return true

func _test_same_inputs_have_same_output() -> bool:
	var first: MemoryStoreScript = _deterministic_store(5)
	var second: MemoryStoreScript = _deterministic_store(5)
	_check(
		_json(first.to_dictionary()) == _json(second.to_dictionary()),
		"identical deterministic memory operations serialize identically"
	)

	var first_best: MemoryRecordScript = first.query_best(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(2.0, 2.0)
	)
	var second_best: MemoryRecordScript = second.query_best(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(2.0, 2.0)
	)
	_check(
		first_best != null
		and second_best != null
		and first_best.to_dictionary() == second_best.to_dictionary()
		and is_equal_approx(
			first.get_last_query_score(),
			second.get_last_query_score()
		),
		"same recall inputs return the same candidate and score"
	)
	return true

func _test_thousand_creature_repeated_update_smoke() -> bool:
	var stores: Array[MemoryStoreScript] = []
	stores.resize(1000)
	var initial_pool_id: int = 0
	var stable_slot_ids: PackedInt64Array = PackedInt64Array()
	stable_slot_ids.resize(1000)
	var started_usec: int = Time.get_ticks_usec()

	for creature_index in range(1000):
		var store: MemoryStoreScript = MemoryStoreScript.new(12)
		stores[creature_index] = store
		for slot in range(12):
			var record_id: int = store.remember(
				slot % MemoryTypesScript.KIND_COUNT,
				Vector2(float(creature_index * 100 + slot), float(slot)),
				creature_index * 100 + slot,
				0.55 + float(slot % 4) * 0.10,
				0.45 + float(slot % 3) * 0.15,
				0.50 + float(slot % 2) * 0.20,
				0.90
			)
			if creature_index == 0 and slot == 0:
				initial_pool_id = store.get_record(record_id).get_instance_id()
		stable_slot_ids[creature_index] = store.get_record_in_slot(0).get_instance_id()

	for repeat_index in range(8):
		for creature_index in range(1000):
			var store: MemoryStoreScript = stores[creature_index]
			store.advance_simulation(0.125)
			for slot in range(12):
				store.remember(
					slot % MemoryTypesScript.KIND_COUNT,
					Vector2(
						float(creature_index * 100 + slot + 1),
						float(slot + repeat_index * 0.01)
					),
					creature_index * 100 + slot,
					0.65 + float((repeat_index + slot) % 4) * 0.08,
					0.50 + float(slot % 3) * 0.10,
					0.55 + float(repeat_index % 2) * 0.10,
					0.90
				)

	var all_bounded: bool = true
	var stable_instances: bool = true
	var bounded_visits: bool = true
	for creature_index in range(1000):
		var store: MemoryStoreScript = stores[creature_index]
		if store.active_record_count() != 12:
			all_bounded = false
		if (
			store.get_record_in_slot(0).get_instance_id()
			!= stable_slot_ids[creature_index]
		):
			stable_instances = false
		store.query_best(
			MemoryTypesScript.MemoryKind.FOOD,
			Vector2(float(creature_index * 100), 0.0)
		)
		if (
			store.get_last_update_visit_count() > 12
			or store.get_last_query_visit_count() > 12
		):
			bounded_visits = false

	var elapsed_usec: int = Time.get_ticks_usec() - started_usec
	print(
		"Memory 1000-creature repeated update: %.3f ms"
		% [float(elapsed_usec) / 1000.0]
	)
	_check(
		all_bounded and stores[0].get_record_in_slot(0).get_instance_id() == initial_pool_id,
		"1000 creatures retain exactly 12 bounded memories during repeated updates"
	)
	_check(
		stable_instances and bounded_visits,
		"1000-creature repeated updates reuse slots with bounded visits"
	)
	return true

func _test_numeric_and_invalid_position_boundaries() -> bool:
	var store: MemoryStoreScript = MemoryStoreScript.new(8)
	_check(
		store.remember(
			MemoryTypesScript.MemoryKind.FOOD,
			Vector2(NAN, 0.0)
		) == 0
		and store.remember(
			MemoryTypesScript.MemoryKind.WATER,
			Vector2(0.0, INF)
		) == 0
		and store.active_record_count() == 0,
		"non-finite observed positions are rejected without allocating a record"
	)

	var bounded_id: int = store.remember(
		MemoryTypesScript.MemoryKind.FAMILY,
		Vector2(4.0, 4.0),
		1.5,
		INF,
		-INF,
		NAN,
		INF
	)
	var bounded: MemoryRecordScript = store.get_record(bounded_id)
	_check(
		bounded != null
		and bounded.confidence == 1.0
		and bounded.strength == 0.0
		and bounded.usefulness == 0.0
		and bounded.safety == 1.0
		and not bounded.has_creature_id,
		"numeric evidence is normalized and invalid optional IDs are ignored"
	)
	_check(
		store.query_best(
			MemoryTypesScript.MemoryKind.FAMILY,
			Vector2(NAN, 0.0),
			NAN,
			NAN,
			NAN
		) == bounded
		and is_finite(store.get_last_query_score()),
		"non-finite query boundaries safely use conservative no-limit defaults"
	)

	var low_id: int = store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(5.0, 5.0),
		null,
		MemoryStoreScript.MIN_RETAINED_CONFIDENCE - 0.0001
	)
	_check(
		low_id == 0 and store.get_record(low_id) == null,
		"evidence below the retention threshold is explicitly not remembered"
	)
	return true

func _merge_sequence(p_store: MemoryStoreScript) -> void:
	p_store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(2.0, 2.0),
		8,
		0.40,
		0.30,
		0.50,
		0.90
	)
	p_store.advance_simulation(1.5)
	p_store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(3.0, 2.0),
		8,
		0.80,
		0.60,
		0.70,
		0.20
	)
	p_store.remember(
		MemoryTypesScript.MemoryKind.WATER,
		Vector2(5.0, 5.0)
	)

func _apply_eviction_sequence(p_store: MemoryStoreScript) -> void:
	p_store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(10.0, 0.0),
		null,
		0.90,
		0.90,
		0.90,
		1.0
	)
	p_store.remember(
		MemoryTypesScript.MemoryKind.WATER,
		Vector2(20.0, 0.0),
		null,
		0.20,
		0.20,
		0.20,
		1.0
	)
	p_store.remember(
		MemoryTypesScript.MemoryKind.SHELTER,
		Vector2(30.0, 0.0),
		null,
		0.70,
		0.70,
		0.70,
		1.0
	)

func _deterministic_store(p_capacity: int) -> MemoryStoreScript:
	var store: MemoryStoreScript = MemoryStoreScript.new(p_capacity)
	var ids: Array[int] = []
	ids.append(store.remember(
		MemoryTypesScript.MemoryKind.FOOD,
		Vector2(1.0, 2.0),
		31,
		0.70,
		0.50,
		0.60,
		0.90
	))
	ids.append(store.remember(
		MemoryTypesScript.MemoryKind.WATER,
		Vector2(6.0, 1.0),
		null,
		0.80,
		0.70,
		0.80,
		1.0
	))
	ids.append(store.remember_danger(
		Vector2(8.0, 7.0),
		44,
		0.90,
		0.85
	))
	store.advance_simulation(2.25)
	store.record_success(ids[0])
	store.record_failure(ids[1])
	store.record_danger_outcome(ids[0])
	store.remember(
		MemoryTypesScript.MemoryKind.FRIENDLY,
		Vector2(3.0, 5.0),
		31,
		0.55,
		0.40,
		0.75,
		1.0
	)
	return store

func _check_if_bounded(p_count: int) -> void:
	if p_count > 16:
		_failures += 1
		push_error("FAIL: stress record count exceeded hard maximum")

func _is_plain_json_value(p_value: Variant) -> bool:
	match typeof(p_value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			return true
		TYPE_ARRAY:
			for item: Variant in p_value:
				if not _is_plain_json_value(item):
					return false
			return true
		TYPE_DICTIONARY:
			for key: Variant in p_value:
				if not key is String or not _is_plain_json_value(p_value[key]):
					return false
			return true
		_:
			return false

func _json(p_value: Variant) -> String:
	return JSON.stringify(p_value, "", false, true)
