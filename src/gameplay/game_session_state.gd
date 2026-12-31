extends RefCounted

const GameEvents = preload("res://src/gameplay/game_events.gd")
const GameEventLog = preload("res://src/gameplay/game_event_log.gd")
const InfluenceSystem = preload("res://src/gameplay/influence_system.gd")
const ScenarioCatalog = preload("res://src/gameplay/scenario_catalog.gd")
const GameStateValidator = preload("res://src/gameplay/persistence/game_state_validator.gd")
const PlainValues = preload("res://src/gameplay/persistence/plain_values.gd")
const WhisperStateValidator = preload("res://src/gameplay/persistence/whisper_state_validator.gd")

# Estados do jogo (docs/GAMEPLAY.md). A UI pede mudança de modo; o estado
# valida a transição, e a simulação nunca depende do modo — quem congela o
# relógio em JOURNAL/PHOTO/EDIT é o controlador (main.gd).
enum Mode {
	OBSERVE,
	INTERVENE,
	JOURNAL,
	PHOTO,
	EDIT,
}

enum ScenarioStatus {
	RUNNING,
	COMPLETED,
	FAILED,
}

const SCHEMA: int = 1
const MAX_ACTIVE_WHISPERS: int = 8

var scenario_id: String = ScenarioCatalog.DEFAULT_SCENARIO
var recipe_id: String = ScenarioCatalog.DEFAULT_RECIPE
var mode: int = Mode.OBSERVE
var previous_mode: int = Mode.OBSERVE
var scenario_status: int = ScenarioStatus.RUNNING
var completed_objectives: Array[String] = []
var influence: InfluenceSystem = InfluenceSystem.new()
var events: GameEventLog = GameEventLog.new()

# Campos reservados para os próximos marcos; já fazem parte do contrato de save.
var active_whispers: Array[Dictionary] = []
var whisper_cooldowns: Dictionary = {}
var pressure: Dictionary = {}
var journal_state: Dictionary = {}
# Progresso dos objetivos que dependem de observação contínua (ver
# src/gameplay/objectives/objective_progress.gd). Chave opcional no save.
var objective_progress: Dictionary = {}
# Motivo da última falha de `restore` ("" quando deu certo).
var last_error: String = ""
func is_scenario() -> bool:
	return scenario_id != ScenarioCatalog.SANDBOX

# OBSERVE <-> INTERVENE livremente; Diário, fotografia e edição só abrem a
# partir de OBSERVE/INTERVENE e sempre voltam ao modo anterior.
func request_mode(p_mode: int, p_step: int) -> bool:
	if p_mode == mode or p_mode < Mode.OBSERVE or p_mode > Mode.EDIT:
		return false
	var in_overlay: bool = mode in [Mode.JOURNAL, Mode.PHOTO, Mode.EDIT]
	if in_overlay:
		return false
	if p_mode in [Mode.OBSERVE, Mode.INTERVENE]:
		_change_mode(p_mode, p_step)
		return true
	previous_mode = mode
	_change_mode(p_mode, p_step)
	return true

func leave_overlay(p_step: int) -> bool:
	if mode not in [Mode.JOURNAL, Mode.PHOTO, Mode.EDIT]:
		return false
	_change_mode(previous_mode, p_step)
	return true

func _change_mode(p_mode: int, p_step: int) -> void:
	var from_mode: int = mode
	mode = p_mode
	events.record(GameEvents.MODE_CHANGED, p_step, -1, {"from": from_mode, "to": p_mode})

func serialize() -> Dictionary:
	return {
		"schema": SCHEMA,
		"scenario_id": scenario_id,
		"recipe_id": recipe_id,
		"mode": mode,
		"previous_mode": previous_mode,
		"scenario_status": scenario_status,
		"completed_objectives": completed_objectives.duplicate(),
		"influence": influence.serialize(),
		"events": events.serialize(),
		"active_whispers": active_whispers.duplicate(true),
		"whisper_cooldowns": whisper_cooldowns.duplicate(),
		"pressure": pressure.duplicate(true),
		"journal_state": journal_state.duplicate(true),
		"objective_progress": objective_progress.duplicate(true),
	}

# Restaura com validação completa antes de qualquer troca: em falha nada muda e
# `last_error` diz o motivo. `p_current_step` >= 0 (passo da simulação) ativa as
# checagens contra o relógio (nada no futuro, prazos e cooldowns coerentes).
func restore(p_data: Dictionary, p_current_step: int = -1) -> bool:
	last_error = ""
	if not PlainValues.is_int(p_data.get("schema"), SCHEMA, SCHEMA):
		last_error = "game_unsupported_schema"
		return false
	var error: String = GameStateValidator.validate(p_data, p_current_step)
	if error.is_empty():
		error = _validate_modes_and_status(p_data)
	if not error.is_empty():
		last_error = error
		return false
	var restored_influence: InfluenceSystem = InfluenceSystem.new()
	var restored_events: GameEventLog = GameEventLog.new()
	if (
		not restored_influence.restore(p_data["influence"], p_current_step)
		or not restored_events.restore(p_data["events"], p_current_step)
	):
		last_error = "game_restore_failed"
		return false
	scenario_id = str(p_data["scenario_id"])
	recipe_id = str(p_data["recipe_id"])
	# Diário, fotografia e edição não persistem: a sessão volta a observar.
	mode = Mode.OBSERVE
	previous_mode = Mode.OBSERVE
	scenario_status = int(p_data["scenario_status"])
	completed_objectives.clear()
	for item: Variant in p_data["completed_objectives"]:
		completed_objectives.append(str(item))
	influence = restored_influence
	events = restored_events
	active_whispers = WhisperStateValidator.normalized_records(p_data["active_whispers"])
	whisper_cooldowns = WhisperStateValidator.normalized_cooldowns(p_data["whisper_cooldowns"])
	pressure = (p_data["pressure"] as Dictionary).duplicate(true)
	journal_state = (p_data["journal_state"] as Dictionary).duplicate(true)
	objective_progress = (p_data.get("objective_progress", {}) as Dictionary).duplicate(true)
	return true

# Modo é descartado (volta a observar), mas um valor fora do enum denuncia save
# adulterado. Sandbox não tem objetivos nem desfecho; COMPLETED exige todos.
func _validate_modes_and_status(p_data: Dictionary) -> String:
	for key: String in ["mode", "previous_mode"]:
		if p_data.has(key) and not PlainValues.is_int(p_data[key], Mode.OBSERVE, Mode.EDIT):
			return "game_invalid_mode"
	if not PlainValues.is_int(p_data["scenario_status"], ScenarioStatus.RUNNING, ScenarioStatus.FAILED):
		return "game_invalid_status"
	var status: int = int(p_data["scenario_status"])
	var scenario: String = str(p_data["scenario_id"])
	if scenario == ScenarioCatalog.SANDBOX and status != ScenarioStatus.RUNNING:
		return "game_invalid_status"
	var total: int = GameStateValidator.objective_ids(scenario).size()
	if status == ScenarioStatus.COMPLETED and (p_data["completed_objectives"] as Array).size() != total:
		return "game_status_objectives_mismatch"
	return ""
