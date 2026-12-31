extends RefCounted

# Estilo único da HUD de jogo: painéis escuros e quentes, translúcidos, com
# cantos arredondados. Só usa a fonte que o projeto já distribui.

const FONT = preload("res://assets/fonts/SpaceGrotesk.ttf")

const INK := Color(0.025, 0.07, 0.088, 0.88)
const INK_SOLID := Color(0.02, 0.055, 0.07, 0.97)
const EDGE := Color(0.30, 0.53, 0.51, 0.85)
const TEXT := Color("f1faf6")
const MUTED := Color("bcd0d0")
const GOLD := Color("ffd77f")
const MINT := Color("9befd4")
const CORAL := Color("ff9f8c")
const SKY := Color("86d4ff")
const AMBER := Color("ffb454")
const LILAC := Color("c2adff")
const DARK_TEXT := Color("0a2428")

const MARGIN: int = 14
const GAP: int = 8
const BASE_FONT_SIZE: int = 17
const LARGE_FONT_SIZE: int = 21

static func box(
	p_fill: Color = INK,
	p_edge: Color = EDGE,
	p_radius: int = 14,
	p_pad_h: int = 12,
	p_pad_v: int = 8
) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = p_fill
	result.border_color = p_edge
	result.set_border_width_all(1)
	result.set_corner_radius_all(p_radius)
	result.content_margin_left = p_pad_h
	result.content_margin_right = p_pad_h
	result.content_margin_top = p_pad_v
	result.content_margin_bottom = p_pad_v
	return result

static func build_theme(p_large_text: bool) -> Theme:
	var theme := Theme.new()
	var size: int = LARGE_FONT_SIZE if p_large_text else BASE_FONT_SIZE
	theme.default_font = FONT
	theme.default_font_size = size
	theme.set_color("font_color", "Label", TEXT)
	theme.set_type_variation("Muted", "Label")
	theme.set_color("font_color", "Muted", MUTED)
	theme.set_type_variation("Gold", "Label")
	theme.set_color("font_color", "Gold", GOLD)
	theme.set_type_variation("Title", "Label")
	theme.set_font_size("font_size", "Title", size + 5)
	theme.set_type_variation("Caption", "Label")
	theme.set_font_size("font_size", "Caption", maxi(size - 3, 13))
	theme.set_color("font_color", "Caption", MUTED)
	var panel: StyleBoxFlat = box()
	panel.shadow_size = 8
	panel.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	theme.set_stylebox("panel", "PanelContainer", panel)
	_style_buttons(theme)
	return theme

static func _style_buttons(p_theme: Theme) -> void:
	var focus := box(Color(0.0, 0.0, 0.0, 0.0), GOLD, 12, 0, 0)
	focus.set_border_width_all(3)
	p_theme.set_stylebox("focus", "Button", focus)
	p_theme.set_stylebox("normal", "Button", box(Color(0.10, 0.21, 0.25, 0.94), Color(0.27, 0.48, 0.48, 0.9), 11, 12, 6))
	p_theme.set_stylebox("hover", "Button", box(Color(0.15, 0.30, 0.34, 0.97), Color(0.52, 0.85, 0.78, 1.0), 11, 12, 6))
	p_theme.set_stylebox("pressed", "Button", box(Color(0.99, 0.84, 0.50, 0.98), Color(1.0, 0.92, 0.70, 1.0), 11, 12, 6))
	p_theme.set_stylebox("hover_pressed", "Button", box(Color(1.0, 0.89, 0.60, 1.0), Color(1.0, 0.95, 0.78, 1.0), 11, 12, 6))
	p_theme.set_stylebox("disabled", "Button", box(Color(0.07, 0.15, 0.18, 0.9), Color(0.20, 0.34, 0.36, 0.8), 11, 12, 6))
	p_theme.set_color("font_color", "Button", TEXT)
	p_theme.set_color("font_hover_color", "Button", Color.WHITE)
	p_theme.set_color("font_focus_color", "Button", TEXT)
	p_theme.set_color("font_disabled_color", "Button", Color("a4bbbd"))
	for key: String in ["font_pressed_color", "font_hover_pressed_color"]:
		p_theme.set_color(key, "Button", DARK_TEXT)
	p_theme.set_type_variation("Accent", "Button")
	for state: String in ["normal", "hover", "pressed"]:
		var fill: Color = Color(0.99, 0.84, 0.50, 0.98) if state == "normal" else Color(1.0, 0.9, 0.62, 1.0)
		p_theme.set_stylebox(state, "Accent", box(fill, Color(1.0, 0.93, 0.72, 1.0), 11, 14, 6))
	for key: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		p_theme.set_color(key, "Accent", DARK_TEXT)

static func label(p_parent: Node, p_text: String, p_variation: String = "", p_name: String = "") -> Label:
	var result := Label.new()
	result.text = p_text
	result.theme_type_variation = p_variation
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not p_name.is_empty():
		result.name = p_name
	p_parent.add_child(result)
	return result

static func spacer(p_parent: Node, p_width: float = 0.0) -> Control:
	var result := Control.new()
	result.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result.custom_minimum_size = Vector2(p_width, 0.0)
	if p_width <= 0.0:
		result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p_parent.add_child(result)
	return result
