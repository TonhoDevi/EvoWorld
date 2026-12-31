extends RefCounted

# Tema do menu: compartilhado pelo menu principal e pelo modal de Sandbox da HUD.
# Variações: Heading/Subheading/Eyebrow/Muted (Label), Primary/Choice/Card
# (Button) e Inset (PanelContainer).

static func build() -> Theme:
	var result := Theme.new()
	result.default_font = preload("res://assets/fonts/SpaceGrotesk.ttf")
	result.default_font_size = 18
	result.set_type_variation("Heading", "Label")
	result.set_type_variation("Subheading", "Label")
	result.set_type_variation("Eyebrow", "Label")
	result.set_type_variation("Muted", "Label")
	result.set_type_variation("Primary", "Button")
	result.set_type_variation("Choice", "Button")
	result.set_type_variation("Card", "Button")
	result.set_type_variation("Inset", "PanelContainer")
	result.set_font_size("font_size", "Heading", 27)
	result.set_font_size("font_size", "Subheading", 21)
	result.set_font("font", "Eyebrow", preload("res://assets/fonts/JetBrainsMono.ttf"))
	result.set_font_size("font_size", "Eyebrow", 14)
	result.set_color("font_color", "Eyebrow", Color("9befd4"))
	result.set_color("font_color", "Muted", Color("b3c9ca"))
	var panel := box("071d25fa", "4c8782", 18)
	panel.set_content_margin_all(28)
	panel.shadow_size = 20
	panel.shadow_color = Color("00101966")
	result.set_stylebox("panel", "PanelContainer", panel)
	var inset := box("0b2a32", "29565c", 12)
	inset.set_content_margin_all(14)
	result.set_stylebox("panel", "Inset", inset)

	var focus := box("00000000", "ffd77f")
	focus.set_border_width_all(3)
	for kind: String in ["Button", "CheckBox", "OptionButton", "HSlider", "LineEdit"]:
		result.set_stylebox("focus", kind, focus)
	result.set_stylebox("normal", "Button", box("11333b", "29565c"))
	result.set_stylebox("disabled", "Button", box("0a262f", "203e44"))
	result.set_color("font_disabled_color", "Button", Color("a4bbbd"))
	result.set_stylebox("hover", "Button", box("194750", "6ad3c0"))
	result.set_stylebox("pressed", "Button", box("205859", "88e9cc"))
	for state: String in ["normal", "hover", "pressed"]:
		var fill := "89e7c7" if state == "normal" else "b4f5d7"
		result.set_stylebox(state, "Primary", box(fill, "b6f9dd"))
	for key: String in ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		result.set_color(key, "Primary", Color("082528"))

	# Opção selecionada de um grupo exclusivo: borda dupla e preenchimento mais claro.
	var selected := box("1d6a66", "9befd4")
	selected.set_border_width_all(2)
	var selected_hover := box("247a74", "c8fbe6")
	selected_hover.set_border_width_all(2)
	result.set_stylebox("pressed", "Choice", selected)
	result.set_stylebox("hover_pressed", "Choice", selected_hover)
	for key: String in ["font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		result.set_color(key, "Choice", Color("f4fffb"))

	# Cartão clicável: o botão inteiro é o cartão, e o conteúdo são rótulos filhos.
	var card_focus := box("00000000", "ffd77f", 12)
	card_focus.set_border_width_all(3)
	result.set_stylebox("normal", "Card", box("0b2a32", "29565c", 12))
	result.set_stylebox("hover", "Card", box("143a42", "6ad3c0", 12))
	result.set_stylebox("pressed", "Card", box("205859", "88e9cc", 12))
	result.set_stylebox("focus", "Card", card_focus)

	var field := box("0a262f", "3b6e73")
	field.content_margin_top = 6
	field.content_margin_bottom = 6
	result.set_stylebox("normal", "LineEdit", field)
	result.set_color("font_color", "LineEdit", Color("f4fffb"))
	result.set_color("font_placeholder_color", "LineEdit", Color("8fa9ab"))
	result.set_color("caret_color", "LineEdit", Color("ffd77f"))
	result.set_color("selection_color", "LineEdit", Color("2f8f86aa"))
	return result

static func box(fill: String, border: String, radius: int = 9) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = Color(fill)
	result.border_color = Color(border)
	result.set_border_width_all(1)
	result.set_corner_radius_all(radius)
	result.content_margin_left = 12
	result.content_margin_right = 12
	return result
