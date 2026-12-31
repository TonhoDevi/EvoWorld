extends RefCounted

# Leitura de estado para a HUD: transforma a sessão em dados prontos para
# exibir (textos curtos, frações 0..1). Nunca altera a sessão.

const Phrases = preload("res://src/ui/hud/hud_phrases.gd")
const InfluenceSystem = preload("res://src/gameplay/influence_system.gd")
const GameSessionState = preload("res://src/gameplay/game_session_state.gd")

static func clock(p_session: RefCounted) -> Dictionary:
	if p_session == null or p_session.core == null:
		return {"day": 1, "part": "Manhã", "weather": 0, "night": false, "weather_name": ""}
	var day_cycle: Object = p_session.core.day_cycle
	var phase: float = float(day_cycle.phase)
	var weather: int = int(day_cycle.weather)
	var night: bool = Phrases.is_night(phase)
	return {
		"day": int(p_session.completed_cycles()) + 1,
		"part": Phrases.day_part(phase),
		"weather": weather,
		"night": night,
		"weather_name": Phrases.weather_name(weather),
	}

static func clock_text(p_clock: Dictionary) -> String:
	return "Dia %d · %s" % [int(p_clock["day"]), str(p_clock["part"])]

static func influence(p_session: RefCounted) -> int:
	if p_session == null:
		return 0
	return int(p_session.state.influence.balance)

# Texto do objetivo em andamento; vazio no Sandbox ou sem objetivos.
static func objective_text(p_session: RefCounted) -> String:
	if p_session == null or not p_session.state.is_scenario():
		return ""
	var state: GameSessionState = p_session.state
	if state.scenario_status == GameSessionState.ScenarioStatus.COMPLETED:
		return "Cenário concluído"
	if state.scenario_status == GameSessionState.ScenarioStatus.FAILED:
		return "O cenário terminou"
	for objective: Variant in p_session.definition.get("objectives", []):
		if objective is Dictionary and not str(objective.get("id", "")) in state.completed_objectives:
			return str(objective.get("label", ""))
	return ""

static func creature(p_session: RefCounted, p_creature_id: int) -> Dictionary:
	if p_session == null or p_creature_id < 0:
		return {}
	var found: Object = p_session.find_creature(p_creature_id)
	if found == null or not bool(found.get("alive")):
		return {}
	var core: Object = p_session.core
	return {
		"id": p_creature_id,
		"name": "Criatura %d" % p_creature_id,
		"form": LifeForm.label(core.life_form),
		"stage": Phrases.life_stage(str(core.creatures.get_life_stage(found))),
		"generation": int(found.get("generation")),
		"thirst": satisfaction(float(found.get("thirst"))),
		"hunger": satisfaction(float(found.get("hunger"))),
		"rest": satisfaction(float(found.get("tiredness"))),
		"intention": Phrases.intention(int(found.get("current_goal")), int(found.get("current_action"))),
	}

# As necessidades da simulação crescem de 0 (satisfeita) a 100 (crítica).
static func satisfaction(p_need: float) -> float:
	return clampf(1.0 - p_need / 100.0, 0.0, 1.0)

# Resumo de uma linha: "Mamífero · Adulto · fundador".
static func identity_line(p_summary: Dictionary) -> String:
	var parts: Array[String] = [str(p_summary["form"])]
	if not str(p_summary["stage"]).is_empty():
		parts.append(str(p_summary["stage"]))
	var generation: int = int(p_summary["generation"])
	parts.append("fundador" if generation <= 0 else "geração %d" % generation)
	return " · ".join(parts)

# Estado do botão Sussurrar para a criatura: {enabled, reason}.
static func whisper_state(p_session: RefCounted) -> Dictionary:
	if p_session == null:
		return {"enabled": false, "reason": "Sem mundo ativo"}
	if not p_session.state.influence.can_afford(InfluenceSystem.WHISPER_COST):
		return {
			"enabled": false,
			"reason": "Falta Influência (%d necessárias)" % InfluenceSystem.WHISPER_COST,
		}
	return {"enabled": true, "reason": ""}
