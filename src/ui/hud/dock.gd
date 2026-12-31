extends VBoxContainer

# Dock inferior: Observar · Sussurrar · Jornal · Câmera. Só emite o modo
# pedido; quem valida a transição é GameSessionState (via ModeController).

const Style = preload("res://src/ui/hud/hud_style.gd")
const Icons = preload("res://src/ui/hud/hud_icons.gd")
const IconButton = preload("res://src/ui/hud/icon_button.gd")
const GameSessionState = preload("res://src/gameplay/game_session_state.gd")

signal mode_requested(mode: int)

const BUTTON_SIZE := Vector2(0.0, 44.0)
const ENTRIES: Array[Dictionary] = [
	{"name": "ObserveButton", "text": "Observar", "icon": Icons.Kind.EYE, "mode": GameSessionState.Mode.OBSERVE, "key": "O", "toggle": true,
		"tip": "Observar: acompanhar a vida do vale"},
	{"name": "WhisperButton", "text": "Sussurrar", "icon": Icons.Kind.WHISPER, "mode": GameSessionState.Mode.INTERVENE, "key": "I", "toggle": true,
		"tip": "Sussurrar: sugerir um lugar conhecido a uma criatura"},
	{"name": "JournalButton", "text": "Jornal", "icon": Icons.Kind.BOOK, "mode": GameSessionState.Mode.JOURNAL, "key": "J", "toggle": false,
		"tip": "Jornal: linhagens, métricas e cérebro"},
	{"name": "CameraButton", "text": "Câmera", "icon": Icons.Kind.CAMERA, "mode": GameSessionState.Mode.PHOTO, "key": "P", "toggle": false,
		"tip": "Câmera: modo foto sem interface"},
]

var buttons: Dictionary = {}
var _hint: Label = null
var _panel: PanelContainer = null

func _init() -> void:
	name = "Dock"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 6)
	_hint = Style.label(self, "", "Caption", "DockHint")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.visible = false
	_panel = PanelContainer.new()
	_panel.name = "DockPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(_panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_panel.add_child(row)
	for entry: Dictionary in ENTRIES:
		var button: IconButton = IconButton.new()
		button.name = str(entry["name"])
		button.text = str(entry["text"])
		button.icon_kind = int(entry["icon"])
		button.key_hint = str(entry["key"])
		button.toggle_mode = bool(entry["toggle"])
		button.custom_minimum_size = BUTTON_SIZE
		button.tooltip_text = "%s (%s)" % [entry["tip"], entry["key"]]
		button.accessibility_name = "%s, atalho %s" % [entry["text"], entry["key"]]
		var mode: int = int(entry["mode"])
		button.pressed.connect(func() -> void: mode_requested.emit(mode))
		row.add_child(button)
		buttons[mode] = button

func panel_control() -> Control:
	return _panel

func set_mode(p_mode: int) -> void:
	for mode: int in buttons:
		var button: IconButton = buttons[mode]
		if button.toggle_mode:
			button.set_pressed_no_signal(mode == p_mode)

func set_hint(p_text: String) -> void:
	_hint.text = p_text
	_hint.visible = not p_text.is_empty()

func hint_text() -> String:
	return _hint.text if _hint.visible else ""

func first_button() -> IconButton:
	return buttons[GameSessionState.Mode.OBSERVE] as IconButton
