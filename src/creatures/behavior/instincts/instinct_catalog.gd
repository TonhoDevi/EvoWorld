extends RefCounted

# Catálogo dos perfis de instinto por Forma de vida e suas descrições pt-BR
# (ficha da criatura e Diário). Perfis são compartilhados e somente leitura.

const InstinctProfileScript = preload("res://src/creatures/behavior/instincts/instinct_profile.gd")
const MammalInstinctScript = preload("res://src/creatures/behavior/instincts/mammal_instinct.gd")
const ReptileInstinctScript = preload("res://src/creatures/behavior/instincts/reptile_instinct.gd")
const BirdInstinctScript = preload("res://src/creatures/behavior/instincts/bird_instinct.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")

const DESCRIPTION_THRESHOLD: float = 0.03

static var _cache: Dictionary = {}

static func neutral() -> InstinctProfileScript:
	if not _cache.has(InstinctProfileScript.NEUTRAL_KIND):
		_cache[InstinctProfileScript.NEUTRAL_KIND] = InstinctProfileScript.new()
	return _cache[InstinctProfileScript.NEUTRAL_KIND]

static func for_kind(p_kind: Variant) -> InstinctProfileScript:
	var kind_id: int = LifeFormScript.normalize(p_kind)
	if not _cache.has(kind_id):
		match kind_id:
			LifeFormScript.Kind.REPTILE:
				_cache[kind_id] = ReptileInstinctScript.build()
			LifeFormScript.Kind.BIRD:
				_cache[kind_id] = BirdInstinctScript.build()
			_:
				_cache[kind_id] = MammalInstinctScript.build()
	return _cache[kind_id]

# Linhas curtas: vantagens primeiro, depois custos.
static func describe(p_kind: Variant) -> Array[String]:
	var split: Dictionary = trade_offs(p_kind)
	var lines: Array[String] = []
	for line: String in split["gains"]:
		lines.append(line)
	for line: String in split["costs"]:
		lines.append(line)
	return lines

static func trade_offs(p_kind: Variant) -> Dictionary:
	var profile: InstinctProfileScript = for_kind(p_kind)
	var gains: Array[String] = []
	var costs: Array[String] = []
	for entry: Array in InstinctProfileScript.COEFFICIENTS:
		var field: String = str(entry[0])
		var value: float = profile.get_coefficient(field)
		if absf(value - 1.0) < DESCRIPTION_THRESHOLD:
			continue
		var line: String = _describe_coefficient(profile, field, str(entry[1]), value)
		if (value > 1.0) == bool(entry[2]):
			gains.append(line)
		else:
			costs.append(line)
	return {"gains": gains, "costs": costs}

static func _describe_coefficient(
	p_profile: InstinctProfileScript,
	p_field: String,
	p_label: String,
	p_value: float
) -> String:
	match p_field:
		"cold_limit_scale":
			return "Sofre frio abaixo de %d °C" % roundi(p_profile.cold_limit())
		"heat_limit_scale":
			return "Tolera calor até %d °C" % roundi(p_profile.heat_limit())
	var percent: int = roundi((p_value - 1.0) * 100.0)
	return "%s %s%d%%" % [p_label, "+" if percent >= 0 else "-", absi(percent)]
