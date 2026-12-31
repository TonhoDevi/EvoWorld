extends PanelContainer

# Chip de tempo (canto superior esquerdo): clima, "Dia N · Parte do dia",
# velocidade (pausa/1×/2×/4×) e botão de menu. Só emite pedidos.

const Style = preload("res://src/ui/hud/hud_style.gd")
const Icons = preload("res://src/ui/hud/hud_icons.gd")
const Summaries = preload("res://src/ui/hud/hud_summaries.gd")
const Phrases = preload("res://src/ui/hud/hud_phrases.gd")
const HudIcon = preload("res://src/ui/hud/hud_icon.gd")
const IconButton = preload("res://src/ui/hud/icon_button.gd")

signal pause_requested
signal speed_requested(time_scale: float)
signal menu_requested

const SPEEDS: Array[float] = [1.0, 2.0, 4.0]
const BUTTON_SIZE := Vector2(38.0, 34.0)

var pause_button: IconButton = null
var menu_button: IconButton = null
var speed_buttons: Array[IconButton] = []
var _weather_icon: Control = null
var _time_label: Label = null
var _last_clock_text: String = ""

func _init() -> void:
	name = "StatusStrip"
	mouse_filter = Control.MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	_weather_icon = HudIcon.new(Icons.Kind.SUN, Style.AMBER, 26.0)
	_weather_icon.name = "WeatherIcon"
	row.add_child(_weather_icon)
	_time_label = Style.label(row, "Dia 1 · Manhã", "", "TimeLabel")
	_time_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Style.spacer(row, 6.0)
	pause_button = _make_button(row, "PauseButton", "", Icons.Kind.PAUSE, "Pausar ou continuar", "Espaço")
	pause_button.pressed.connect(func() -> void: pause_requested.emit())
	for scale: float in SPEEDS:
		var label_text: String = "%d×" % int(scale)
		var button: IconButton = _make_button(row, "Speed%d" % int(scale), label_text, -1, "Velocidade %s" % label_text, "")
		button.pressed.connect(func() -> void: speed_requested.emit(scale))
		speed_buttons.append(button)
	menu_button = _make_button(row, "MenuButton", "", Icons.Kind.MENU, "Menu (Esc)", "")
	menu_button.pressed.connect(func() -> void: menu_requested.emit())

func _make_button(p_parent: Node, p_name: String, p_text: String, p_icon: int, p_description: String, p_hint: String) -> IconButton:
	var button: IconButton = IconButton.new()
	button.name = p_name
	button.text = p_text
	button.icon_kind = p_icon
	button.toggle_mode = p_name != "MenuButton"
	button.custom_minimum_size = BUTTON_SIZE
	button.tooltip_text = p_description if p_hint.is_empty() else "%s (%s)" % [p_description, p_hint]
	button.accessibility_name = p_description
	p_parent.add_child(button)
	return button

func set_clock(p_clock: Dictionary) -> void:
	var text: String = Summaries.clock_text(p_clock)
	if text != _last_clock_text:
		_last_clock_text = text
		_time_label.text = text
	_weather_icon.kind = Phrases.weather_icon(int(p_clock["weather"]), bool(p_clock["night"]))
	_weather_icon.tint = Style.SKY if int(p_clock["weather"]) == 2 else (Style.LILAC if bool(p_clock["night"]) else Style.AMBER)
	_weather_icon.tooltip_text = str(p_clock["weather_name"])
	_weather_icon.accessibility_name = "Clima: %s" % str(p_clock["weather_name"])

func set_speed(p_time_scale: float, p_running: bool) -> void:
	pause_button.set_pressed_no_signal(not p_running)
	pause_button.icon_kind = Icons.Kind.PLAY if not p_running else Icons.Kind.PAUSE
	for index: int in range(speed_buttons.size()):
		speed_buttons[index].set_pressed_no_signal(p_running and is_equal_approx(p_time_scale, SPEEDS[index]))

func set_interactive(p_enabled: bool) -> void:
	var mode: int = Control.FOCUS_ALL if p_enabled else Control.FOCUS_NONE
	for button: IconButton in [pause_button, menu_button] + speed_buttons:
		button.disabled = not p_enabled
		button.focus_mode = mode
