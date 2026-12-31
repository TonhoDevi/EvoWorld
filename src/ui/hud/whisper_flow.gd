extends VBoxContainer

# Seletor compacto do Sussurrar: lista as opções de
# GameSession.get_whisper_options e envia a escolhida por issue_whisper. A UI
# só cria o comando e lê o resultado; quem decide é o WhisperSystem.

const Style = preload("res://src/ui/hud/hud_style.gd")
const Icons = preload("res://src/ui/hud/hud_icons.gd")
const IconButton = preload("res://src/ui/hud/icon_button.gd")
const InfluenceSystem = preload("res://src/gameplay/influence_system.gd")
const WhisperCommand = preload("res://src/gameplay/whisper_command.gd")

signal whisper_issued(creature_id: int, result: RefCounted)
signal back_requested

const MAX_OPTIONS: int = 4
const EMPTY_MESSAGE: String = "Ele ainda não conhece nenhum lugar útil"
const KIND_ICONS: Dictionary = {
	WhisperCommand.TargetKind.FOOD: Icons.Kind.LEAF,
	WhisperCommand.TargetKind.WATER: Icons.Kind.DROP,
	WhisperCommand.TargetKind.SHELTER: Icons.Kind.HOME,
	WhisperCommand.TargetKind.CREATURE: Icons.Kind.PAIR,
}

var option_buttons: Array[IconButton] = []
var back_button: IconButton = null
var creature_id: int = -1
var _session: RefCounted = null
var _title: Label = null
var _empty: Label = null
var _options_box: VBoxContainer = null

func _init() -> void:
	name = "WhisperFlow"
	add_theme_constant_override("separation", 6)
	_title = Style.label(self, "Sussurrar curiosidade", "Gold", "WhisperTitle")
	_empty = Style.label(self, EMPTY_MESSAGE, "", "WhisperEmpty")
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.visible = false
	_options_box = VBoxContainer.new()
	_options_box.name = "WhisperOptions"
	_options_box.add_theme_constant_override("separation", 5)
	add_child(_options_box)
	back_button = IconButton.new()
	back_button.name = "WhisperBackButton"
	back_button.text = "Voltar"
	back_button.accessibility_name = "Voltar ao cartão da criatura"
	back_button.pressed.connect(func() -> void: back_requested.emit())
	add_child(back_button)

func open_for(p_session: RefCounted, p_creature_id: int) -> void:
	_session = p_session
	creature_id = p_creature_id
	_rebuild()

func refresh_affordability() -> void:
	if _session == null:
		return
	var affordable: bool = _session.state.influence.can_afford(InfluenceSystem.WHISPER_COST)
	for button: IconButton in option_buttons:
		button.disabled = not affordable
	_title.text = "Sussurrar · custa %d Influência" % InfluenceSystem.WHISPER_COST if affordable else "Falta Influência (%d)" % InfluenceSystem.WHISPER_COST

func _rebuild() -> void:
	for child: Node in _options_box.get_children():
		_options_box.remove_child(child)
		child.queue_free()
	option_buttons.clear()
	var options: Array = _session.get_whisper_options(creature_id) if _session != null else []
	_empty.visible = options.is_empty()
	for index: int in range(mini(options.size(), MAX_OPTIONS)):
		var option: Dictionary = options[index]
		var button: IconButton = IconButton.new()
		button.name = "WhisperOption%d" % index
		button.text = str(option.get("label", "Lugar conhecido"))
		button.icon_kind = int(KIND_ICONS.get(int(option.get("kind", -1)), Icons.Kind.SPARK))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0.0, 36.0)
		button.accessibility_name = "Sussurrar: %s" % button.text
		button.pressed.connect(_on_option_chosen.bind(option))
		_options_box.add_child(button)
		option_buttons.append(button)
	refresh_affordability()

func _on_option_chosen(p_option: Dictionary) -> void:
	if _session == null:
		return
	var result: RefCounted = _session.issue_whisper(
		creature_id,
		int(p_option.get("kind", WhisperCommand.TargetKind.FOOD)),
		p_option.get("cell", Vector2i(-1, -1)) as Vector2i,
		int(p_option.get("creature_id", -1))
	)
	whisper_issued.emit(creature_id, result)

func first_focus() -> Control:
	return option_buttons[0] if not option_buttons.is_empty() else back_button
