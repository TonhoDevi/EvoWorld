extends VBoxContainer

# Tela de cenários: um cartão por cenário do catálogo. Título, subtítulo e
# número de criaturas vêm de `ScenarioCatalog`; a página só apresenta e emite.

const ScenarioCatalog = preload("res://src/gameplay/scenario_catalog.gd")
const Widgets = preload("res://src/ui/main_menu/menu_widgets.gd")

signal scenario_selected(scenario_id: String)
signal cancelled

const CARD_SIZE: Vector2 = Vector2(380.0, 148.0)
const CARD_NAMES: Dictionary = {
	"foundation": "ScenarioFoundationButton",
	"four_pairs": "ScenarioFourPairsButton",
	"living_island": "ScenarioLivingIslandButton",
	"first_divergence": "ScenarioFirstDivergenceButton",
}

var cards: Dictionary[String, Button] = {}
var back_button: Button

func _ready() -> void:
	name = "ScenariosPage"
	add_theme_constant_override("separation", 14)
	Widgets.label(self, "OBSERVATÓRIO    /    CENÁRIOS", "Eyebrow")
	Widgets.label(self, "Escolha por onde começar", "Heading")
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	add_child(grid)
	for id: String in ScenarioCatalog.ids():
		cards[id] = _build_card(grid, id)
	back_button = Widgets.button(self, "BackButton", "Voltar")
	back_button.pressed.connect(cancelled.emit)

func first_control() -> Control:
	return cards[ScenarioCatalog.DEFAULT_SCENARIO]

func _build_card(parent: Container, id: String) -> Button:
	var definition := ScenarioCatalog.get_definition(id)
	var card := Button.new()
	card.name = CARD_NAMES.get(id, id.capitalize() + "Button")
	card.theme_type_variation = "Card"
	card.custom_minimum_size = CARD_SIZE
	card.accessibility_name = "%s: %s" % [definition.title, definition.subtitle]
	card.pressed.connect(scenario_selected.emit.bind(id))
	parent.add_child(card)
	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	card.add_child(margin)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override("separation", 4)
	margin.add_child(content)
	var index := ScenarioCatalog.ids().find(id) + 1
	_ignore(Widgets.label(content, "CENÁRIO %d" % index, "Eyebrow"))
	_ignore(Widgets.label(content, definition.title, "Subheading"))
	_ignore(Widgets.label(content, definition.subtitle, "Muted", true))
	var meta := "%d criaturas  ·  %d objetivos" % [definition.population, definition.objectives.size()]
	_ignore(Widgets.label(content, meta, "Eyebrow"))
	return card

func _ignore(label: Label) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
