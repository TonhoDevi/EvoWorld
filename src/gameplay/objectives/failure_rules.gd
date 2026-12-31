extends RefCounted

# Condições de falha do `ScenarioCatalog` (`failure.type`). Sempre baseadas em
# fato da simulação (mortes, população), nunca em pontuação. Só lê a sessão.

const DEATHS_EXCEED: String = "deaths_exceed"
const EXTINCTION: String = "extinction"
const POPULATION_FRACTION: String = "population_fraction"
const NONE: String = "none"

const FAILURE_TYPES: Array[String] = [DEATHS_EXCEED, EXTINCTION, POPULATION_FRACTION, NONE]

static func is_known(p_type: String) -> bool:
	return p_type in FAILURE_TYPES

# Devolve {} quando não há falha; senão {type, ...fatos} para o resumo final.
static func check(p_failure: Dictionary, p_session: RefCounted) -> Dictionary:
	var population: int = p_session.core.creatures.get_population()
	match str(p_failure.get("type", NONE)):
		DEATHS_EXCEED:
			var deaths: int = p_session.core.creatures.death_count
			var allowed: int = int(p_failure.get("count", 0))
			var until_cycle: int = int(p_failure.get("until_cycle", 1))
			if deaths > allowed and p_session.completed_cycles() < until_cycle:
				return {"type": DEATHS_EXCEED, "deaths": deaths, "population": population}
		EXTINCTION:
			if population <= 0:
				return {"type": EXTINCTION, "deaths": p_session.core.creatures.death_count, "population": 0}
		POPULATION_FRACTION:
			var initial: int = int(p_session.definition.get("population", 0))
			var minimum: float = float(p_failure.get("value", 0.0)) * float(initial)
			if initial > 0 and float(population) < minimum:
				return {
					"type": POPULATION_FRACTION,
					"deaths": p_session.core.creatures.death_count,
					"population": population,
				}
	return {}
