extends RefCounted

const GameEvents = preload("res://src/gameplay/game_events.gd")
const WhisperCommand = preload("res://src/gameplay/whisper_command.gd")
const WhisperResult = preload("res://src/gameplay/whisper_result.gd")
const InfluenceSystem = preload("res://src/gameplay/influence_system.gd")

# Cadeia de validação do Sussurrar curiosidade. Ordem importa: a primeira
# falha decide o resultado e nenhuma falha cobra Influência.
#   1 pedido bem formado          -> INVALID
#   2 criatura viva e adulta      -> CREATURE_UNAVAILABLE
#   3 necessidade crítica         -> CRITICAL_NEED   (a necessidade sempre vence)
#   4 já ouvindo outro sussurro   -> COOLDOWN
#   5 cooldown criatura+alvo      -> COOLDOWN
#   6 alvo conhecido pela criatura-> NO_KNOWN_TARGET (sem verificador: falha fechada)
#   7 Influência suficiente       -> INSUFFICIENT_INFLUENCE
# O sussurro nunca teletransporta nem muda vida/posição: apenas registra uma
# intenção temporária que o seletor de objetivos lê como bônus de interesse.

const CRITICAL_NEED: float = 0.95
const ADULT_AGE: float = 10.0
const MAX_ACTIVE: int = 8

static func critical_need(p_creature: Object) -> bool:
	return (
		float(p_creature.get("thirst")) / 100.0 >= CRITICAL_NEED
		or float(p_creature.get("hunger")) / 100.0 >= CRITICAL_NEED
		or float(p_creature.get("tiredness")) / 100.0 >= CRITICAL_NEED
		or (1.0 - clampf(float(p_creature.get("health")), 0.0, 1.0)) >= CRITICAL_NEED
	)

# `p_known_target` recebe (comando, criatura) e devolve bool: o alvo está na
# memória da criatura? Quem sabe consultar a memória injeta este verificador.
static func validate(
	p_command: WhisperCommand,
	p_state: RefCounted,
	p_creature: Object,
	p_step: int,
	p_known_target: Callable
) -> int:
	if p_command == null or not p_command.is_well_formed():
		return WhisperResult.Status.INVALID
	if p_creature == null or not bool(p_creature.get("alive")):
		return WhisperResult.Status.CREATURE_UNAVAILABLE
	if float(p_creature.get("age")) < ADULT_AGE:
		return WhisperResult.Status.CREATURE_UNAVAILABLE
	if critical_need(p_creature):
		return WhisperResult.Status.CRITICAL_NEED
	if _has_active(p_state, p_command.creature_id) or p_state.active_whispers.size() >= MAX_ACTIVE:
		return WhisperResult.Status.COOLDOWN
	if int(p_state.whisper_cooldowns.get(_cooldown_key(p_command), -1)) > p_step:
		return WhisperResult.Status.COOLDOWN
	if not p_known_target.is_valid() or not bool(p_known_target.call(p_command, p_creature)):
		return WhisperResult.Status.NO_KNOWN_TARGET
	if not p_state.influence.can_afford(InfluenceSystem.WHISPER_COST):
		return WhisperResult.Status.INSUFFICIENT_INFLUENCE
	return WhisperResult.Status.ACCEPTED

static func submit(
	p_command: WhisperCommand,
	p_state: RefCounted,
	p_creature: Object,
	p_step: int,
	p_known_target: Callable
) -> WhisperResult:
	var command_id: int = p_command.command_id if p_command != null else 0
	var creature_id: int = p_command.creature_id if p_command != null else -1
	var status: int = validate(p_command, p_state, p_creature, p_step, p_known_target)
	if status != WhisperResult.Status.ACCEPTED:
		p_state.events.record(
			_event_for_rejection(status), p_step, creature_id, {"status": status, "command_id": command_id}
		)
		return WhisperResult.make(status, command_id, creature_id, 0)
	var cost: int = InfluenceSystem.WHISPER_COST
	if not p_state.influence.spend(cost, "whisper", p_step, "command:%d" % command_id):
		return WhisperResult.make(WhisperResult.Status.INSUFFICIENT_INFLUENCE, command_id, creature_id, 0)
	var record: Dictionary = p_command.to_dictionary()
	record["expires_step"] = p_step + p_command.duration_steps
	p_state.active_whispers.append(record)
	p_state.whisper_cooldowns[_cooldown_key(p_command)] = p_step + WhisperCommand.COOLDOWN_STEPS
	p_state.events.record(GameEvents.INFLUENCE_SPENT, p_step, creature_id, {"amount": cost, "reason": "whisper"})
	p_state.events.record(GameEvents.WHISPER_ACCEPTED, p_step, creature_id, record)
	return WhisperResult.make(WhisperResult.Status.ACCEPTED, command_id, creature_id, cost)

# Encerra um sussurro ativo. Só COMPLETED e INTERRUPTED são finais válidos.
static func finish(
	p_state: RefCounted,
	p_command_id: int,
	p_status: int,
	p_step: int,
	p_detail: String = ""
) -> bool:
	if p_status != WhisperResult.Status.COMPLETED and p_status != WhisperResult.Status.INTERRUPTED:
		return false
	for index in range(p_state.active_whispers.size()):
		var record: Dictionary = p_state.active_whispers[index]
		if int(record.get("command_id", -1)) != p_command_id:
			continue
		p_state.active_whispers.remove_at(index)
		var event_id: StringName = (
			GameEvents.WHISPER_COMPLETED
			if p_status == WhisperResult.Status.COMPLETED
			else GameEvents.WHISPER_INTERRUPTED
		)
		p_state.events.record(
			event_id, p_step, int(record.get("creature_id", -1)),
			{"command_id": p_command_id, "detail": p_detail}
		)
		return true
	return false

# Expira sussurros vencidos como INTERRUPTED e limpa cooldowns antigos.
static func expire(p_state: RefCounted, p_step: int) -> int:
	var expired: Array[int] = []
	for record: Dictionary in p_state.active_whispers:
		if int(record.get("expires_step", 0)) <= p_step:
			expired.append(int(record.get("command_id", -1)))
	for command_id: int in expired:
		finish(p_state, command_id, WhisperResult.Status.INTERRUPTED, p_step, "expired")
	for key: Variant in p_state.whisper_cooldowns.keys():
		if int(p_state.whisper_cooldowns[key]) <= p_step:
			p_state.whisper_cooldowns.erase(key)
	return expired.size()

static func _event_for_rejection(p_status: int) -> StringName:
	match p_status:
		WhisperResult.Status.CRITICAL_NEED, WhisperResult.Status.COOLDOWN, \
		WhisperResult.Status.INSUFFICIENT_INFLUENCE, WhisperResult.Status.BLOCKED:
			return GameEvents.WHISPER_BLOCKED
		_:
			return GameEvents.WHISPER_REFUSED

static func _has_active(p_state: RefCounted, p_creature_id: int) -> bool:
	for record: Dictionary in p_state.active_whispers:
		if int(record.get("creature_id", -2)) == p_creature_id:
			return true
	return false

static func _cooldown_key(p_command: WhisperCommand) -> String:
	return "%d|%s" % [p_command.creature_id, p_command.target_key()]
