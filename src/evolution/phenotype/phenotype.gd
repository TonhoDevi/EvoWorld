class_name Phenotype
extends RefCounted

# Body and leg traits are render-ready ratios; visual magnitudes are normalized.
# Thermal adaptation runs from cold-resilient (-1) to heat-resilient (+1).
const BODY_SIZE_MIN: float = 0.65
const BODY_SIZE_MAX: float = 1.50
const HUE_MIN: float = 0.0
const HUE_MAX: float = 1.0
const NORMALIZED_MIN: float = 0.0
const NORMALIZED_MAX: float = 1.0
const LEG_RATIO_MIN: float = 0.65
const LEG_RATIO_MAX: float = 1.45
const THERMAL_ADAPTATION_MIN: float = -1.0
const THERMAL_ADAPTATION_MAX: float = 1.0

const TRAIT_NAMES: Array[String] = [
	"body_size",
	"hue",
	"markings",
	"leg_ratio",
	"tail",
	"ear",
	"horn",
	"coat",
	"skull",
	"thermal_adaptation",
	"fat_reserve",
]

const _NORMAL_MUTATION_SCALE: float = 0.35
const _RARE_MUTATION_SCALE: float = 2.5
const _RARE_MUTATION_CHANCE: float = 0.03

var body_size: float = 1.0:
	set(value):
		body_size = _bounded_float(value, BODY_SIZE_MIN, BODY_SIZE_MAX, 1.0)

var hue: float = 0.12:
	set(value):
		hue = _bounded_float(value, HUE_MIN, HUE_MAX, 0.12)

var markings: float = 0.25:
	set(value):
		markings = _bounded_float(value, NORMALIZED_MIN, NORMALIZED_MAX, 0.25)

var leg_ratio: float = 1.0:
	set(value):
		leg_ratio = _bounded_float(value, LEG_RATIO_MIN, LEG_RATIO_MAX, 1.0)

var tail: float = 0.40:
	set(value):
		tail = _bounded_float(value, NORMALIZED_MIN, NORMALIZED_MAX, 0.40)

var ear: float = 0.55:
	set(value):
		ear = _bounded_float(value, NORMALIZED_MIN, NORMALIZED_MAX, 0.55)

var horn: float = 0.10:
	set(value):
		horn = _bounded_float(value, NORMALIZED_MIN, NORMALIZED_MAX, 0.10)

var coat: float = 0.45:
	set(value):
		coat = _bounded_float(value, NORMALIZED_MIN, NORMALIZED_MAX, 0.45)

var skull: float = 0.50:
	set(value):
		skull = _bounded_float(value, NORMALIZED_MIN, NORMALIZED_MAX, 0.50)

var thermal_adaptation: float = 0.0:
	set(value):
		thermal_adaptation = _bounded_float(
			value,
			THERMAL_ADAPTATION_MIN,
			THERMAL_ADAPTATION_MAX,
			0.0
		)

var fat_reserve: float = 0.35:
	set(value):
		fat_reserve = _bounded_float(value, NORMALIZED_MIN, NORMALIZED_MAX, 0.35)

func _init(p_source: Variant = null) -> void:
	if p_source is Dictionary:
		apply_data(p_source)
	elif p_source is Phenotype:
		copy_from(p_source)

func randomize(p_rng: RandomNumberGenerator) -> void:
	if p_rng == null:
		return

	body_size = p_rng.randf_range(0.82, 1.18)
	hue = p_rng.randf_range(HUE_MIN, HUE_MAX)
	markings = p_rng.randf_range(0.10, 0.90)
	leg_ratio = p_rng.randf_range(0.85, 1.20)
	tail = p_rng.randf_range(0.15, 0.85)
	ear = p_rng.randf_range(0.25, 0.85)
	horn = p_rng.randf_range(0.0, 0.45)
	coat = p_rng.randf_range(0.15, 0.85)
	skull = p_rng.randf_range(0.25, 0.75)
	thermal_adaptation = p_rng.randf_range(-0.55, 0.55)
	fat_reserve = p_rng.randf_range(0.10, 0.65)

static func randomized(p_rng: RandomNumberGenerator) -> Phenotype:
	var result: Phenotype = Phenotype.new()
	result.randomize(p_rng)
	return result

static func from_seed(p_seed: int) -> Phenotype:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = p_seed
	return randomized(rng)

static func fork_rng(p_rng: RandomNumberGenerator, p_salt: int) -> RandomNumberGenerator:
	var forked: RandomNumberGenerator = RandomNumberGenerator.new()
	if p_rng == null:
		forked.seed = p_salt
		return forked
	forked.seed = int(p_rng.state) ^ p_salt
	return forked

func clone() -> Phenotype:
	var result: Phenotype = Phenotype.new()
	result.copy_from(self)
	return result

func copy_from(p_source: Phenotype) -> void:
	if p_source == null:
		return
	body_size = p_source.body_size
	hue = p_source.hue
	markings = p_source.markings
	leg_ratio = p_source.leg_ratio
	tail = p_source.tail
	ear = p_source.ear
	horn = p_source.horn
	coat = p_source.coat
	skull = p_source.skull
	thermal_adaptation = p_source.thermal_adaptation
	fat_reserve = p_source.fat_reserve

static func crossover(
	p_a: Phenotype,
	p_b: Phenotype,
	p_rng: RandomNumberGenerator
) -> Phenotype:
	if p_a == null:
		return p_b.clone() if p_b != null else Phenotype.new()
	if p_b == null:
		return p_a.clone()

	var rng: RandomNumberGenerator = p_rng
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.seed = 1

	var child: Phenotype = p_a.clone()
	child.body_size = _select(p_a.body_size, p_b.body_size, rng)
	child.hue = _select(p_a.hue, p_b.hue, rng)
	child.markings = _select(p_a.markings, p_b.markings, rng)
	child.leg_ratio = _select(p_a.leg_ratio, p_b.leg_ratio, rng)
	child.tail = _select(p_a.tail, p_b.tail, rng)
	child.ear = _select(p_a.ear, p_b.ear, rng)
	child.horn = _select(p_a.horn, p_b.horn, rng)
	child.coat = _select(p_a.coat, p_b.coat, rng)
	child.skull = _select(p_a.skull, p_b.skull, rng)
	child.thermal_adaptation = _select(
		p_a.thermal_adaptation,
		p_b.thermal_adaptation,
		rng
	)
	child.fat_reserve = _select(p_a.fat_reserve, p_b.fat_reserve, rng)
	return child

static func cross(
	p_a: Phenotype,
	p_b: Phenotype,
	p_rng: RandomNumberGenerator
) -> Phenotype:
	return crossover(p_a, p_b, p_rng)

func mutate(
	p_rng: RandomNumberGenerator,
	p_mutation_rate: float = 0.08,
	p_strength: float = 0.20
) -> void:
	if p_rng == null:
		return

	var rate: float = clampf(p_mutation_rate, 0.0, 1.0)
	var strength: float = maxf(p_strength, 0.0)
	body_size = _mutate_value(
		body_size,
		BODY_SIZE_MIN,
		BODY_SIZE_MAX,
		p_rng,
		rate,
		strength
	)
	hue = _mutate_hue(hue, p_rng, rate, strength)
	markings = _mutate_value(
		markings,
		NORMALIZED_MIN,
		NORMALIZED_MAX,
		p_rng,
		rate,
		strength
	)
	leg_ratio = _mutate_value(
		leg_ratio,
		LEG_RATIO_MIN,
		LEG_RATIO_MAX,
		p_rng,
		rate,
		strength
	)
	tail = _mutate_value(
		tail,
		NORMALIZED_MIN,
		NORMALIZED_MAX,
		p_rng,
		rate,
		strength
	)
	ear = _mutate_value(
		ear,
		NORMALIZED_MIN,
		NORMALIZED_MAX,
		p_rng,
		rate,
		strength
	)
	horn = _mutate_value(
		horn,
		NORMALIZED_MIN,
		NORMALIZED_MAX,
		p_rng,
		rate,
		strength
	)
	coat = _mutate_value(
		coat,
		NORMALIZED_MIN,
		NORMALIZED_MAX,
		p_rng,
		rate,
		strength
	)
	skull = _mutate_value(
		skull,
		NORMALIZED_MIN,
		NORMALIZED_MAX,
		p_rng,
		rate,
		strength
	)
	thermal_adaptation = _mutate_value(
		thermal_adaptation,
		THERMAL_ADAPTATION_MIN,
		THERMAL_ADAPTATION_MAX,
		p_rng,
		rate,
		strength
	)
	fat_reserve = _mutate_value(
		fat_reserve,
		NORMALIZED_MIN,
		NORMALIZED_MAX,
		p_rng,
		rate,
		strength
	)

func get_trait(p_name: String) -> float:
	match p_name:
		"body_size":
			return body_size
		"hue":
			return hue
		"markings":
			return markings
		"leg_ratio":
			return leg_ratio
		"tail":
			return tail
		"ear":
			return ear
		"horn":
			return horn
		"coat":
			return coat
		"skull":
			return skull
		"thermal_adaptation":
			return thermal_adaptation
		"fat_reserve":
			return fat_reserve
	return 0.0

func set_trait(p_name: String, p_value: float) -> void:
	match p_name:
		"body_size":
			body_size = p_value
		"hue":
			hue = p_value
		"markings":
			markings = p_value
		"leg_ratio":
			leg_ratio = p_value
		"tail":
			tail = p_value
		"ear":
			ear = p_value
		"horn":
			horn = p_value
		"coat":
			coat = p_value
		"skull":
			skull = p_value
		"thermal_adaptation":
			thermal_adaptation = p_value
		"fat_reserve":
			fat_reserve = p_value

func get_ear_horn() -> Vector2:
	return Vector2(ear, horn)

func set_ear_horn(p_value: Vector2) -> void:
	ear = p_value.x
	horn = p_value.y

static func trait_bounds(p_name: String) -> Vector2:
	match p_name:
		"body_size":
			return Vector2(BODY_SIZE_MIN, BODY_SIZE_MAX)
		"hue":
			return Vector2(HUE_MIN, HUE_MAX)
		"markings", "tail", "ear", "horn", "coat", "skull", "fat_reserve":
			return Vector2(NORMALIZED_MIN, NORMALIZED_MAX)
		"leg_ratio":
			return Vector2(LEG_RATIO_MIN, LEG_RATIO_MAX)
		"thermal_adaptation":
			return Vector2(THERMAL_ADAPTATION_MIN, THERMAL_ADAPTATION_MAX)
	return Vector2.ZERO

func is_valid() -> bool:
	for trait_name: String in TRAIT_NAMES:
		var value: float = get_trait(trait_name)
		var bounds: Vector2 = trait_bounds(trait_name)
		if not is_finite(value) or value < bounds.x or value > bounds.y:
			return false
	return true

func clamp_to_limits() -> void:
	body_size = body_size
	hue = hue
	markings = markings
	leg_ratio = leg_ratio
	tail = tail
	ear = ear
	horn = horn
	coat = coat
	skull = skull
	thermal_adaptation = thermal_adaptation
	fat_reserve = fat_reserve

func to_data() -> Dictionary:
	return {
		"body_size": body_size,
		"hue": hue,
		"markings": markings,
		"leg_ratio": leg_ratio,
		"tail": tail,
		"ear": ear,
		"horn": horn,
		"coat": coat,
		"skull": skull,
		"thermal_adaptation": thermal_adaptation,
		"fat_reserve": fat_reserve,
	}

func to_dictionary() -> Dictionary:
	return to_data()

func capture_data() -> Dictionary:
	return to_data()

func apply_data(p_data: Dictionary) -> void:
	body_size = _data_float(p_data, "body_size", 1.0)
	hue = _data_float(p_data, "hue", 0.12)
	markings = _data_float(p_data, "markings", 0.25)
	leg_ratio = _data_float(p_data, "leg_ratio", 1.0)
	tail = _data_float(p_data, "tail", 0.40)
	ear = _data_float(p_data, "ear", 0.55)
	horn = _data_float(p_data, "horn", 0.10)
	coat = _data_float(p_data, "coat", 0.45)
	skull = _data_float(p_data, "skull", 0.50)
	thermal_adaptation = _data_float(p_data, "thermal_adaptation", 0.0)
	fat_reserve = _data_float(p_data, "fat_reserve", 0.35)

static func from_data(p_data: Dictionary) -> Phenotype:
	return Phenotype.new(p_data)

static func from_dictionary(p_data: Dictionary) -> Phenotype:
	return from_data(p_data)

static func _select(p_a: float, p_b: float, p_rng: RandomNumberGenerator) -> float:
	return p_a if p_rng.randf() < 0.5 else p_b

static func _mutate_value(
	p_value: float,
	p_min: float,
	p_max: float,
	p_rng: RandomNumberGenerator,
	p_rate: float,
	p_strength: float
) -> float:
	if p_rng.randf() >= p_rate:
		return p_value

	var range_size: float = p_max - p_min
	var amplitude: float = range_size * p_strength * _NORMAL_MUTATION_SCALE
	if p_rng.randf() < _RARE_MUTATION_CHANCE:
		amplitude *= _RARE_MUTATION_SCALE
	if amplitude <= 0.0:
		return p_value
	return clampf(p_value + p_rng.randf_range(-amplitude, amplitude), p_min, p_max)

static func _mutate_hue(
	p_value: float,
	p_rng: RandomNumberGenerator,
	p_rate: float,
	p_strength: float
) -> float:
	if p_rng.randf() >= p_rate:
		return p_value

	var amplitude: float = p_strength * _NORMAL_MUTATION_SCALE
	if p_rng.randf() < _RARE_MUTATION_CHANCE:
		amplitude *= _RARE_MUTATION_SCALE
	if amplitude <= 0.0:
		return p_value
	return fposmod(p_value + p_rng.randf_range(-amplitude, amplitude), 1.0)

static func _bounded_float(
	p_value: float,
	p_min: float,
	p_max: float,
	p_fallback: float
) -> float:
	if not is_finite(p_value):
		return p_fallback
	return clampf(p_value, p_min, p_max)

static func _data_float(p_data: Dictionary, p_name: String, p_fallback: float) -> float:
	var value: Variant = p_data.get(p_name, p_fallback)
	return float(value) if value != null else p_fallback
