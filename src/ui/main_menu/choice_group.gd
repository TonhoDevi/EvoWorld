extends RefCounted

# Grupo exclusivo de botões de escolha: exatamente um valor selecionado.
# O valor fica na lógica do grupo, não no botão; `pressed` troca a seleção mesmo
# quando o clique é simulado e `button_pressed` não alterna sozinho.

const Widgets = preload("res://src/ui/main_menu/menu_widgets.gd")

signal changed(value: Variant)

var selected: Variant = null
var _buttons: Dictionary = {}

func add(parent: Container, value: Variant, caption: String, node_name: String) -> Button:
	var button := Widgets.button(parent, node_name, caption, 44.0)
	button.theme_type_variation = "Choice"
	button.toggle_mode = true
	button.pressed.connect(func() -> void: select(value, true))
	_buttons[value] = button
	return button

func select(value: Variant, notify: bool = false) -> void:
	if not _buttons.has(value):
		return
	selected = value
	for key: Variant in _buttons:
		(_buttons[key] as Button).set_pressed_no_signal(key == value)
	if notify:
		changed.emit(value)

func button_for(value: Variant) -> Button:
	return _buttons.get(value)

func values() -> Array:
	return _buttons.keys()
