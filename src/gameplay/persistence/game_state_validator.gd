extends RefCounted

const GameEventLog = preload("res://src/gameplay/game_event_log.gd")
const InfluenceSystem = preload("res://src/gameplay/influence_system.gd")
const PlainValues = preload("res://src/gameplay/persistence/plain_values.gd")
const ScenarioCatalog = preload("res://src/gameplay/scenario_catalog.gd")
const WhisperStateValidator = preload("res://src/gameplay/persistence/whisper_state_validator.gd")
const WorldRecipe = preload("res://src/world/world_recipe.gd")

# Validação estrita do dicionário de `GameSessionState.serialize()`: tudo é
# checado antes de qualquer troca de estado e falha fechada com um código curto.
# Modo e status ficam com `GameSessionState.restore`, dono dos enums.

const STATE_KEYS: Array = [
	"schema", "scenario_id", "recipe_id", "scenario_status", "completed_objectives",
	"influence", "events", "active_whispers", "whisper_cooldowns", "pressure", "journal_state",
]
const MAX_DICTIONARY_KEYS: int = 4096

# `p_current_step` >= 0 é o passo atual da simulação (checagens contra o futuro).
static func validate(p_data: Dictionary, p_current_step: int = -1) -> String:
	var missing: String = PlainValues.missing_key(p_data, STATE_KEYS)
	if not missing.is_empty():
		return "game_missing_" + missing
	var scenario: Variant = p_data["scenario_id"]
	if typeof(scenario) != TYPE_STRING or not _known_scenario(scenario):
		return "game_unknown_scenario"
	if typeof(p_data["recipe_id"]) != TYPE_STRING or not _known_recipe(p_data["recipe_id"]):
		return "game_unknown_recipe"
	var error: String = _validate_objectives(scenario, p_data["completed_objectives"])
	if not error.is_empty():
		return error
	error = InfluenceSystem.validate_state(p_data["influence"], p_current_step)
	if not error.is_empty():
		return error
	error = GameEventLog.validate_state(p_data["events"], p_current_step)
	if not error.is_empty():
		return error
	error = WhisperStateValidator.validate(
		p_data["active_whispers"], p_data["whisper_cooldowns"], p_current_step
	)
	if not error.is_empty():
		return error
	for key: String in ["pressure", "journal_state", "objective_progress"]:
		if p_data.has(key) and not _bounded_dictionary(p_data[key]):
			return "game_invalid_" + key
	return ""

static func objective_ids(p_scenario_id: String) -> Array[String]:
	var ids: Array[String] = []
	if not ScenarioCatalog.has_scenario(p_scenario_id):
		return ids
	for objective: Dictionary in ScenarioCatalog.get_definition(p_scenario_id).get("objectives", []):
		ids.append(str(objective.get("id", "")))
	return ids

static func _known_scenario(p_id: String) -> bool:
	return p_id == ScenarioCatalog.SANDBOX or ScenarioCatalog.has_scenario(p_id)

# "rainy" é o preset legado: mundos antigos o mantêm como receita.
static func _known_recipe(p_id: String) -> bool:
	return WorldRecipe.is_valid_id(p_id) or p_id == WorldRecipe.LEGACY_RAINY_ID

# Só ids que existem no catálogo do cenário, sem repetição; Sandbox não tem objetivos.
static func _validate_objectives(p_scenario_id: String, p_completed: Variant) -> String:
	if not p_completed is Array:
		return "game_invalid_objectives"
	var allowed: Array[String] = objective_ids(p_scenario_id)
	var seen: Dictionary = {}
	for item: Variant in p_completed:
		if typeof(item) != TYPE_STRING or not item in allowed or seen.has(item):
			return "game_invalid_objectives"
		seen[item] = true
	return ""

static func _bounded_dictionary(p_value: Variant) -> bool:
	return p_value is Dictionary and (p_value as Dictionary).size() <= MAX_DICTIONARY_KEYS
