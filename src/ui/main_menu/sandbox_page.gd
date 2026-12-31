extends VBoxContainer

# Sandbox: mundo livre, sem objetivos. A população só existe em presets e a
# receita de ilha, a forma de vida e a semente definem o resto. A página só
# coleta escolhas e emite `start_requested`; quem cria o mundo é o jogo.

const ScenarioCatalog = preload("res://src/gameplay/scenario_catalog.gd")
const WorldRecipe = preload("res://src/world/world_recipe.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")
const Widgets = preload("res://src/ui/main_menu/menu_widgets.gd")
const ChoiceGroup = preload("res://src/ui/main_menu/choice_group.gd")
const IslandPreview = preload("res://src/ui/main_menu/island_preview.gd")

signal start_requested(population: int, recipe: String, life_form: int, seed: int)
signal cancelled

const DEFAULT_POPULATION: int = 24
const DEFAULT_SEED: int = 4242
const MAX_SEED_DIGITS: int = 9
const LIFE_FORM_NOTES: Dictionary = {
	0: "Vínculo e memória social. Gasta mais energia parada e precisa de descanso.",
	1: "Eficiente em energia e calor. Sofre com o frio e se recupera devagar.",
	2: "Percebe e alcança mais longe. Custa mais energia, água e abrigo.",
}

var population := ChoiceGroup.new()
var recipes := ChoiceGroup.new()
var life_forms := ChoiceGroup.new()
var start_button: Button
var back_button: Button
var seed_input: LineEdit
var roll_button: Button
var _preview := IslandPreview.new()
var _recipe_name: Label
var _recipe_note: Label
var _life_note: Label
var _summary: Label
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	name = "SandboxPage"
	add_theme_constant_override("separation", 12)
	Widgets.label(self, "SANDBOX    /    MUNDO LIVRE", "Eyebrow")
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	add_child(columns)
	var options := _column(columns, 450.0)
	var side := _column(columns, 300.0)
	_build_population(options)
	_build_recipes(options)
	_build_life_form(options)
	_build_seed(options)
	_build_preview(side)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	add_child(actions)
	back_button = Widgets.button(actions, "BackButton", "Voltar")
	back_button.pressed.connect(cancelled.emit)
	start_button = Widgets.button(actions, "StartSandboxButton", "Criar mundo")
	start_button.theme_type_variation = "Primary"
	start_button.pressed.connect(_emit_start)
	for group: ChoiceGroup in [population, recipes, life_forms]:
		group.changed.connect(_refresh)
	reset()

func reset() -> void:
	population.select(DEFAULT_POPULATION)
	recipes.select(WorldRecipe.DEFAULT_ID)
	life_forms.select(LifeFormScript.Kind.MAMMAL)
	seed_input.text = str(DEFAULT_SEED)
	_refresh()

func first_control() -> Control:
	return population.button_for(population.selected)

func get_configuration() -> Dictionary:
	return {
		"population": int(population.selected),
		"recipe": str(recipes.selected),
		"life_form": int(life_forms.selected),
		"seed": get_seed(),
	}

func get_seed() -> int:
	var digits := seed_input.text.strip_edges()
	return int(digits) if digits.is_valid_int() else DEFAULT_SEED

func _build_population(parent: Container) -> void:
	Widgets.label(parent, "POPULAÇÃO INICIAL", "Eyebrow")
	var row := _row(parent)
	for preset: int in ScenarioCatalog.sandbox_populations():
		population.add(row, preset, "%d criaturas" % preset, "Population%dButton" % preset)

func _build_recipes(parent: Container) -> void:
	Widgets.label(parent, "TIPO DE ILHA", "Eyebrow")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	parent.add_child(grid)
	for id: String in WorldRecipe.ids():
		var button := recipes.add(grid, id, WorldRecipe.display_name(id), "Recipe%sButton" % id.capitalize())
		button.tooltip_text = WorldRecipe.description(id)

func _build_life_form(parent: Container) -> void:
	Widgets.label(parent, "FORMA DE VIDA", "Eyebrow")
	var row := _row(parent)
	for kind: int in [LifeFormScript.Kind.MAMMAL, LifeFormScript.Kind.REPTILE, LifeFormScript.Kind.BIRD]:
		life_forms.add(row, kind, LifeFormScript.label(kind), "Life%sButton" % LifeFormScript.key(kind).capitalize())
	_life_note = Widgets.label(parent, "", "Muted", true)
	_life_note.custom_minimum_size.y = 46.0

func _build_seed(parent: Container) -> void:
	Widgets.label(parent, "SEMENTE", "Eyebrow")
	var row := _row(parent)
	seed_input = LineEdit.new()
	seed_input.name = "SeedInput"
	seed_input.accessibility_name = "Semente"
	seed_input.max_length = MAX_SEED_DIGITS
	seed_input.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_input.custom_minimum_size.y = 44.0
	seed_input.text_changed.connect(_on_seed_text)
	seed_input.text_submitted.connect(func(_text: String) -> void: _emit_start())
	row.add_child(seed_input)
	roll_button = Widgets.button(row, "RollSeedButton", "Sortear", 44.0)
	roll_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	roll_button.custom_minimum_size.x = 120.0
	roll_button.pressed.connect(_roll_seed)

func _build_preview(parent: Container) -> void:
	Widgets.label(parent, "PRÉVIA DA ILHA", "Eyebrow")
	_recipe_name = Widgets.label(parent, "", "Subheading")
	parent.add_child(_preview)
	_recipe_note = Widgets.label(parent, "", "", true)
	_summary = Widgets.label(parent, "", "Muted", true)

func _column(parent: Container, width: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = width
	column.add_theme_constant_override("separation", 8)
	parent.add_child(column)
	return column

func _row(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row

func _on_seed_text(text: String) -> void:
	var digits := ""
	for character in text:
		if character >= "0" and character <= "9":
			digits += character
	if digits != text:
		seed_input.text = digits
		seed_input.caret_column = digits.length()
	_refresh()

func _roll_seed() -> void:
	_rng.randomize()
	seed_input.text = str(_rng.randi_range(1000, 999999))
	_refresh()

func _refresh(_value: Variant = null) -> void:
	var recipe := str(recipes.selected)
	var kind := int(life_forms.selected)
	_recipe_name.text = WorldRecipe.display_name(recipe)
	_recipe_note.text = WorldRecipe.description(recipe)
	_life_note.text = LIFE_FORM_NOTES[kind]
	_summary.text = "%d criaturas  ·  %s  ·  semente %d" % [
		int(population.selected), LifeFormScript.label(kind), get_seed()
	]
	_preview.configure(recipe, int(population.selected), get_seed())

func _emit_start() -> void:
	var values := get_configuration()
	start_requested.emit(values.population, values.recipe, values.life_form, values.seed)
