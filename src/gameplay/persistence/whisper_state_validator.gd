extends RefCounted

const PlainValues = preload("res://src/gameplay/persistence/plain_values.gd")
const WhisperCommand = preload("res://src/gameplay/whisper_command.gd")
const WhisperSystem = preload("res://src/gameplay/whisper_system.gd")

# Valida `active_whispers` e `whisper_cooldowns` de um save antes de qualquer
# troca de estado. Só olha dados do próprio estado de jogo; a existência das
# criaturas e os limites do mundo são conferidos pelo validador do save, que
# conhece a simulação (src/save/v8/gameplay_save_validator.gd).

const MAX_COOLDOWNS: int = 64
const MAX_DURATION_STEPS: int = 4096
const RECORD_KEYS: Array = [
	"command_id", "creature_id", "target_kind", "target_cell",
	"target_creature_id", "issued_step", "duration_steps", "expires_step",
]
const CELL_KINDS: Array = ["food", "water", "shelter"]

# `p_current_step` >= 0 ativa as checagens relativas ao relógio: nada emitido no
# futuro, cooldown dentro da janela possível e cooldown presente enquanto o
# sussurro ainda está dentro do cooldown (omiti-lo permitiria repetir o alvo).
static func validate(p_whispers: Variant, p_cooldowns: Variant, p_current_step: int = -1) -> String:
	if not p_whispers is Array or (p_whispers as Array).size() > WhisperSystem.MAX_ACTIVE:
		return "whispers_invalid_list"
	if not p_cooldowns is Dictionary or (p_cooldowns as Dictionary).size() > MAX_COOLDOWNS:
		return "whispers_invalid_cooldowns"
	var cooldowns: Dictionary = p_cooldowns
	for key: Variant in cooldowns:
		if not PlainValues.is_string(key) or not _valid_cooldown_key(key):
			return "whispers_invalid_cooldown_key"
		var until: Variant = cooldowns[key]
		if not PlainValues.is_int(until):
			return "whispers_invalid_cooldown_value"
		if p_current_step >= 0 and int(until) > p_current_step + WhisperCommand.COOLDOWN_STEPS:
			return "whispers_cooldown_too_far"
	var seen_commands: Dictionary = {}
	var seen_creatures: Dictionary = {}
	for item: Variant in p_whispers:
		var error: String = _validate_record(item, p_current_step)
		if not error.is_empty():
			return error
		var record: Dictionary = item
		var command_id: int = int(record["command_id"])
		var creature_id: int = int(record["creature_id"])
		if seen_commands.has(command_id):
			return "whispers_duplicate_command_id"
		if seen_creatures.has(creature_id):
			return "whispers_duplicate_creature"
		seen_commands[command_id] = true
		seen_creatures[creature_id] = true
		if p_current_step >= 0 and int(record["issued_step"]) + WhisperCommand.COOLDOWN_STEPS > p_current_step:
			var key: String = "%d|%s" % [creature_id, _target_key(record)]
			if int(cooldowns.get(key, -1)) <= p_current_step:
				return "whispers_missing_cooldown"
	return ""

static func max_command_id(p_whispers: Array) -> int:
	var highest: int = 0
	for record: Variant in p_whispers:
		if record is Dictionary:
			highest = maxi(highest, int((record as Dictionary).get("command_id", 0)))
	return highest

# Cópia com os campos inteiros já como int (o JSON entrega float).
static func normalized_records(p_whispers: Array) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for item: Dictionary in p_whispers:
		var record: Dictionary = item.duplicate(true)
		for key: String in ["command_id", "creature_id", "target_creature_id", "issued_step", "duration_steps", "expires_step"]:
			record[key] = int(record[key])
		record["target_cell"] = [int(record["target_cell"][0]), int(record["target_cell"][1])]
		result.append(record)
	return result

static func normalized_cooldowns(p_cooldowns: Dictionary) -> Dictionary:
	var result: Dictionary = {}
	for key: Variant in p_cooldowns:
		result[key] = int(p_cooldowns[key])
	return result

static func _validate_record(p_item: Variant, p_current_step: int) -> String:
	if not p_item is Dictionary or not PlainValues.missing_key(p_item, RECORD_KEYS).is_empty():
		return "whispers_invalid_record"
	var record: Dictionary = p_item
	if (
		not PlainValues.is_int(record["command_id"], 1)
		or not PlainValues.is_int(record["creature_id"])
		or not PlainValues.is_int(record["target_creature_id"], -1)
		or not PlainValues.is_int(record["issued_step"])
		or not PlainValues.is_int(record["duration_steps"], 1, MAX_DURATION_STEPS)
		or not PlainValues.is_int(record["expires_step"])
	):
		return "whispers_invalid_record"
	if int(record["expires_step"]) != int(record["issued_step"]) + int(record["duration_steps"]):
		return "whispers_inconsistent_deadline"
	if p_current_step >= 0 and int(record["issued_step"]) > p_current_step:
		return "whispers_issued_in_future"
	var cell: Variant = record["target_cell"]
	if not cell is Array or (cell as Array).size() != 2:
		return "whispers_invalid_target_cell"
	if not PlainValues.is_int((cell as Array)[0], -1) or not PlainValues.is_int((cell as Array)[1], -1):
		return "whispers_invalid_target_cell"
	if typeof(record["target_kind"]) != TYPE_STRING:
		return "whispers_invalid_target_kind"
	var kind: String = record["target_kind"]
	if kind == WhisperCommand.KIND_KEYS[WhisperCommand.TargetKind.CREATURE]:
		if int(record["target_creature_id"]) < 0 or int(record["target_creature_id"]) == int(record["creature_id"]):
			return "whispers_invalid_target_creature"
	elif kind in CELL_KINDS:
		if int((cell as Array)[0]) < 0 or int((cell as Array)[1]) < 0:
			return "whispers_invalid_target_cell"
	else:
		return "whispers_invalid_target_kind"
	return ""

static func _target_key(p_record: Dictionary) -> String:
	var kind: String = p_record["target_kind"]
	if kind == WhisperCommand.KIND_KEYS[WhisperCommand.TargetKind.CREATURE]:
		return "creature:%d" % int(p_record["target_creature_id"])
	var cell: Array = p_record["target_cell"]
	return "%s:%d:%d" % [kind, int(cell[0]), int(cell[1])]

# "<criatura>|creature:<id>" ou "<criatura>|<food|water|shelter>:<x>:<y>".
static func _valid_cooldown_key(p_key: String) -> bool:
	var halves: PackedStringArray = p_key.split("|")
	if halves.size() != 2 or not halves[0].is_valid_int() or int(halves[0]) < 0:
		return false
	var parts: PackedStringArray = halves[1].split(":")
	if parts.size() == 2:
		return parts[0] == "creature" and parts[1].is_valid_int() and int(parts[1]) >= 0
	return (
		parts.size() == 3
		and parts[0] in CELL_KINDS
		and parts[1].is_valid_int()
		and parts[2].is_valid_int()
		and int(parts[1]) >= 0
		and int(parts[2]) >= 0
	)
