extends RefCounted

# IDs estáveis dos eventos de jogo. Nunca renomeie: saves, Diário e objetivos
# referenciam estes valores por texto.

# Eventos de domínio: já acontecem na simulação.
const BIRTH: StringName = &"birth"
const DEATH: StringName = &"death"
const THIRST_CRITICAL: StringName = &"thirst_critical"
const HUNGER_CRITICAL: StringName = &"hunger_critical"
const REST_STARTED: StringName = &"rest_started"
const ENCOUNTER: StringName = &"encounter"
const DIVERGENCE_CANDIDATE: StringName = &"divergence_candidate"
const DIVERGENCE_CONFIRMED: StringName = &"divergence_confirmed"
const LINEAGE_EXTINCT: StringName = &"lineage_extinct"
const PHOTO_TAKEN: StringName = &"photo_taken"
const NEW_DECISION_OBSERVED: StringName = &"new_decision_observed"

# Eventos de sessão e cenário.
const SCENARIO_STARTED: StringName = &"scenario_started"
const OBJECTIVE_ADVANCED: StringName = &"objective_advanced"
const SCENARIO_COMPLETED: StringName = &"scenario_completed"
const SCENARIO_FAILED: StringName = &"scenario_failed"
const MODE_CHANGED: StringName = &"mode_changed"

# Influência.
const INFLUENCE_GAINED: StringName = &"influence_gained"
const INFLUENCE_SPENT: StringName = &"influence_spent"

# Sussurrar curiosidade: um resultado por comando, sempre registrado.
const WHISPER_ACCEPTED: StringName = &"whisper_accepted"
const WHISPER_REFUSED: StringName = &"whisper_refused"
const WHISPER_BLOCKED: StringName = &"whisper_blocked"
const WHISPER_INTERRUPTED: StringName = &"whisper_interrupted"
const WHISPER_COMPLETED: StringName = &"whisper_completed"

# Pressão evolutiva.
const PRESSURE_CHOSEN: StringName = &"pressure_chosen"
const PRESSURE_BIRTH: StringName = &"pressure_birth"
const PRESSURE_ENDED: StringName = &"pressure_ended"

const ALL: Array[StringName] = [
	BIRTH, DEATH, THIRST_CRITICAL, HUNGER_CRITICAL, REST_STARTED, ENCOUNTER,
	DIVERGENCE_CANDIDATE, DIVERGENCE_CONFIRMED, LINEAGE_EXTINCT, PHOTO_TAKEN,
	NEW_DECISION_OBSERVED, SCENARIO_STARTED, OBJECTIVE_ADVANCED,
	SCENARIO_COMPLETED, SCENARIO_FAILED, MODE_CHANGED, INFLUENCE_GAINED,
	INFLUENCE_SPENT, WHISPER_ACCEPTED, WHISPER_REFUSED, WHISPER_BLOCKED,
	WHISPER_INTERRUPTED, WHISPER_COMPLETED, PRESSURE_CHOSEN, PRESSURE_BIRTH,
	PRESSURE_ENDED,
]

static func is_known(p_id: StringName) -> bool:
	return p_id in ALL

# `data` carrega só tipos simples (int, float, String, bool, Array, Dictionary)
# para sobreviver ao JSON do save sem conversão.
static func make(
	p_id: StringName,
	p_step: int,
	p_creature_id: int = -1,
	p_data: Dictionary = {}
) -> Dictionary:
	return {
		"id": String(p_id),
		"step": p_step,
		"creature_id": p_creature_id,
		"data": p_data.duplicate(true),
	}
