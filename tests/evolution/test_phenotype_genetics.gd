extends SceneTree

const GenomeScript = preload("res://src/evolution/genome.gd")
const GeneticsSystemScript = preload("res://src/evolution/genetics_system.gd")
const PhenotypeScript = preload("res://src/evolution/phenotype/phenotype.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	_test_seeded_randomization()
	_test_bounds_after_direct_assignment()
	_test_crossover_determinism_and_parentage()
	_test_mutation_determinism_and_bounds()
	_test_genome_compatibility_and_clone()
	_test_legacy_rng_stream_compatibility()
	_test_plain_data_roundtrip()
	print(
		"Phenotype genetics: %d passed, %d failures"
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

func _test_seeded_randomization() -> void:
	var first: PhenotypeScript = PhenotypeScript.from_seed(4242)
	var second: PhenotypeScript = PhenotypeScript.from_seed(4242)
	_check(first.to_data() == second.to_data(), "same seed creates the same phenotype")
	_check(first.is_valid(), "seeded phenotype stays within contract bounds")

	var different: PhenotypeScript = PhenotypeScript.from_seed(4243)
	_check(
		first.to_data() != different.to_data(),
		"different seeds can produce different phenotypes"
	)

func _test_bounds_after_direct_assignment() -> void:
	var phenotype: PhenotypeScript = PhenotypeScript.new()
	for trait_name: String in PhenotypeScript.TRAIT_NAMES:
		phenotype.set_trait(trait_name, -10000.0)
		var bounds: Vector2 = PhenotypeScript.trait_bounds(trait_name)
		_check(
			is_equal_approx(phenotype.get_trait(trait_name), bounds.x),
			trait_name + " clamps to its lower bound"
		)
		phenotype.set_trait(trait_name, 10000.0)
		_check(
			is_equal_approx(phenotype.get_trait(trait_name), bounds.y),
			trait_name + " clamps to its upper bound"
		)

	phenotype.body_size = NAN
	phenotype.thermal_adaptation = INF
	_check(phenotype.is_valid(), "non-finite assignments fall back to valid values")

func _test_crossover_determinism_and_parentage() -> void:
	var parent_a: PhenotypeScript = _at_bounds(true)
	var parent_b: PhenotypeScript = _at_bounds(false)
	var rng_a: RandomNumberGenerator = _rng(911)
	var rng_b: RandomNumberGenerator = _rng(911)

	var child_a: PhenotypeScript = PhenotypeScript.crossover(parent_a, parent_b, rng_a)
	var child_b: PhenotypeScript = PhenotypeScript.crossover(parent_a, parent_b, rng_b)
	_check(child_a.to_data() == child_b.to_data(), "phenotype crossover is deterministic")
	_check(child_a.is_valid(), "crossover phenotype remains bounded")

	var inherited_only_parent_traits: bool = true
	for trait_name: String in PhenotypeScript.TRAIT_NAMES:
		var value: float = child_a.get_trait(trait_name)
		if (
			not is_equal_approx(value, parent_a.get_trait(trait_name))
			and not is_equal_approx(value, parent_b.get_trait(trait_name))
		):
			inherited_only_parent_traits = false
			break
	_check(
		inherited_only_parent_traits,
		"child visual traits are inherited from one parent without mutation"
	)

func _test_mutation_determinism_and_bounds() -> void:
	var source: PhenotypeScript = PhenotypeScript.from_seed(718)
	var first: PhenotypeScript = source.clone()
	var second: PhenotypeScript = source.clone()
	var rng_a: RandomNumberGenerator = _rng(12345)
	var rng_b: RandomNumberGenerator = _rng(12345)

	first.mutate(rng_a, 0.80, 0.20)
	second.mutate(rng_b, 0.80, 0.20)
	_check(first.to_data() == second.to_data(), "phenotype mutation is deterministic")

	var stress_rng: RandomNumberGenerator = _rng(67890)
	for i in range(100):
		first.mutate(stress_rng, 1.0, 20.0)
	_check(first.is_valid(), "extreme repeated mutations stay within bounds")

func _test_genome_compatibility_and_clone() -> void:
	var rng_a: RandomNumberGenerator = _rng(2468)
	var rng_b: RandomNumberGenerator = _rng(2468)
	var first: GenomeScript = GenomeScript.new(rng_a, true)
	var second: GenomeScript = GenomeScript.new(rng_b, true)

	_check(_float_arrays_equal(first.input_weights, second.input_weights), "weight initialization remains seed deterministic")
	_check(_float_arrays_equal(first.output_weights, second.output_weights), "output weight shape and values remain compatible")
	_check(first.capture_phenotype() == second.capture_phenotype(), "genome randomization includes deterministic phenotype data")

	var clone: GenomeScript = first.clone()
	clone.phenotype.body_size = 0.65
	clone.input_weights[0] += 1.0
	_check(
		clone.phenotype != first.phenotype,
		"cloning creates an independent phenotype"
	)
	_check(
		clone.input_weights[0] != first.input_weights[0],
		"cloning preserves independent neural arrays"
	)

	var system_a: GeneticsSystemScript = GeneticsSystemScript.new(9876, 0.10, 0.20)
	var system_b: GeneticsSystemScript = GeneticsSystemScript.new(9876, 0.10, 0.20)
	var offspring_a: GenomeScript = system_a.cross(first, second, true)
	var offspring_b: GenomeScript = system_b.cross(first, second, true)
	_check(
		_float_arrays_equal(offspring_a.input_weights, offspring_b.input_weights),
		"genetic crossover remains deterministic for neural weights"
	)
	_check(
		offspring_a.capture_phenotype() == offspring_b.capture_phenotype(),
		"genetic crossover and mutation remain deterministic for phenotype"
	)
	_check(
		offspring_a.input_weights.size() == GenomeScript.INPUT_COUNT * GenomeScript.HIDDEN_COUNT
		and offspring_a.output_weights.size() == GenomeScript.HIDDEN_COUNT * GenomeScript.OUTPUT_COUNT,
		"genetic operations preserve existing weight array dimensions"
	)

func _test_plain_data_roundtrip() -> void:
	var source: PhenotypeScript = PhenotypeScript.from_seed(1357)
	var data: Dictionary = source.capture_data()
	var restored: PhenotypeScript = PhenotypeScript.from_data(data)

	_check(
		restored.to_data() == data,
		"phenotype exposes lossless plain data capture and restoration"
	)
	_check(
		data.has_all(PhenotypeScript.TRAIT_NAMES),
		"plain data capture exposes every contracted trait"
	)

func _test_legacy_rng_stream_compatibility() -> void:
	var randomization_rng: RandomNumberGenerator = _rng(314159)
	var genome: GenomeScript = GenomeScript.new(randomization_rng, true)
	var legacy_randomization_rng: RandomNumberGenerator = _rng(314159)
	_consume_legacy_randomization(legacy_randomization_rng)
	_check(
		randomization_rng.state == legacy_randomization_rng.state,
		"phenotype initialization preserves the legacy genome RNG stream"
	)
	_check(
		genome.input_weights.size() == GenomeScript.INPUT_COUNT * GenomeScript.HIDDEN_COUNT,
		"phenotype initialization preserves neural genome shape"
	)

	var mutation_rng: RandomNumberGenerator = _rng(271828)
	genome.mutate(mutation_rng, 0.10, 0.20)
	var legacy_mutation_rng: RandomNumberGenerator = _rng(271828)
	_consume_legacy_mutation(legacy_mutation_rng, 0.10, 0.20)
	_check(
		mutation_rng.state == legacy_mutation_rng.state,
		"phenotype mutation preserves the legacy genome RNG stream"
	)

func _consume_legacy_randomization(p_rng: RandomNumberGenerator) -> void:
	for i in range(GenomeScript.INPUT_COUNT * GenomeScript.HIDDEN_COUNT):
		p_rng.randf_range(-0.8, 0.8)
	for i in range(GenomeScript.HIDDEN_COUNT):
		p_rng.randf_range(-0.3, 0.3)
	for i in range(GenomeScript.HIDDEN_COUNT * GenomeScript.OUTPUT_COUNT):
		p_rng.randf_range(-0.8, 0.8)
	for i in range(GenomeScript.OUTPUT_COUNT):
		p_rng.randf_range(-0.3, 0.3)
	p_rng.randf_range(0.8, 1.25)
	p_rng.randf_range(0.75, 1.15)
	p_rng.randf_range(0.8, 1.25)
	p_rng.randi_range(0, 1)
	p_rng.randf_range(55.0, 90.0)
	p_rng.randf_range(0.7, 1.35)
	p_rng.randf_range(0.75, 1.25)

func _consume_legacy_mutation(
	p_rng: RandomNumberGenerator,
	p_rate: float,
	p_strength: float
) -> void:
	var array_sizes: Array[int] = [
		GenomeScript.INPUT_COUNT * GenomeScript.HIDDEN_COUNT,
		GenomeScript.HIDDEN_COUNT,
		GenomeScript.HIDDEN_COUNT * GenomeScript.OUTPUT_COUNT,
		GenomeScript.OUTPUT_COUNT,
	]
	for array_size: int in array_sizes:
		for i in range(array_size):
			if p_rng.randf() < p_rate:
				p_rng.randf_range(-p_strength, p_strength)

	_consume_optional_mutation_draw(p_rng, p_rate, -0.08, 0.08)
	_consume_optional_mutation_draw(p_rng, p_rate, -0.08, 0.08)
	_consume_optional_mutation_draw(p_rng, p_rate, -0.08, 0.08)
	_consume_optional_mutation_draw(p_rng, p_rate, -4.0, 4.0)
	_consume_optional_mutation_draw(p_rng, p_rate, -0.10, 0.10)
	_consume_optional_mutation_draw(p_rng, p_rate, -0.08, 0.08)

func _consume_optional_mutation_draw(
	p_rng: RandomNumberGenerator,
	p_rate: float,
	p_min: float,
	p_max: float
) -> void:
	if p_rng.randf() < p_rate:
		p_rng.randf_range(p_min, p_max)

func _at_bounds(p_lower: bool) -> PhenotypeScript:
	var result: PhenotypeScript = PhenotypeScript.new()
	for trait_name: String in PhenotypeScript.TRAIT_NAMES:
		var bounds: Vector2 = PhenotypeScript.trait_bounds(trait_name)
		result.set_trait(trait_name, bounds.x if p_lower else bounds.y)
	return result

func _rng(p_seed: int) -> RandomNumberGenerator:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed
	return rng

func _float_arrays_equal(p_a: PackedFloat32Array, p_b: PackedFloat32Array) -> bool:
	if p_a.size() != p_b.size():
		return false
	for i in range(p_a.size()):
		if p_a[i] != p_b[i]:
			return false
	return true
