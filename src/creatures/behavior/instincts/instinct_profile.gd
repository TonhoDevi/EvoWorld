extends RefCounted

# Coeficientes de instinto de uma Forma de vida. Todos são multiplicadores sobre
# as regras comuns de sobrevivência (1.0 = referência neutra): escalam custos,
# ritmos e alcances já existentes e nunca criam metas, regras de morte ou de
# reprodução. Cada vantagem de uma forma é paga por um custo em outro coeficiente.

const NEUTRAL_KIND: int = -1
const MIN_COEFFICIENT: float = 0.5
const MAX_COEFFICIENT: float = 1.6
const COLD_LIMIT_C: float = 12.0
const HEAT_LIMIT_C: float = 34.0
const THERMAL_SPAN_C: float = 12.0

# [campo, rótulo para a ficha, maior_é_melhor]
const COEFFICIENTS: Array = [
	["basal_metabolism", "Metabolismo basal", false],
	["movement_cost", "Custo de movimento", false],
	["cold_limit_scale", "Limite de frio", false],
	["heat_limit_scale", "Limite de calor", true],
	["fatigue_rate", "Ritmo de cansaço", false],
	["rest_recovery", "Recuperação no descanso", true],
	["perception_range", "Alcance de percepção", true],
	["curiosity", "Curiosidade", true],
	["sociability", "Sociabilidade", true],
	["familiarity_pull", "Vínculo com lugares", true],
	["shelter_seeking", "Procura de abrigo", false],
	["water_consumption", "Consumo de água", false],
	["exploration_pace", "Passo de exploração", true],
	["memory_reach", "Alcance da memória", true],
]

var kind: int = NEUTRAL_KIND
var basal_metabolism: float = 1.0
var movement_cost: float = 1.0
var cold_limit_scale: float = 1.0
var heat_limit_scale: float = 1.0
var fatigue_rate: float = 1.0
var rest_recovery: float = 1.0
var perception_range: float = 1.0
var curiosity: float = 1.0
var sociability: float = 1.0
var familiarity_pull: float = 1.0
var shelter_seeking: float = 1.0
var water_consumption: float = 1.0
var exploration_pace: float = 1.0
var memory_reach: float = 1.0

static func coefficient_names() -> Array[String]:
	var names: Array[String] = []
	for entry: Array in COEFFICIENTS:
		names.append(str(entry[0]))
	return names

func get_coefficient(p_name: String) -> float:
	return float(get(p_name))

func cold_limit() -> float:
	return COLD_LIMIT_C * cold_limit_scale

func heat_limit() -> float:
	return HEAT_LIMIT_C * heat_limit_scale

# Estresse térmico sem teto; o perfil neutro reproduz a faixa de conforto 12–34 °C.
func thermal_stress(p_temperature: float) -> float:
	var cold: float = cold_limit()
	if p_temperature < cold:
		return (cold - p_temperature) / THERMAL_SPAN_C
	var heat: float = heat_limit()
	if p_temperature > heat:
		return (p_temperature - heat) / THERMAL_SPAN_C
	return 0.0
