extends RefCounted

const GameEvents = preload("res://src/gameplay/game_events.gd")
const ObjectiveProgress = preload("res://src/gameplay/objectives/objective_progress.gd")

# Interpreta `rule` de objetivo do `ScenarioCatalog` (tipos listados lá).
# Toda regra devolve {current, target}: cumprida quando current >= target.
# Só lê a sessão (estado de jogo + fatos da simulação); nunca a altera.

const SURVIVE_CYCLES: String = "survive_cycles"
const INFLUENCE_GAINED: String = "influence_gained"
const EVENT_COUNT: String = "event_count"
const ATTENTION_KINDS: String = "attention_kinds"
const SUSTAIN_RESOURCES: String = "sustain_resources"
const DIVERGENCE_CONFIRMED: String = "divergence_confirmed"
const PRESSURE_CHOSEN: String = "pressure_chosen"
const LINEAGE_COMPARED: String = "lineage_compared"
const LINEAGE_NAMED: String = "lineage_named"

const RULE_TYPES: Array[String] = [
	SURVIVE_CYCLES, INFLUENCE_GAINED, EVENT_COUNT, ATTENTION_KINDS,
	SUSTAIN_RESOURCES, DIVERGENCE_CONFIRMED, PRESSURE_CHOSEN,
	LINEAGE_COMPARED, LINEAGE_NAMED,
]

# O Diário aciona estas duas regras gravando a flag em `state.journal_state`.
const JOURNAL_FLAG_COMPARED: String = "lineage_compared"
const JOURNAL_FLAG_NAMED: String = "lineage_named"

static func is_known(p_type: String) -> bool:
	return p_type in RULE_TYPES

static func set_journal_flag(p_state: RefCounted, p_flag: String) -> void:
	p_state.journal_state[p_flag] = true

static func is_met(p_rule: Dictionary, p_session: RefCounted) -> bool:
	var progress: Dictionary = progress_of(p_rule, p_session)
	return int(progress["current"]) >= int(progress["target"])

static func progress_of(p_rule: Dictionary, p_session: RefCounted) -> Dictionary:
	var state: RefCounted = p_session.state
	match str(p_rule.get("type", "")):
		SURVIVE_CYCLES:
			var cycles: int = int(p_rule.get("cycles", 1))
			var alive: bool = p_session.core.creatures.get_population() > 0
			return _make(mini(p_session.completed_cycles(), cycles) if alive else 0, cycles)
		INFLUENCE_GAINED:
			var amount: int = int(p_rule.get("amount", 1))
			return _make(mini(state.influence.lifetime_earned, amount), amount)
		EVENT_COUNT:
			var count: int = int(p_rule.get("count", 1))
			var total: int = state.events.count(StringName(str(p_rule.get("event", ""))))
			return _make(mini(total, count), count)
		ATTENTION_KINDS:
			var kinds: int = int(p_rule.get("count", 1))
			return _make(mini(ObjectiveProgress.attention_kind_count(state.objective_progress), kinds), kinds)
		SUSTAIN_RESOURCES:
			var days: int = int(p_rule.get("cycles", 1))
			return _make(mini(ObjectiveProgress.sustain_streak(state.objective_progress), days), days)
		DIVERGENCE_CONFIRMED:
			return _event_progress(state, GameEvents.DIVERGENCE_CONFIRMED, int(p_rule.get("count", 1)))
		PRESSURE_CHOSEN:
			return _event_progress(state, GameEvents.PRESSURE_CHOSEN, int(p_rule.get("count", 1)))
		LINEAGE_COMPARED:
			return _make(1 if bool(state.journal_state.get(JOURNAL_FLAG_COMPARED, false)) else 0, 1)
		LINEAGE_NAMED:
			return _make(1 if bool(state.journal_state.get(JOURNAL_FLAG_NAMED, false)) else 0, 1)
		_:
			# Regra desconhecida nunca é cumprida (um teste do catálogo a denuncia).
			return _make(0, 1)

static func _event_progress(p_state: RefCounted, p_event: StringName, p_count: int) -> Dictionary:
	return _make(mini(p_state.events.count(p_event), p_count), p_count)

static func _make(p_current: int, p_target: int) -> Dictionary:
	return {"current": p_current, "target": maxi(p_target, 1)}
