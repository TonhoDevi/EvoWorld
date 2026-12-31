extends Control

const Valley = preload("res://src/ui/main_menu/valley.gd")
const MenuTheme = preload("res://src/ui/main_menu/menu_theme.gd")
const Widgets = preload("res://src/ui/main_menu/menu_widgets.gd")
const ScenarioPage = preload("res://src/ui/main_menu/scenario_page.gd")
const SandboxPage = preload("res://src/ui/main_menu/sandbox_page.gd")
const SettingsPanel = preload("res://src/ui/settings/settings_panel.gd")
const STEPS := [
	["Comece pela Fundação", "Jogar abre a Fundação: dois indivíduos numa ilha temperada. Em Cenários há partidas de 2, 8, 24 e 45 criaturas; em Sandbox você escolhe a ilha, a forma de vida e uma população de 8, 24 ou 45. Um casal não garante descendentes."],
	["Observe de perto", "Use a roda do mouse para aproximar a câmera e WASD para mover o mapa. Clique em Select e escolha uma criatura para ver sua energia, sede e geração."],
	["Dê tempo ao mundo", "Espaço pausa ou retoma. Use 1, 2 e 3 para observar a 0,25×, 1× ou 4×. A velocidade do relógio muda; as regras continuam as mesmas."],
	["Experimente uma mudança", "Com Water, clique para adicionar ou retirar água. Food oferece alimento. Compare o comportamento antes e depois. F5 salva o mundo; F9 carrega o último jogo salvo no mesmo espaço."],
	["Acompanhe a divergência", "Uma diferença de 20% indica uma candidata. Procure sete membros vivos, descendência persistente e isolamento. Para avaliar vantagem, compare com pares da mesma geração, origem e bioma."],
]

signal back_requested

var home := VBoxContainer.new()
var scenarios := ScenarioPage.new()
var sandbox := SandboxPage.new()
var settings := SettingsPanel.new()
var tutorial := VBoxContainer.new()
var credits := VBoxContainer.new()
var notice := VBoxContainer.new()
var buttons: Dictionary[String, Button] = {}
var current_page: Control
var _brand := VBoxContainer.new()
var _center := CenterContainer.new()
var _panel := PanelContainer.new()
var _message: Label
var _progress: Label
var _subject: Label
var _description: Label
var _step := 0

func _ready() -> void:
	name = "MainMenu"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = MenuTheme.build()
	var scenery := Valley.new()
	scenery.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scenery)
	scenery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scenery.resized.connect(scenery.queue_redraw)

	add_child(_brand)
	_brand.anchor_left = 0.095
	_brand.anchor_top = 0.15
	_brand.add_theme_constant_override("separation", 0)
	_label(_brand, "A T L A S    D A    V I D A", "Eyebrow")
	var title := _label(_brand, "EvoWorld", "Heading")
	title.add_theme_font_size_override("font_size", 80)
	_label(_brand, "Uma origem. Muitas linhagens.")

	add_child(_center)
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.name = "MenuCard"
	_center.add_child(_panel)
	for page: VBoxContainer in [home, scenarios, sandbox, settings, tutorial, credits, notice]:
		page.hide()
		page.add_theme_constant_override("separation", 10)
		_panel.add_child(page)
	_build_home()
	_build_tutorial()
	_build_credits()
	notice.name = "NoticePage"
	_label(notice, "EVOWORLD    /    AVISO", "Eyebrow")
	_message = _label(notice, "", "", true)
	_button(notice, "Dismiss", "Voltar").pressed.connect(back_requested.emit)

func _build_home() -> void:
	home.name = "HomePage"
	_label(home, "OBSERVATÓRIO    /    EVOWORLD", "Eyebrow")
	_button(home, "Resume", "Voltar ao jogo")
	_button(home, "Play", "Jogar")
	buttons.Play.tooltip_text = "Começa pela Fundação: dois indivíduos, uma ilha."
	_button(home, "Continue", "Continuar")
	_button(home, "Scenarios", "Cenários")
	_button(home, "Sandbox", "Sandbox")
	buttons.Sandbox.tooltip_text = "Mundo livre, sem objetivos: escolha ilha, forma de vida e população."
	_button(home, "Library", "Biblioteca de descobertas")
	_button(home, "Settings", "Configurações")
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	home.add_child(footer)
	_button(footer, "Tutorial", "Tutorial em 5 passos")
	_button(footer, "Credits", "Créditos")

func _build_tutorial() -> void:
	tutorial.name = "TutorialPage"
	_progress = _label(tutorial, "", "Eyebrow")
	_subject = _label(tutorial, "", "Heading", true)
	_description = _label(tutorial, "", "", true)
	_description.custom_minimum_size.y = 178
	var controls := HBoxContainer.new()
	tutorial.add_child(controls)
	_button(controls, "Previous", "Anterior").pressed.connect(func() -> void: show_step(_step - 1))
	_button(controls, "Next", "Próximo").pressed.connect(_advance)
	buttons.Next.theme_type_variation = "Primary"
	_button(tutorial, "Skip", "Voltar ao menu").pressed.connect(back_requested.emit)

func _build_credits() -> void:
	credits.name = "CreditsPage"
	_label(credits, "EVOWORLD    /    CRÉDITOS", "Eyebrow")
	_label(credits, "Feito com Godot", "Heading")
	_label(credits, "Godot Engine  ·  MIT\ngodotengine.org/license", "", true)
	_label(credits, "CONCEITOS E CÓDIGO    /    MIT", "Eyebrow")
	_label(credits, "Eigenwesen  ·  Toczler\nPETRI  ·  colaboradores do PETRI", "", true)
	_label(credits, "TIPOGRAFIA    /    SIL OFL 1.1", "Eyebrow")
	_label(credits, "Space Grotesk e JetBrains Mono", "", true)
	_label(credits, "Manifestos do projeto:\nTHIRD_PARTY_NOTICES.md\ndocs/ASSET_MANIFEST.md", "", true)
	_button(credits, "Back", "Voltar").pressed.connect(back_requested.emit)

func start(can_continue: bool, in_game: bool) -> Button:
	buttons.Resume.visible = in_game
	buttons.Continue.disabled = not can_continue
	buttons.Continue.text = "Continuar" if can_continue else "Continuar  ·  Sem jogo salvo"
	var primary: Button = buttons.Continue if can_continue else buttons.Play
	if in_game:
		primary = buttons.Resume
	for button: Button in [buttons.Resume, buttons.Play, buttons.Continue]:
		button.theme_type_variation = "Primary" if button == primary else ""
	return primary

func show_notice(message: String) -> void:
	_message.text = message

func show_step(index: int) -> void:
	_step = index
	_progress.text = "TUTORIAL    /    PASSO %d DE %d" % [index + 1, STEPS.size()]
	_subject.text = STEPS[index][0]
	_description.text = STEPS[index][1]
	buttons.Previous.disabled = index == 0
	buttons.Next.text = "Concluir" if index == STEPS.size() - 1 else "Próximo"
	if current_page == tutorial:
		_wire_focus()
		if index == 0:
			buttons.Next.grab_focus()

func _advance() -> void:
	if _step == STEPS.size() - 1:
		back_requested.emit()
	else:
		show_step(_step + 1)

func present(page: Control, focus: Control) -> void:
	if current_page != null:
		current_page.hide()
	current_page = page
	var wide := page in [settings, scenarios, sandbox]
	_brand.visible = not wide
	_center.anchor_left = 0.0 if wide else 0.53
	_center.anchor_right = 1.0 if wide else 0.97
	_panel.custom_minimum_size.x = 840.0 if wide else 444.0
	if page == sandbox:
		sandbox.reset()
	page.show()
	var first := _wire_focus()
	if focus != null and page.is_ancestor_of(focus):
		focus.grab_focus()
	else:
		first.grab_focus()

func _wire_focus() -> Control:
	var controls: Array[Control] = []
	for node: Node in current_page.find_children("*", "Control", true, false):
		var control := node as Control
		if not control.is_visible_in_tree() or control.focus_mode != Control.FOCUS_ALL:
			continue
		if control is BaseButton and control.disabled:
			continue
		controls.append(control)
	if current_page in [scenarios, sandbox]:
		Widgets.use_spatial_focus(controls)
	else:
		Widgets.use_ring_focus(controls)
	return controls.front()

func _label(parent: Container, text: String, variation: String = "", wrap: bool = false) -> Label:
	return Widgets.label(parent, text, variation, wrap)

func _button(parent: Container, id: String, caption: String) -> Button:
	var button := Widgets.button(parent, id + "Button", caption)
	buttons[id] = button
	return button
