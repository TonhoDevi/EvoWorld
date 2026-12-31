extends RefCounted

static func build() -> Theme:
	var theme := Theme.new()
	var display_font: Font = load("res://assets/fonts/SpaceGrotesk.ttf") as Font
	if display_font != null:
		theme.default_font = display_font
	theme.default_font_size = 15
	theme.set_color(
		"font_color",
		"Label",
		Color(0.81, 0.91, 0.90, 1.0)
	)

	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.018, 0.052, 0.064, 0.99)
	panel.border_color = Color(0.22, 0.49, 0.50, 0.95)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(9)
	panel.content_margin_left = 6.0
	panel.content_margin_top = 5.0
	panel.content_margin_right = 6.0
	panel.content_margin_bottom = 5.0
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_stylebox(
		"panel",
		"TabContainer",
		panel.duplicate() as StyleBoxFlat
	)
	theme.set_stylebox(
		"panel",
		"NeuralLabNetworkView",
		panel.duplicate() as StyleBoxFlat
	)

	var button_normal := StyleBoxFlat.new()
	button_normal.bg_color = Color(0.035, 0.105, 0.125, 0.99)
	button_normal.border_color = Color(0.25, 0.49, 0.50, 0.98)
	button_normal.set_border_width_all(1)
	button_normal.set_corner_radius_all(7)
	button_normal.content_margin_left = 10.0
	button_normal.content_margin_right = 10.0
	theme.set_stylebox("normal", "Button", button_normal)
	theme.set_stylebox("normal", "CheckButton", button_normal)
	theme.set_color("font_color", "Button", Color(0.89, 0.96, 0.94, 1.0))
	theme.set_color(
		"font_hover_color",
		"Button",
		Color(1.0, 0.86, 0.42, 1.0)
	)
	theme.set_color(
		"font_pressed_color",
		"Button",
		Color(0.015, 0.065, 0.070, 1.0)
	)
	theme.set_color(
		"font_disabled_color",
		"Button",
		Color(0.45, 0.55, 0.55, 1.0)
	)

	var button_hover := button_normal.duplicate() as StyleBoxFlat
	button_hover.bg_color = Color(0.065, 0.18, 0.19, 1.0)
	button_hover.border_color = Color(0.55, 0.90, 0.81, 1.0)
	theme.set_stylebox("hover", "Button", button_hover)

	var button_pressed := button_normal.duplicate() as StyleBoxFlat
	button_pressed.bg_color = Color(0.49, 0.88, 0.76, 1.0)
	button_pressed.border_color = Color(0.74, 1.0, 0.92, 1.0)
	theme.set_stylebox("pressed", "Button", button_pressed)
	theme.set_stylebox("pressed", "CheckButton", button_pressed)

	var button_focus := button_hover.duplicate() as StyleBoxFlat
	button_focus.border_color = Color(1.0, 0.82, 0.26, 1.0)
	button_focus.set_border_width_all(3)
	theme.set_stylebox("focus", "Button", button_focus)
	theme.set_stylebox("focus", "CheckButton", button_focus)

	var scroll_panel := panel.duplicate() as StyleBoxFlat
	scroll_panel.bg_color = Color(0.010, 0.031, 0.040, 0.86)
	theme.set_stylebox("panel", "ScrollContainer", scroll_panel)
	return theme
