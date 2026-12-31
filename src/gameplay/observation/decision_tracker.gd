extends RefCounted

const GameEvents = preload("res://src/gameplay/game_events.gd")
const InfluenceSystem = preload("res://src/gameplay/influence_system.gd")
const BehaviorTypesScript = preload("res://src/creatures/behavior/behavior_types.gd")

# Primeira decisão nova observada.
#
# Regra: a primeira vez que um indivíduo adota um objetivo comportamental
# (`current_goal` ≠ NONE) de um tipo que ele ainda não tinha adotado é um fato
# `NEW_DECISION_OBSERVED` e concede `Source.FIRST_DECISION` (chave
# "creature:<id>:goal:<goal>", idempotente no `InfluenceSystem`). O teto diário
# do sistema só ATRASA a recompensa: a decisão fica numa fila curta e é paga
# (na ordem) quando o teto reabre ou o saldo deixa de estar cheio.
#
# Memória de execução, O(população): uma máscara de bits por indivíduo e uma
# fila limitada. Depois de restaurar um save, decisões já pagas não geram
# evento de novo (a chave de Influência persiste); as ainda não pagas podem.

const MAX_PENDING: int = 64

var _goal_masks: Dictionary = {}
var _pending: Array[Dictionary] = []
var _blocked_signature: int = -1

func tracked_count() -> int:
	return _goal_masks.size()

func prune(p_live_ids: Dictionary) -> void:
	for id: Variant in _goal_masks.keys():
		if not p_live_ids.has(id):
			_goal_masks.erase(id)

func observe(p_creature: Object, p_state: RefCounted, p_step: int) -> void:
	var goal: int = int(p_creature.get("current_goal"))
	if goal <= BehaviorTypesScript.GoalId.NONE or goal >= BehaviorTypesScript.GOAL_COUNT:
		return
	var bit: int = 1 << goal
	var creature_id: int = int(p_creature.get("id"))
	var mask: int = int(_goal_masks.get(creature_id, 0))
	if mask & bit != 0:
		return
	_goal_masks[creature_id] = mask | bit
	var key: String = "creature:%d:goal:%d" % [creature_id, goal]
	if p_state.influence.has_rewarded(InfluenceSystem.Source.FIRST_DECISION, key):
		return
	p_state.events.record(
		GameEvents.NEW_DECISION_OBSERVED, p_step, creature_id,
		{"goal": String(BehaviorTypesScript.goal_name(goal)), "key": key}
	)
	_pending.append({"key": key, "creature_id": creature_id})
	if _pending.size() > MAX_PENDING:
		_pending.pop_front()

# Paga a fila na ordem. Uma falha (teto diário, saldo cheio) bloqueia o restante
# até o dia ou o saldo mudarem, então o custo por passe é O(pagos + 1).
func flush(p_state: RefCounted, p_step: int, p_day: int) -> void:
	if _pending.is_empty():
		return
	var signature: int = p_day * (InfluenceSystem.MAX_BALANCE + 1) + p_state.influence.balance
	if signature == _blocked_signature:
		return
	while not _pending.is_empty():
		var item: Dictionary = _pending[0]
		var gained: int = p_state.influence.grant(
			InfluenceSystem.Source.FIRST_DECISION, str(item["key"]), p_step, p_day, "decision"
		)
		if gained <= 0:
			_blocked_signature = signature
			return
		_pending.pop_front()
		p_state.events.record(
			GameEvents.INFLUENCE_GAINED, p_step, int(item["creature_id"]),
			{"amount": gained, "source": "first_decision", "key": str(item["key"])}
		)
		signature = p_day * (InfluenceSystem.MAX_BALANCE + 1) + p_state.influence.balance
	_blocked_signature = -1
