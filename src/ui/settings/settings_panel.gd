extends VBoxContainer

const Settings = preload("res://src/config/game_settings.gd")

signal applied(values: Dictionary)
signal cancelled

var _controls: Dictionary[String, Control] = {}
var _scale := OptionButton.new()

func _ready() -> void:
	name = "SettingsPage"
	add_theme_constant_override("separation", 16)
	var heading := Label.new()
	heading.text = "Configurações"
	heading.theme_type_variation = "Heading"
	add_child(heading)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 32)
	add_child(columns)
	var left := _column(columns)
	_section(left, "ÁUDIO")
	_volume(left, "music", "Música")
	_volume(left, "sfx", "Efeitos")
	_volume(left, "ambience", "Ambiente")
	_volume(left, "ui", "Interface")
	_section(left, "VÍDEO")
	_toggle(left, "fullscreen", "Tela cheia")
	_toggle(left, "vsync", "Sincronização vertical")

	var right := _column(columns)
	_section(right, "ACESSIBILIDADE")
	_toggle(right, "large_text", "Texto ampliado")
	_toggle(right, "reduce_motion", "Reduzir movimento")
	_toggle(right, "reduce_flash", "Reduzir clarões")
	_toggle(right, "reduce_shake", "Reduzir tremor da câmera")
	_section(right, "INTERFACE E SOBREPOSIÇÕES")
	_toggle(right, "compact", "HUD compacto")
	_toggle(right, "intent_markers", "Marcadores de intenção")

	var row := HBoxContainer.new()
	left.add_child(row)
	var caption := Label.new()
	caption.text = "Escala da interface"
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	_scale.name = "InterfaceScale"
	_scale.accessibility_name = caption.text
	for scale_value: float in Settings.UI_SCALES:
		_scale.add_item("%d %%" % roundi(scale_value * 100))
	_scale.custom_minimum_size = Vector2(112, 36)
	row.add_child(_scale)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	add_child(actions)
	_action(actions, "ResetButton", "Padrões").pressed.connect(edit.bind(Settings.DEFAULTS))
	_action(actions, "CancelButton", "Cancelar").pressed.connect(cancelled.emit)
	var apply := _action(actions, "ApplyButton", "Aplicar")
	apply.theme_type_variation = "Primary"
	apply.pressed.connect(_apply)

func edit(values: Dictionary) -> void:
	for key: String in _controls:
		var control: Control = _controls[key]
		if control is HSlider:
			control.value = values[key]
		else:
			(control as CheckBox).set_pressed_no_signal(values[key])
	_scale.select(Settings.UI_SCALES.find(values.ui_scale))

func first_control() -> Control:
	return _controls.music

func _apply() -> void:
	var values := {"ui_scale": Settings.UI_SCALES[_scale.selected]}
	for key: String in _controls:
		var control: Control = _controls[key]
		values[key] = control.value if control is HSlider else (control as CheckBox).button_pressed
	applied.emit(values)

func _column(parent: Container) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 9)
	parent.add_child(column)
	return column

func _section(parent: Container, text: String) -> void:
	var title := Label.new()
	title.text = text
	title.theme_type_variation = "Eyebrow"
	parent.add_child(title)

func _volume(parent: Container, key: String, caption: String) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 36
	parent.add_child(row)
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = 120
	row.add_child(label)
	var slider := HSlider.new()
	slider.name = key.capitalize() + "Slider"
	slider.accessibility_name = caption
	slider.max_value = 1.0
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(132, 30)
	row.add_child(slider)
	var value := Label.new()
	value.text = "0 %"
	value.custom_minimum_size.x = 68
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	slider.value_changed.connect(func(level: float) -> void: value.text = "%d %%" % roundi(level * 100))
	slider.focus_entered.connect(func() -> void:
		label.text = "› " + caption
		label.add_theme_color_override("font_color", Color("ffd77f"))
	)
	slider.focus_exited.connect(func() -> void:
		label.text = caption
		label.remove_theme_color_override("font_color")
	)
	_controls[key] = slider

func _toggle(parent: Container, key: String, caption: String) -> void:
	var toggle := CheckBox.new()
	toggle.name = key.to_pascal_case() + "Toggle"
	toggle.text = caption
	toggle.custom_minimum_size.y = 36
	parent.add_child(toggle)
	_controls[key] = toggle

func _action(parent: Container, id: String, caption: String) -> Button:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button
