extends RefCounted

const GameEvents = preload("res://src/gameplay/game_events.gd")
const WhisperSystem = preload("res://src/gameplay/whisper_system.gd")

# Episódios de necessidade e descanso, lidos da fisiologia (nunca alterada).
#
# THIRST_CRITICAL / HUNGER_CRITICAL: uma vez por indivíduo e episódio. O episódio
# começa ao cruzar `WhisperSystem.CRITICAL_NEED` (95%) e só termina quando a
# necessidade cai abaixo de CLEAR_FRACTION, então oscilar em torno de 95% não
# repete o evento. REST_STARTED: a criatura passa a descansar (`resting`).
# Memória: um inteiro de bits por indivíduo, podado quando ele deixa de existir.

const CLEAR_FRACTION: float = 0.80
const BIT_THIRST: int = 1
const BIT_HUNGER: int = 2
const BIT_RESTING: int = 4

var _flags: Dictionary = {}

func tracked_count() -> int:
	return _flags.size()

func prune(p_live_ids: Dictionary) -> void:
	for id: Variant in _flags.keys():
		if not p_live_ids.has(id):
			_flags.erase(id)

func observe(p_creature: Object, p_state: RefCounted, p_step: int) -> void:
	var creature_id: int = int(p_creature.get("id"))
	var before: int = int(_flags.get(creature_id, 0))
	var flags: int = before
	var thirst: float = float(p_creature.get("thirst")) / 100.0
	var hunger: float = float(p_creature.get("hunger")) / 100.0
	if thirst >= WhisperSystem.CRITICAL_NEED and flags & BIT_THIRST == 0:
		flags |= BIT_THIRST
		p_state.events.record(GameEvents.THIRST_CRITICAL, p_step, creature_id, {"level": snappedf(thirst, 0.01)})
	elif thirst < CLEAR_FRACTION:
		flags &= ~BIT_THIRST
	if hunger >= WhisperSystem.CRITICAL_NEED and flags & BIT_HUNGER == 0:
		flags |= BIT_HUNGER
		p_state.events.record(GameEvents.HUNGER_CRITICAL, p_step, creature_id, {"level": snappedf(hunger, 0.01)})
	elif hunger < CLEAR_FRACTION:
		flags &= ~BIT_HUNGER
	if bool(p_creature.get("resting")):
		if flags & BIT_RESTING == 0:
			flags |= BIT_RESTING
			p_state.events.record(GameEvents.REST_STARTED, p_step, creature_id)
	else:
		flags &= ~BIT_RESTING
	if flags == before:
		return
	if flags == 0:
		_flags.erase(creature_id)
	else:
		_flags[creature_id] = flags
