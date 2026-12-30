extends SceneTree

const GenomeScript = preload("res://src/evolution/genome.gd")
const GeneticsSystemScript = preload("res://src/evolution/genetics_system.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	_test_defaults_and_bounds()
	_test_randomization_and_legacy_parity()
	_test_crossover_and_legacy_parity()
	_test_mutation_and_legacy_parity()
	_test_clone_and_capture_independence()
	_test_thousand_genome_serialization_smoke()
	print(
		"Swimming capacity genetics: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)

func _test_defaults_and_bounds() -> void:
	var genome: GenomeScript = GenomeScript.new(null, false)
	_check(
		is_equal_approx(
			genome.swimming_capacity,
			GenomeScript.SWIMMING_CAPACITY_MIN
		),
		"legacy construction defaults swimming capacity to zero"
	)
	_check(
		is_equal_approx(
			genome.get_swimming_capacity(),
			genome.swimming_capacity
		),
		"swimming capacity getter returns the genotype value"
	)

	genome.swimming_capacity = -10.0
	_check(
		is_equal_approx(
			genome.swimming_capacity,
			GenomeScript.SWIMMING_CAPACITY_MIN
		),
		"direct assignments clamp to the lower swimming bound"
	)
	genome.swimming_capacity = 10.0
	_check(
		is_equal_approx(
			genome.swimming_capacity,
			GenomeScript.SWIMMING_CAPACITY_MAX
		),
		"direct assignments clamp to the upper swimming bound"
	)

	genome.swimming_capacity = NAN
	_check(
		is_equal_approx(
			genome.swimming_capacity,
			GenomeScript.SWIMMING_CAPACITY_MIN
		),
		"non-finite swimming capacity falls back to a safe value"
	)
	genome.swimming_capacity = INF
	_check(
		genome.swimming_capacity >= GenomeScript.SWIMMING_CAPACITY_MIN
		and genome.swimming_capacity <= GenomeScript.SWIMMING_CAPACITY_MAX,
		"infinite swimming capacity remains bounded"
	)

func _test_randomization_and_legacy_parity() -> void:
	var actual_rng: RandomNumberGenerator = _rng(314159)
	var actual: GenomeScript = GenomeScript.new(actual_rng, true)
	var legacy_rng: RandomNumberGenerator = _rng(314159)
	var legacy: GenomeScript = GenomeScript.new(null, false)
	_legacy_randomize(legacy, legacy_rng)

	_check(
		_legacy_fields_equal(actual, legacy),
		"swimming initialization preserves all legacy neural and physiological values"
	)
	_check(
		actual_rng.state == legacy_rng.state,
		"swimming initialization preserves the legacy randomization RNG state"
	)
	_check(
		_is_capacity_bounded(actual.swimming_capacity),
		"random swimming initialization is normalized and bounded"
	)

	var repeated: GenomeScript = GenomeScript.new(_rng(314159), true)
	_check(
		actual.capture_swimming_data() == repeated.capture_swimming_data(),
		"the same seed creates the same swimming capacity"
	)

	var different: GenomeScript = GenomeScript.new(_rng(314160), true)
	_check(
		not is_equal_approx(
			actual.swimming_capacity,
			different.swimming_capacity
		),
		"different seeds can create distinct swimming capacities"
	)
	_check(
		actual.input_weights.size()
		== GenomeScript.INPUT_COUNT * GenomeScript.HIDDEN_COUNT
		and actual.input_biases.size() == GenomeScript.HIDDEN_COUNT
		and actual.output_weights.size()
		== GenomeScript.HIDDEN_COUNT * GenomeScript.OUTPUT_COUNT
		and actual.output_biases.size() == GenomeScript.OUTPUT_COUNT,
		"swimming initialization preserves all neural array dimensions"
	)

func _test_crossover_and_legacy_parity() -> void:
	var parent_a: GenomeScript = GenomeScript.new(null, false)
	var parent_b: GenomeScript = GenomeScript.new(null, false)
	_fill_distinct_legacy_values(parent_a, parent_b)
	parent_a.swimming_capacity = GenomeScript.SWIMMING_CAPACITY_MIN
	parent_b.swimming_capacity = GenomeScript.SWIMMING_CAPACITY_MAX

	var seed: int = 8675309
	var system_a: GeneticsSystemScript = GeneticsSystemScript.new(
		seed,
		0.10,
		0.20
	)
	var system_b: GeneticsSystemScript = GeneticsSystemScript.new(
		seed,
		0.10,
		0.20
	)
	var child_a: GenomeScript = system_a.cross(parent_a, parent_b, false)
	var child_b: GenomeScript = system_b.cross(parent_a, parent_b, false)

	_check(
		is_equal_approx(
			child_a.swimming_capacity,
			child_b.swimming_capacity
		),
		"swimming crossover is deterministic for the same genetics seed"
	)
	_check(
		_is_capacity_bounded(child_a.swimming_capacity),
		"swimming crossover with extreme parents remains bounded"
	)
	_check(
		child_a.swimming_capacity >= minf(
			parent_a.swimming_capacity,
			parent_b.swimming_capacity
		)
		and child_a.swimming_capacity <= maxf(
			parent_a.swimming_capacity,
			parent_b.swimming_capacity
		),
		"swimming crossover blends between extreme parent values"
	)

	var legacy_rng: RandomNumberGenerator = _rng(seed)
	var legacy_child: GenomeScript = _legacy_cross(
		parent_a,
		parent_b,
		legacy_rng
	)
	_check(
		_legacy_fields_equal(child_a, legacy_child),
		"swimming crossover preserves legacy neural and physiological values"
	)
	_check(
		system_a._rng.state == legacy_rng.state,
		"swimming crossover preserves the legacy genetics RNG state"
	)

	var equal_parent_a: GenomeScript = parent_a.clone()
	var equal_parent_b: GenomeScript = parent_b.clone()
	equal_parent_a.swimming_capacity = 0.375
	equal_parent_b.swimming_capacity = 0.375
	var inherited: GenomeScript = GeneticsSystemScript.new(
		777
	).cross(equal_parent_a, equal_parent_b, false)
	_check(
		is_equal_approx(inherited.swimming_capacity, 0.375),
		"equal parent swimming capacities are inherited exactly"
	)

	var mutating_a: GenomeScript = parent_a.clone()
	var mutating_b: GenomeScript = parent_b.clone()
	var mutating_system: GeneticsSystemScript = GeneticsSystemScript.new(
		seed,
		0.10,
		0.20
	)
	var repeated_system: GeneticsSystemScript = GeneticsSystemScript.new(
		seed,
		0.10,
		0.20
	)
	var mutated_child: GenomeScript = mutating_system.cross(
		mutating_a,
		mutating_b,
		true
	)
	var repeated_mutated_child: GenomeScript = repeated_system.cross(
		mutating_a,
		mutating_b,
		true
	)
	_check(
		is_equal_approx(
			mutated_child.swimming_capacity,
			repeated_mutated_child.swimming_capacity
		),
		"crossover with mutation remains deterministic for swimming capacity"
	)

func _test_mutation_and_legacy_parity() -> void:
	var source: GenomeScript = GenomeScript.new(_rng(271828), true)
	source.swimming_capacity = 0.42
	var actual: GenomeScript = source.clone()
	var expected: GenomeScript = source.clone()
	var actual_rng: RandomNumberGenerator = _rng(161803)
	var expected_rng: RandomNumberGenerator = _rng(161803)

	actual.mutate(actual_rng, 0.10, 0.20)
	_legacy_mutate(expected, expected_rng, 0.10, 0.20)
	_check(
		_legacy_fields_equal(actual, expected),
		"swimming mutation preserves legacy neural and physiological values"
	)
	_check(
		actual_rng.state == expected_rng.state,
		"swimming mutation preserves the legacy mutation RNG state"
	)

	var deterministic_a: GenomeScript = source.clone()
	var deterministic_b: GenomeScript = source.clone()
	var deterministic_rng_a: RandomNumberGenerator = _rng(424242)
	var deterministic_rng_b: RandomNumberGenerator = _rng(424242)
	deterministic_a.mutate(deterministic_rng_a, 0.08, 0.22)
	deterministic_b.mutate(deterministic_rng_b, 0.08, 0.22)
	_check(
		is_equal_approx(
			deterministic_a.swimming_capacity,
			deterministic_b.swimming_capacity
		),
		"swimming mutation is deterministic for the same seed and state"
	)

	var disabled: GenomeScript = source.clone()
	disabled.mutate(_rng(55), 0.0, 1000.0)
	_check(
		is_equal_approx(disabled.swimming_capacity, source.swimming_capacity),
		"a zero mutation rate leaves swimming capacity unchanged"
	)

	var lower_stress: GenomeScript = source.clone()
	var upper_stress: GenomeScript = source.clone()
	lower_stress.swimming_capacity = GenomeScript.SWIMMING_CAPACITY_MIN
	upper_stress.swimming_capacity = GenomeScript.SWIMMING_CAPACITY_MAX
	var lower_stress_rng: RandomNumberGenerator = _rng(606060)
	var upper_stress_rng: RandomNumberGenerator = _rng(707070)
	var stayed_bounded: bool = true
	for i in range(500):
		lower_stress.mutate(lower_stress_rng, 1.0, 1000000.0)
		upper_stress.mutate(upper_stress_rng, 1.0, 1000000.0)
		if (
			not _is_capacity_bounded(lower_stress.swimming_capacity)
			or not _is_capacity_bounded(upper_stress.swimming_capacity)
		):
			stayed_bounded = false
			break
	_check(
		stayed_bounded,
		"repeated extreme mutation stress keeps swimming capacity bounded"
	)

	var rarity_probe: GenomeScript = source.clone()
	rarity_probe.swimming_capacity = 0.5
	var rarity_rng: RandomNumberGenerator = _rng(808080)
	var changes: int = 0
	for i in range(1000):
		var previous: float = rarity_probe.swimming_capacity
		rarity_probe.mutate(rarity_rng, 0.08, 0.22)
		if not is_equal_approx(previous, rarity_probe.swimming_capacity):
			changes += 1
	_check(
		changes > 0 and changes < 100,
		"swimming mutation remains rare under the normal genetics rate"
	)

func _test_clone_and_capture_independence() -> void:
	var source: GenomeScript = GenomeScript.new(null, false)
	source.swimming_capacity = 0.64
	var clone: GenomeScript = source.clone()
	clone.swimming_capacity = 0.12
	_check(
		is_equal_approx(source.swimming_capacity, 0.64)
		and not is_equal_approx(source.swimming_capacity, clone.swimming_capacity),
		"cloning creates independent swimming capacity state"
	)

	var captured: Dictionary = source.capture_swimming_data()
	captured["swimming_capacity"] = 0.99
	_check(
		is_equal_approx(source.swimming_capacity, 0.64),
		"captured swimming data does not alias genome state"
	)
	_check(
		not source.capture_phenotype().has("swimming_capacity"),
		"swimming capture remains independent from phenotype capture"
	)

	var restored: GenomeScript = GenomeScript.new(null, false)
	restored.get_phenotype().hue = 0.73
	var phenotype_before: Dictionary = restored.capture_phenotype()
	restored.apply_swimming_data({"swimming_capacity": 0.81})
	_check(
		is_equal_approx(restored.swimming_capacity, 0.81),
		"swimming data applies independently"
	)
	_check(
		restored.capture_phenotype() == phenotype_before,
		"applying swimming data does not modify phenotype"
	)

	restored.apply_swimming_data({})
	_check(
		is_equal_approx(
			restored.swimming_capacity,
			GenomeScript.SWIMMING_CAPACITY_MIN
		),
		"missing swimming data restores the legacy zero default"
	)

func _test_thousand_genome_serialization_smoke() -> void:
	var first_system: GeneticsSystemScript = GeneticsSystemScript.new(909090)
	var second_system: GeneticsSystemScript = GeneticsSystemScript.new(909090)
	var first_capture: Array[Dictionary] = []
	var second_capture: Array[Dictionary] = []
	var all_bounded: bool = true

	for i in range(1000):
		var first: GenomeScript = first_system.create_random_genome()
		var second: GenomeScript = second_system.create_random_genome()
		if (
			not _is_capacity_bounded(first.swimming_capacity)
			or not _is_capacity_bounded(second.swimming_capacity)
		):
			all_bounded = false
		first_capture.append(first.capture_swimming_data())
		second_capture.append(second.capture_swimming_data())

	_check(all_bounded, "1000 randomized genomes keep swimming capacity bounded")
	_check(
		JSON.stringify(first_capture) == JSON.stringify(second_capture),
		"1000-genome swimming serialization is deterministic"
	)

func _legacy_randomize(
	p_genome: GenomeScript,
	p_rng: RandomNumberGenerator
) -> void:
	for i in range(p_genome.input_weights.size()):
		p_genome.input_weights[i] = p_rng.randf_range(-0.8, 0.8)
	for i in range(p_genome.input_biases.size()):
		p_genome.input_biases[i] = p_rng.randf_range(-0.3, 0.3)
	for i in range(p_genome.output_weights.size()):
		p_genome.output_weights[i] = p_rng.randf_range(-0.8, 0.8)
	for i in range(p_genome.output_biases.size()):
		p_genome.output_biases[i] = p_rng.randf_range(-0.3, 0.3)

	p_genome.speed = p_rng.randf_range(0.8, 1.25)
	p_genome.metabolism = p_rng.randf_range(0.75, 1.15)
	p_genome.perception = p_rng.randf_range(0.8, 1.25)
	p_genome.sex = float(p_rng.randi_range(0, 1))
	p_genome.lifespan = p_rng.randf_range(55.0, 90.0)
	p_genome.disease_resistance = p_rng.randf_range(0.7, 1.35)
	p_genome.rest_efficiency = p_rng.randf_range(0.75, 1.25)

func _legacy_cross(
	p_a: GenomeScript,
	p_b: GenomeScript,
	p_rng: RandomNumberGenerator
) -> GenomeScript:
	var child: GenomeScript = p_a.clone()
	child.input_weights = p_a.input_weights.duplicate()
	child.input_biases = p_a.input_biases.duplicate()
	child.output_weights = p_a.output_weights.duplicate()
	child.output_biases = p_a.output_biases.duplicate()

	for i in range(child.input_weights.size()):
		if p_rng.randf() < 0.5:
			child.input_weights[i] = p_b.input_weights[i]
	for i in range(child.input_biases.size()):
		if p_rng.randf() < 0.5:
			child.input_biases[i] = p_b.input_biases[i]
	for i in range(child.output_weights.size()):
		if p_rng.randf() < 0.5:
			child.output_weights[i] = p_b.output_weights[i]
	for i in range(child.output_biases.size()):
		if p_rng.randf() < 0.5:
			child.output_biases[i] = p_b.output_biases[i]

	for trait_index in range(2):
		var use_b: bool = p_rng.randf() < 0.5
		match trait_index:
			0:
				child.speed = p_b.speed if use_b else p_a.speed
			1:
				child.metabolism = p_b.metabolism if use_b else p_a.metabolism

	child.perception = p_a.perception if p_rng.randf() < 0.5 else p_b.perception
	child.sex = float(p_rng.randi_range(0, 1))
	child.lifespan = lerpf(p_a.lifespan, p_b.lifespan, p_rng.randf())
	child.disease_resistance = lerpf(
		p_a.disease_resistance,
		p_b.disease_resistance,
		p_rng.randf()
	)
	child.rest_efficiency = lerpf(
		p_a.rest_efficiency,
		p_b.rest_efficiency,
		p_rng.randf()
	)
	return child

func _legacy_mutate(
	p_genome: GenomeScript,
	p_rng: RandomNumberGenerator,
	p_rate: float,
	p_strength: float
) -> void:
	var arrays: Array[PackedFloat32Array] = [
		p_genome.input_weights,
		p_genome.input_biases,
		p_genome.output_weights,
		p_genome.output_biases,
	]
	for array_index in range(arrays.size()):
		for i in range(arrays[array_index].size()):
			if p_rng.randf() < p_rate:
				arrays[array_index][i] += p_rng.randf_range(
					-p_strength,
					p_strength
				)

	_legacy_optional_mutation(p_genome, p_rng, p_rate, "speed", -0.08, 0.08, 0.65, 1.5)
	_legacy_optional_mutation(
		p_genome,
		p_rng,
		p_rate,
		"metabolism",
		-0.08,
		0.08,
		0.55,
		1.35
	)
	_legacy_optional_mutation(
		p_genome,
		p_rng,
		p_rate,
		"perception",
		-0.08,
		0.08,
		0.65,
		1.5
	)
	_legacy_optional_mutation(
		p_genome,
		p_rng,
		p_rate,
		"lifespan",
		-4.0,
		4.0,
		45.0,
		110.0
	)
	_legacy_optional_mutation(
		p_genome,
		p_rng,
		p_rate,
		"disease_resistance",
		-0.10,
		0.10,
		0.45,
		1.75
	)
	_legacy_optional_mutation(
		p_genome,
		p_rng,
		p_rate,
		"rest_efficiency",
		-0.08,
		0.08,
		0.55,
		1.45
	)

func _legacy_optional_mutation(
	p_genome: GenomeScript,
	p_rng: RandomNumberGenerator,
	p_rate: float,
	p_trait: String,
	p_min_delta: float,
	p_max_delta: float,
	p_min_value: float,
	p_max_value: float
) -> void:
	if p_rng.randf() >= p_rate:
		return
	p_genome.set(
		p_trait,
		clampf(
			float(p_genome.get(p_trait))
			+ p_rng.randf_range(p_min_delta, p_max_delta),
			p_min_value,
			p_max_value
		)
	)

func _fill_distinct_legacy_values(
	p_a: GenomeScript,
	p_b: GenomeScript
) -> void:
	for i in range(p_a.input_weights.size()):
		p_a.input_weights[i] = float(i) * 0.01
		p_b.input_weights[i] = -float(i) * 0.01
	for i in range(p_a.input_biases.size()):
		p_a.input_biases[i] = float(i) * 0.03
		p_b.input_biases[i] = -float(i) * 0.03
	for i in range(p_a.output_weights.size()):
		p_a.output_weights[i] = float(i) * 0.02
		p_b.output_weights[i] = -float(i) * 0.02
	for i in range(p_a.output_biases.size()):
		p_a.output_biases[i] = float(i) * 0.04
		p_b.output_biases[i] = -float(i) * 0.04

	p_a.speed = 0.8
	p_b.speed = 1.2
	p_a.metabolism = 0.7
	p_b.metabolism = 1.1
	p_a.perception = 0.8
	p_b.perception = 1.2
	p_a.sex = 0.0
	p_b.sex = 1.0
	p_a.lifespan = 55.0
	p_b.lifespan = 90.0
	p_a.disease_resistance = 0.7
	p_b.disease_resistance = 1.3
	p_a.rest_efficiency = 0.75
	p_b.rest_efficiency = 1.25

func _legacy_fields_equal(p_a: GenomeScript, p_b: GenomeScript) -> bool:
	return (
		_float_arrays_equal(p_a.input_weights, p_b.input_weights)
		and _float_arrays_equal(p_a.input_biases, p_b.input_biases)
		and _float_arrays_equal(p_a.output_weights, p_b.output_weights)
		and _float_arrays_equal(p_a.output_biases, p_b.output_biases)
		and p_a.speed == p_b.speed
		and p_a.metabolism == p_b.metabolism
		and p_a.perception == p_b.perception
		and p_a.sex == p_b.sex
		and p_a.lifespan == p_b.lifespan
		and p_a.disease_resistance == p_b.disease_resistance
		and p_a.rest_efficiency == p_b.rest_efficiency
	)

func _float_arrays_equal(
	p_a: PackedFloat32Array,
	p_b: PackedFloat32Array
) -> bool:
	if p_a.size() != p_b.size():
		return false
	for i in range(p_a.size()):
		if p_a[i] != p_b[i]:
			return false
	return true

func _is_capacity_bounded(p_value: float) -> bool:
	return (
		is_finite(p_value)
		and p_value >= GenomeScript.SWIMMING_CAPACITY_MIN
		and p_value <= GenomeScript.SWIMMING_CAPACITY_MAX
	)

func _rng(p_seed: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed
	return rng
