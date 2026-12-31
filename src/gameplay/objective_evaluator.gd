extends RefCounted

const GameEvents = preload("res://src/gameplay/game_events.gd")
const GameSessionState = preload("res://src/gameplay/game_session_state.gd")
const ObjectiveRules = preload("res://src/gameplay/objectives/objective_rules.gd")
const FailureRules = preload("res://src/gameplay/objectives/failure_rules.gd")

# Avalia objetivos e falha do cenário contra a `GameSession`. Dados puros e
# determinísticos, sem Node. É idempotente: cada objetivo avança uma única vez
# e, depois de concluído ou falho, o cenário não é reavaliado.
# Ordem: a falha (fato) vem primeiro; objetivos só avançam enquanto RUNNING.

static func evaluate(p_session: RefCounted) -> void:
	var state: GameSessionState = p_session.state
	if not state.is_scenario() or state.scenario_status != GameSessionState.ScenarioStatus.RUNNING:
		return
	var step: int = p_session.core.step_count
	var failure: Dictionary = FailureRules.check(
		p_session.definition.get("failure", {}), p_session
	)
	if not failure.is_empty():
		state.scenario_status = GameSessionState.ScenarioStatus.FAILED
		state.events.record(GameEvents.SCENARIO_FAILED, step, -1, failure)
		return
	var objectives: Array = p_session.definition.get("objectives", [])
	for objective: Dictionary in objectives:
		var id: String = str(objective.get("id", ""))
		if id.is_empty() or id in state.completed_objectives:
			continue
		if not ObjectiveRules.is_met(objective.get("rule", {}), p_session):
			continue
		state.completed_objectives.append(id)
		state.events.record(
			GameEvents.OBJECTIVE_ADVANCED, step, -1,
			{
				"objective": id,
				"label": str(objective.get("label", "")),
				"done": state.completed_objectives.size(),
				"total": objectives.size(),
			}
		)
	if not objectives.is_empty() and state.completed_objectives.size() >= objectives.size():
		state.scenario_status = GameSessionState.ScenarioStatus.COMPLETED
		state.events.record(
			GameEvents.SCENARIO_COMPLETED, step, -1,
			{"scenario": state.scenario_id, "cycles": p_session.completed_cycles()}
		)

# Estado de cada objetivo para a HUD: [{id, label, done, current, target}].
static func describe(p_session: RefCounted) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var state: GameSessionState = p_session.state
	for objective: Dictionary in p_session.definition.get("objectives", []):
		var id: String = str(objective.get("id", ""))
		var progress: Dictionary = ObjectiveRules.progress_of(objective.get("rule", {}), p_session)
		var done: bool = id in state.completed_objectives
		rows.append({
			"id": id,
			"label": str(objective.get("label", "")),
			"done": done,
			"current": int(progress["target"]) if done else int(progress["current"]),
			"target": int(progress["target"]),
		})
	return rows

# Primeiro objetivo ainda aberto ({} quando não há objetivos ou todos foram cumpridos).
static func current_objective(p_session: RefCounted) -> Dictionary:
	for row: Dictionary in describe(p_session):
		if not bool(row["done"]):
			return row
	return {}
