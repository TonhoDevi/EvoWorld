extends RefCounted

const GenomeScript = preload("res://src/evolution/genome.gd")
const Traits = preload("res://src/evolution/phenotype/phenotype.gd")
const VERSION: int = 1
const THRESHOLD: float = 0.20

static func fingerprint(genome: GenomeScript) -> Dictionary:
	var body: Traits = genome.get_phenotype()
	return {
		"schema_version": VERSION,
		"genes": [
			_unit(genome.speed, 0.65, 1.5),
			_unit(genome.metabolism, 0.55, 1.35),
			_unit(genome.perception, 0.65, 1.5),
			_unit(genome.lifespan, 45.0, 110.0),
			_unit(genome.disease_resistance, 0.45, 1.75),
			_unit(genome.rest_efficiency, 0.55, 1.45),
			genome.swimming_capacity,
		],
		"body": [
			_unit(body.body_size, Traits.BODY_SIZE_MIN, Traits.BODY_SIZE_MAX),
			_unit(body.leg_ratio, Traits.LEG_RATIO_MIN, Traits.LEG_RATIO_MAX),
			_unit(body.thermal_adaptation, Traits.THERMAL_ADAPTATION_MIN, Traits.THERMAL_ADAPTATION_MAX),
			body.fat_reserve,
		],
	}

static func _unit(value: float, low: float, high: float) -> float:
	return clampf(inverse_lerp(low, high, value), 0.0, 1.0)

static func valid(data: Dictionary) -> bool:
	if data.get("schema_version") != VERSION:
		return false
	for key: String in ["genes", "body"]:
		var values: Variant = data.get(key)
		if not values is Array or values.size() != (7 if key == "genes" else 4):
			return false
		for value: Variant in values:
			if not (value is float or value is int) or not is_finite(value) or value < 0 or value > 1:
				return false
	return true

static func compare(a: Dictionary, b: Dictionary) -> float:
	if not valid(a) or not valid(b):
		return NAN
	return 0.70 * _mean_delta(a.genes, b.genes) + 0.30 * _mean_delta(a.body, b.body)

static func _mean_delta(a: Array, b: Array) -> float:
	var total: float = 0.0
	for i in range(a.size()):
		total += absf(float(a[i]) - float(b[i]))
	return total / a.size()

static func qualifies(distance: float) -> bool:
	return is_finite(distance) and distance + 1e-12 >= THRESHOLD
