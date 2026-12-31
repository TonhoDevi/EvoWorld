extends RefCounted

# Pedido auditável de "Sussurrar curiosidade". É só dados: validar e aplicar
# é papel de WhisperSystem. O comando nunca teletransporta nem altera vida,
# posição ou meta da criatura — só agenda um bônus temporário de interesse.

enum TargetKind {
	FOOD,
	WATER,
	SHELTER,
	CREATURE,
}

const KIND_KEYS: Dictionary = {
	TargetKind.FOOD: "food",
	TargetKind.WATER: "water",
	TargetKind.SHELTER: "shelter",
	TargetKind.CREATURE: "creature",
}

const DEFAULT_DURATION_STEPS: int = 120
const COOLDOWN_STEPS: int = 40

var command_id: int = 0
var creature_id: int = -1
var target_kind: int = TargetKind.FOOD
var target_cell: Vector2i = Vector2i(-1, -1)
var target_creature_id: int = -1
var issued_step: int = 0
var duration_steps: int = DEFAULT_DURATION_STEPS

static func make(
	p_command_id: int,
	p_creature_id: int,
	p_target_kind: int,
	p_target_cell: Vector2i,
	p_target_creature_id: int,
	p_issued_step: int
) -> RefCounted:
	var command := new()
	command.command_id = p_command_id
	command.creature_id = p_creature_id
	command.target_kind = p_target_kind
	command.target_cell = p_target_cell
	command.target_creature_id = p_target_creature_id
	command.issued_step = p_issued_step
	return command

# Chave estável do alvo, usada no cooldown por criatura+alvo.
func target_key() -> String:
	if target_kind == TargetKind.CREATURE:
		return "creature:%d" % target_creature_id
	return "%s:%d:%d" % [KIND_KEYS.get(target_kind, "?"), target_cell.x, target_cell.y]

func is_well_formed() -> bool:
	if creature_id < 0 or not KIND_KEYS.has(target_kind) or duration_steps <= 0:
		return false
	if target_kind == TargetKind.CREATURE:
		return target_creature_id >= 0 and target_creature_id != creature_id
	return target_cell.x >= 0 and target_cell.y >= 0

func to_dictionary() -> Dictionary:
	return {
		"command_id": command_id,
		"creature_id": creature_id,
		"target_kind": KIND_KEYS.get(target_kind, "?"),
		"target_cell": [target_cell.x, target_cell.y],
		"target_creature_id": target_creature_id,
		"issued_step": issued_step,
		"duration_steps": duration_steps,
	}
