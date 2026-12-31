extends RefCounted

# Receitas de ilha: cada ID é um conjunto nomeado de parâmetros de geração.
# Os dados vivem em src/world/recipes/ (um arquivo por receita); aqui fica só a API pública.
# "rainy" não é jogável: é um preset legado que mantém a geração antiga.

const RecipeDefaults = preload("res://src/world/recipes/recipe_defaults.gd")
const TemperateRecipe = preload("res://src/world/recipes/temperate_recipe.gd")
const TropicalRecipe = preload("res://src/world/recipes/tropical_recipe.gd")
const SavannaRecipe = preload("res://src/world/recipes/savanna_recipe.gd")
const BorealRecipe = preload("res://src/world/recipes/boreal_recipe.gd")
const DesertRecipe = preload("res://src/world/recipes/desert_recipe.gd")
const LegacyRainyRecipe = preload("res://src/world/recipes/legacy_rainy_recipe.gd")

const IDS: Array[String] = ["temperate", "tropical", "savanna", "boreal", "desert"]
const DEFAULT_ID: String = "temperate"
const LEGACY_RAINY_ID: String = "rainy"

const DEFINITIONS: Dictionary = {
	"temperate": TemperateRecipe.DEFINITION,
	"tropical": TropicalRecipe.DEFINITION,
	"savanna": SavannaRecipe.DEFINITION,
	"boreal": BorealRecipe.DEFINITION,
	"desert": DesertRecipe.DEFINITION,
	"rainy": LegacyRainyRecipe.DEFINITION,
}

static var _resolved: Dictionary = {}

static func ids() -> Array[String]:
	return IDS.duplicate()

static func is_valid_id(p_id: String) -> bool:
	return IDS.has(p_id)

# ID desconhecido volta para "temperate".
static func normalize(p_id: String) -> String:
	var key: String = p_id.strip_edges().to_lower()
	return key if IDS.has(key) else DEFAULT_ID

static func display_name(p_id: String) -> String:
	return String(_definition(normalize(p_id))["name"])

static func description(p_id: String) -> String:
	return String(_definition(normalize(p_id))["description"])

# Níveis qualitativos 0..4 (muito baixo..muito alto) para a prévia do menu.
static func summary(p_id: String) -> Dictionary:
	return (_definition(normalize(p_id))["summary"] as Dictionary).duplicate()

# Cópia independente, segura para o chamador alterar.
static func get_parameters(p_id: String) -> Dictionary:
	return resolve(p_id).duplicate(true)

# Dicionário compartilhado e somente leitura, para caminhos quentes (geração e vegetação).
static func resolve(p_id: String) -> Dictionary:
	var cached: Variant = _resolved.get(p_id)
	if cached != null:
		return cached
	var key: String = p_id.strip_edges().to_lower()
	if not DEFINITIONS.has(key):
		key = DEFAULT_ID
	if not _resolved.has(key):
		_resolved[key] = RecipeDefaults.build(key, _definition(key)["overrides"])
	return _resolved[key]

static func shelter_multiplier(p_id: String) -> float:
	return float(resolve(p_id)["shelter"])

static func food_renewal(p_id: String) -> float:
	return float(resolve(p_id)["food_renewal"])

static func _definition(p_key: String) -> Dictionary:
	return DEFINITIONS[p_key]
