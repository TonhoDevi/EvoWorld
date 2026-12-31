extends RefCounted

# Catálogo de cenários jogáveis. Dados puros: quem inicia o mundo é GameSession,
# quem avalia objetivos é o sistema de objetivos. O jogador nunca digita
# população; só escolhe entre as opções definidas aqui.

const FOUNDATION: String = "foundation"
const FOUR_PAIRS: String = "four_pairs"
const LIVING_ISLAND: String = "living_island"
const FIRST_DIVERGENCE: String = "first_divergence"
const SANDBOX: String = "sandbox"

const SANDBOX_POPULATIONS: Array[int] = [8, 24, 45]
const DEFAULT_SCENARIO: String = FOUNDATION
const DEFAULT_RECIPE: String = "temperate"
const GRID_SIZE: int = 48
# Teto técnico interno: continua valendo para testes e saves antigos,
# mas nunca aparece como opção de jogador.
const INTERNAL_MAX_POPULATION: int = 180

const ORDER: Array[String] = [FOUNDATION, FOUR_PAIRS, LIVING_ISLAND, FIRST_DIVERGENCE]

# Regras de objetivo (`rule.type`) interpretadas pelo sistema de objetivos:
#   survive_cycles  {cycles}            dias completos de simulação
#   influence_gained {amount}           Influência ganha (acumulada)
#   event_count     {event, count}      eventos do GameEventLog
#   attention_kinds {count}             tipos distintos de atenção observados
#   sustain_resources {cycles}          água, alimento e abrigo mantidos
#   divergence_confirmed {count}        divergências confirmadas
#   pressure_chosen {count}             pressões evolutivas escolhidas
#   lineage_compared / lineage_named    comparar e nomear no Jornal
# Falha (`failure.type`) é sempre baseada em fato da simulação:
#   deaths_exceed {count, until_cycle}  mortes acima do tolerado
#   extinction                          população zerada
#   population_fraction {value}         população abaixo de uma fração da inicial
const DEFINITIONS: Dictionary = {
	FOUNDATION: {
		"id": FOUNDATION,
		"title": "Fundação",
		"subtitle": "Dois indivíduos, uma ilha. Observe o primeiro ciclo.",
		"population": 2,
		"arrangement_pairs": 1,
		"recipe": DEFAULT_RECIPE,
		"seed": 4242,
		"life_form": 0,
		"objectives": [
			{"id": "observe_decision", "label": "Observe uma decisão nova", "rule": {"type": "influence_gained", "amount": 1}},
			{"id": "first_whisper", "label": "Sussurre curiosidade uma vez", "rule": {"type": "event_count", "event": "whisper_completed", "count": 1}},
			{"id": "first_cycle", "label": "Mantenha os dois vivos por um dia", "rule": {"type": "survive_cycles", "cycles": 1}},
		],
		"failure": {"type": "deaths_exceed", "count": 0, "until_cycle": 1},
	},
	FOUR_PAIRS: {
		"id": FOUR_PAIRS,
		"title": "Quatro Pares",
		"subtitle": "Oito indivíduos em quatro pares. Reconheça seus instintos.",
		"population": 8,
		"arrangement_pairs": 4,
		"recipe": DEFAULT_RECIPE,
		"seed": 7311,
		"life_form": 0,
		"objectives": [
			{"id": "attention_kinds", "label": "Observe três tipos de atenção", "rule": {"type": "attention_kinds", "count": 3}},
			{"id": "whisper_twice", "label": "Sussurre curiosidade duas vezes", "rule": {"type": "event_count", "event": "whisper_completed", "count": 2}},
			{"id": "two_cycles", "label": "Sustente o grupo por dois dias", "rule": {"type": "survive_cycles", "cycles": 2}},
		],
		"failure": {"type": "extinction"},
	},
	LIVING_ISLAND: {
		"id": LIVING_ISLAND,
		"title": "Ilha Viva",
		"subtitle": "Vinte e quatro indivíduos. Água, alimento e abrigo por três dias.",
		"population": 24,
		"arrangement_pairs": 0,
		"recipe": DEFAULT_RECIPE,
		"seed": 9127,
		"life_form": 0,
		"objectives": [
			{"id": "sustain", "label": "Mantenha água, alimento e abrigo por três dias", "rule": {"type": "sustain_resources", "cycles": 3}},
			{"id": "births", "label": "Veja uma nova geração nascer", "rule": {"type": "event_count", "event": "birth", "count": 1}},
		],
		"failure": {"type": "population_fraction", "value": 0.25},
	},
	FIRST_DIVERGENCE: {
		"id": FIRST_DIVERGENCE,
		"title": "Primeira Divergência",
		"subtitle": "Quarenta e cinco indivíduos. Guie uma linhagem até ela se confirmar.",
		"population": 45,
		"arrangement_pairs": 0,
		"recipe": DEFAULT_RECIPE,
		"seed": 5521,
		"life_form": 0,
		"objectives": [
			{"id": "pressure", "label": "Escolha uma pressão evolutiva", "rule": {"type": "pressure_chosen", "count": 1}},
			{"id": "confirm", "label": "Confirme uma divergência", "rule": {"type": "divergence_confirmed", "count": 1}},
			{"id": "compare", "label": "Compare a linhagem no Diário", "rule": {"type": "lineage_compared"}},
			{"id": "name", "label": "Dê um nome à linhagem", "rule": {"type": "lineage_named"}},
		],
		"failure": {"type": "extinction"},
	},
}

static func ids() -> Array[String]:
	return ORDER.duplicate()

static func has_scenario(p_id: String) -> bool:
	return DEFINITIONS.has(p_id)

static func get_definition(p_id: String) -> Dictionary:
	var key: String = p_id if DEFINITIONS.has(p_id) else DEFAULT_SCENARIO
	return (DEFINITIONS[key] as Dictionary).duplicate(true)

static func sandbox_populations() -> Array[int]:
	return SANDBOX_POPULATIONS.duplicate()

static func is_valid_sandbox_population(p_population: int) -> bool:
	return p_population in SANDBOX_POPULATIONS

# Sandbox: sem objetivos, sem falha. Valores inválidos viram o menor preset.
static func sandbox_definition(
	p_population: int,
	p_recipe: String,
	p_life_form: int,
	p_seed: int
) -> Dictionary:
	var population: int = (
		p_population if is_valid_sandbox_population(p_population) else SANDBOX_POPULATIONS[0]
	)
	return {
		"id": SANDBOX,
		"title": "Sandbox",
		"subtitle": "Mundo livre, sem objetivos.",
		"population": population,
		"arrangement_pairs": 0,
		"recipe": p_recipe if not p_recipe.is_empty() else DEFAULT_RECIPE,
		"seed": p_seed,
		"life_form": p_life_form,
		"objectives": [],
		"failure": {"type": "none"},
	}
