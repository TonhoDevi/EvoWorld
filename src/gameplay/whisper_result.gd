extends RefCounted

# Resultado de um Sussurrar. Todo comando produz exatamente um resultado
# inicial (aceito, recusado ou bloqueado) e, se aceito, um final
# (concluído ou interrompido), sempre registrados no GameEventLog.

enum Status {
	ACCEPTED,
	INVALID,
	INSUFFICIENT_INFLUENCE,
	CREATURE_UNAVAILABLE,
	NO_KNOWN_TARGET,
	TARGET_UNAVAILABLE,
	BLOCKED,
	CRITICAL_NEED,
	COOLDOWN,
	REFUSED,
	INTERRUPTED,
	COMPLETED,
}

const LABELS: Dictionary = {
	Status.ACCEPTED: "Aceito: ele ficou curioso.",
	Status.INVALID: "Pedido inválido.",
	Status.INSUFFICIENT_INFLUENCE: "Influência insuficiente.",
	Status.CREATURE_UNAVAILABLE: "Esta criatura não pode ouvir agora.",
	Status.NO_KNOWN_TARGET: "Ele não conhece esse lugar.",
	Status.TARGET_UNAVAILABLE: "O alvo não está disponível.",
	Status.BLOCKED: "O caminho está bloqueado.",
	Status.CRITICAL_NEED: "Uma necessidade urgente veio primeiro.",
	Status.COOLDOWN: "Espere um pouco antes de repetir.",
	Status.REFUSED: "Ele recusou.",
	Status.INTERRUPTED: "Interrompido.",
	Status.COMPLETED: "Concluído: ele foi até lá.",
}

# Só ACCEPTED cobra Influência, e cobra antes de agendar a intenção.
# Pedidos barrados antes da aceitação nunca cobram.
var status: int = Status.INVALID
var command_id: int = 0
var creature_id: int = -1
var cost: int = 0
var detail: String = ""

static func make(
	p_status: int,
	p_command_id: int,
	p_creature_id: int,
	p_cost: int = 0,
	p_detail: String = ""
) -> RefCounted:
	var result := new()
	result.status = p_status
	result.command_id = p_command_id
	result.creature_id = p_creature_id
	result.cost = p_cost
	result.detail = p_detail
	return result

static func label_for(p_status: int) -> String:
	return str(LABELS.get(p_status, ""))

func label() -> String:
	return label_for(status)

func accepted() -> bool:
	return status == Status.ACCEPTED

func to_dictionary() -> Dictionary:
	return {
		"status": status,
		"command_id": command_id,
		"creature_id": creature_id,
		"cost": cost,
		"detail": detail,
	}
