extends RefCounted

# Anatomia herdável do rig de close-up. Funções puras e determinísticas:
# só leem traços JÁ existentes do fenótipo/genoma e nunca consomem RNG.

const LifeFormScript = preload("res://src/creatures/life_form.gd")

const PATTERN_NONE: int = 0
const PATTERN_SPOTS: int = 1
const PATTERN_STRIPES: int = 2
const PATTERN_SADDLE: int = 3
const PATTERN_PATCHES: int = 4
const PATTERN_BANDS: int = 5
const PATTERN_DIAMONDS: int = 6
const PATTERN_BARRING: int = 7
const PATTERN_MASK: int = 8

const MAMMAL_PATTERNS: Array[int] = [
	PATTERN_STRIPES,
	PATTERN_SPOTS,
	PATTERN_SADDLE,
	PATTERN_PATCHES,
]
const REPTILE_PATTERNS: Array[int] = [
	PATTERN_BANDS,
	PATTERN_DIAMONDS,
	PATTERN_SPOTS,
	PATTERN_STRIPES,
]
const BIRD_PATTERNS: Array[int] = [
	PATTERN_BARRING,
	PATTERN_MASK,
	PATTERN_SPOTS,
	PATTERN_SADDLE,
]


static func describe(p_life_form: int, p_creature: Variant = null) -> Dictionary:
	return describe_traits(p_life_form, traits_from(p_creature))


static func traits_from(p_creature: Variant) -> Dictionary:
	var traits: Dictionary = {
		"body_size": 1.0,
		"hue": 0.12,
		"markings": 0.25,
		"leg_ratio": 1.0,
		"tail": 0.40,
		"ear": 0.55,
		"horn": 0.10,
		"coat": 0.45,
		"skull": 0.50,
		"thermal_adaptation": 0.0,
		"fat_reserve": 0.35,
		"speed": 1.0,
		"perception": 1.0,
		"sex": 0.0,
		"swimming": 0.0,
	}
	if p_creature == null:
		return traits
	var genome: Variant = p_creature.get("genome")
	if genome == null:
		return traits
	traits["speed"] = float(genome.get("speed"))
	traits["perception"] = float(genome.get("perception"))
	traits["sex"] = float(genome.get("sex"))
	var swimming: Variant = genome.get("swimming_capacity")
	if swimming != null:
		traits["swimming"] = float(swimming)
	var phenotype: Variant = genome.get("phenotype")
	if phenotype == null:
		return traits
	for key: String in [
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
	]:
		traits[key] = float(phenotype.get(key))
	return traits


static func describe_traits(p_life_form: int, p_traits: Dictionary) -> Dictionary:
	var form: int = clampi(p_life_form, 0, 2)
	var body_size: float = clampf(float(p_traits.get("body_size", 1.0)), 0.65, 1.5)
	var hue: float = fposmod(float(p_traits.get("hue", 0.12)), 1.0)
	var markings: float = clampf(float(p_traits.get("markings", 0.25)), 0.0, 1.0)
	var leg_ratio: float = clampf(float(p_traits.get("leg_ratio", 1.0)), 0.65, 1.45)
	var tail: float = clampf(float(p_traits.get("tail", 0.4)), 0.0, 1.0)
	var ear: float = clampf(float(p_traits.get("ear", 0.55)), 0.0, 1.0)
	var horn: float = clampf(float(p_traits.get("horn", 0.1)), 0.0, 1.0)
	var coat: float = clampf(float(p_traits.get("coat", 0.45)), 0.0, 1.0)
	var skull: float = clampf(float(p_traits.get("skull", 0.5)), 0.0, 1.0)
	var thermal: float = clampf(float(p_traits.get("thermal_adaptation", 0.0)), -1.0, 1.0)
	var fat: float = clampf(float(p_traits.get("fat_reserve", 0.35)), 0.0, 1.0)
	var speed: float = clampf(float(p_traits.get("speed", 1.0)), 0.4, 2.0)
	var perception: float = clampf(float(p_traits.get("perception", 1.0)), 0.5, 1.6)
	var sex: float = clampf(float(p_traits.get("sex", 0.0)), 0.0, 1.0)
	var swimming: float = clampf(float(p_traits.get("swimming", 0.0)), 0.0, 1.0)

	var leg_norm: float = (leg_ratio - 0.65) / 0.80
	var size_norm: float = (body_size - 0.65) / 0.85
	var thermal_warm: float = thermal * 0.5 + 0.5
	var fat_norm: float = clampf((fat - 0.10) / 0.65, 0.0, 1.0)
	var speed_norm: float = clampf((speed - 0.7) / 0.9, 0.0, 1.0)

	# Hash determinístico dos traços quantizados: parentes próximos compartilham
	# o mesmo padrão, mas a variação individual de proporção continua estável.
	var family_hash: int = _hash_ints([
		roundi(hue * 24.0),
		roundi(markings * 6.0),
		roundi(coat * 6.0),
		roundi(skull * 6.0),
		form,
	])
	var body_hash: int = _hash_ints([
		roundi(hue * 48.0),
		roundi(leg_norm * 12.0),
		roundi(tail * 12.0),
		roundi(ear * 12.0),
		roundi(fat * 12.0),
		roundi(size_norm * 12.0),
		form,
	])
	var jitter_a: float = _unit(body_hash, 11) * 2.0 - 1.0
	var jitter_b: float = _unit(body_hash, 23) * 2.0 - 1.0
	var jitter_c: float = _unit(body_hash, 37) * 2.0 - 1.0

	var pattern_pool: Array[int] = MAMMAL_PATTERNS
	if form == LifeFormScript.Kind.REPTILE:
		pattern_pool = REPTILE_PATTERNS
	elif form == LifeFormScript.Kind.BIRD:
		pattern_pool = BIRD_PATTERNS
	var pattern_kind: int = pattern_pool[family_hash % pattern_pool.size()]
	var pattern_strength: float = smoothstep(0.04, 0.55, markings) * lerpf(0.55, 1.0, markings)
	if markings < 0.04:
		pattern_kind = PATTERN_NONE

	var accent_hue: float = fposmod(
		hue + lerpf(-0.08, 0.10, _unit(family_hash, 5)) + (0.5 if form == LifeFormScript.Kind.BIRD else 0.0) * 0.0,
		1.0
	)
	var accent_color: Color = Color.from_hsv(
		accent_hue,
		lerpf(0.55, 0.85, _unit(family_hash, 7)),
		lerpf(0.78, 0.95, _unit(family_hash, 9))
	)

	var male_display: float = 1.0 + 0.10 * sex
	var anatomy: Dictionary = {
		"form": form,
		"body_size": body_size,
		"girth": lerpf(0.86, 1.20, fat_norm) + (0.5 - thermal_warm) * 0.10,
		"trunk_len": clampf(
			1.0 + (1.0 - leg_norm) * 0.08 + speed_norm * 0.05 + jitter_a * 0.04,
			0.90,
			1.14
		),
		"leg_len": lerpf(0.80, 1.24, leg_norm) * (1.0 + (thermal_warm - 0.5) * 0.10),
		"leg_thick": clampf(
			lerpf(0.88, 1.12, size_norm) + (fat_norm - 0.5) * 0.12 + (0.5 - thermal_warm) * 0.10,
			0.80,
			1.28
		),
		"neck_len": clampf(lerpf(0.82, 1.28, pow(leg_norm, 0.8)) + jitter_b * 0.05, 0.74, 1.36),
		"neck_rise": clampf(0.35 + leg_norm * 0.35 + (perception - 1.0) * 0.25, 0.0, 1.0),
		"back_arch": clampf(
			(speed_norm - 0.45) * 0.55 + jitter_c * 0.12 - (fat_norm - 0.4) * 0.25,
			-0.35,
			0.45
		),
		"head_w": lerpf(1.16, 0.84, skull) * lerpf(1.06, 0.95, size_norm),
		"head_h": lerpf(1.06, 0.94, skull) * lerpf(1.06, 0.95, size_norm),
		"head_len": lerpf(0.88, 1.24, skull) * lerpf(1.04, 0.96, size_norm),
		"eye_size": clampf(
			lerpf(0.92, 1.14, (perception - 0.65) / 0.95) * lerpf(1.08, 0.94, size_norm),
			0.85,
			1.25
		),
		"ear_scale": lerpf(0.55, 1.45, ear) * (1.0 + 0.18 * thermal),
		"ear_tilt": clampf(0.5 + jitter_a * 0.25 + (ear - 0.5) * 0.2, 0.0, 1.0),
		"horn_scale": (0.015 + sqrt(horn) * 0.985) * male_display,
		"horn_curl": clampf(0.5 + jitter_b * 0.5, 0.0, 1.0),
		"tail_len": lerpf(0.55, 1.45, tail),
		"tail_thick": lerpf(0.80, 1.30, tail) * lerpf(0.9, 1.15, coat),
		"tail_curl": clampf(0.5 + jitter_c * 0.5, 0.0, 1.0),
		"crest_scale": lerpf(0.5, 1.5, ear) * (1.0 + 0.14 * thermal) * male_display,
		"wing_scale": lerpf(0.82, 1.18, ear) * (1.0 + 0.10 * thermal),
		"coat_length": coat,
		"coat_density": clampf(coat * 0.78 + (1.0 - thermal_warm) * 0.22, 0.0, 1.0),
		"fat": fat_norm,
		"web": swimming,
		"foot_size": lerpf(0.92, 1.12, size_norm) * (1.0 + swimming * 0.18),
		"warm": thermal_warm,
		"male": sex,
		"pattern_kind": pattern_kind,
		"pattern_strength": pattern_strength,
		"pattern_scale": lerpf(0.8, 1.6, _unit(family_hash, 3)),
		"pattern_seed": _unit(family_hash, 13) * 64.0,
		"accent_color": accent_color,
		"accent_mix": lerpf(0.0, 0.35, _unit(family_hash, 17)),
		"family_hash": family_hash,
	}
	anatomy["signature"] = signature_of(anatomy)
	return anatomy


# A assinatura cobre apenas campos que alteram a geometria; é a chave de cache
# de malhas e o critério de "mesmo indivíduo" no pool de rigs.
static func signature_of(p_anatomy: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for key: String in [
		"form",
		"girth",
		"trunk_len",
		"leg_len",
		"leg_thick",
		"neck_len",
		"neck_rise",
		"back_arch",
		"head_w",
		"head_h",
		"head_len",
		"eye_size",
		"ear_scale",
		"ear_tilt",
		"horn_scale",
		"horn_curl",
		"tail_len",
		"tail_thick",
		"tail_curl",
		"crest_scale",
		"wing_scale",
		"coat_length",
		"fat",
		"web",
		"foot_size",
	]:
		parts.append("%s=%d" % [key, roundi(float(p_anatomy.get(key, 0.0)) * 200.0)])
	return ",".join(parts)


static func _hash_ints(p_values: Array) -> int:
	var hash_value: int = 0x2545F491
	for value: Variant in p_values:
		hash_value = _mix(hash_value, int(value))
	return hash_value


static func _mix(p_hash: int, p_value: int) -> int:
	var mixed: int = (p_hash ^ (p_value + 0x9E3779B9 + (p_hash << 6) + (p_hash >> 2))) & 0x7FFFFFFF
	mixed = ((mixed ^ (mixed >> 15)) * 0x2C1B3C6D) & 0x7FFFFFFF
	mixed = ((mixed ^ (mixed >> 12)) * 0x297A2D39) & 0x7FFFFFFF
	return mixed ^ (mixed >> 15)


static func _unit(p_hash: int, p_salt: int) -> float:
	return float(_mix(p_hash, p_salt) & 0xFFFF) / 65535.0
