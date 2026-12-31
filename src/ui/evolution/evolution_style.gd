extends RefCounted

const DISPLAY = preload("res://assets/fonts/SpaceGrotesk.ttf")
const MONO = preload("res://assets/fonts/JetBrainsMono.ttf")
const INK := Color("06161e")
const SURFACE := Color("0b232b")
const LINE := Color("245059")
const TEXT := Color("e4f5f1")
const MUTED := Color("a2c4c6")
const TEAL := Color("6de7c6")
const AMBER := Color("ffd079")
const CORAL := Color("ffa794")
const STATES := {
	"root": "Raiz",
	"candidate": "Candidata",
	"confirmed": "Confirmada",
	"extinct": "Extinta",
	"merged": "Reintegrada",
	"named": "Nomeada",
}

static func accent(state: String) -> Color:
	match state:
		"candidate": return AMBER
		"extinct": return CORAL
		"confirmed", "named": return TEAL
		_: return MUTED

static func box(fill: Color, edge: Color, padding: int = 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(padding)
	return style

static func build(large: bool) -> Theme:
	var theme := Theme.new()
	var size: int = 18 if large else 15
	theme.default_font = DISPLAY
	theme.default_font_size = size
	theme.set_stylebox("panel", "PanelContainer", box(SURFACE, LINE, 14))
	theme.set_constant("separation", "VBoxContainer", 9)
	theme.set_constant("separation", "HBoxContainer", 10)
	theme.set_color("font_color", "Label", TEXT)
	for variation: String in ["Title", "Heading", "Caption", "Data", "Note"]:
		theme.set_type_variation(variation, "Label")
	for variation: String in ["Caption", "Data"]:
		theme.set_font("font", variation, MONO)
		theme.set_font_size("font_size", variation, size - 2)
	theme.set_font_size("font_size", "Title", size + 11)
	theme.set_font_size("font_size", "Heading", size + 5)
	theme.set_color("font_color", "Caption", TEAL)
	theme.set_color("font_color", "Note", MUTED)
	theme.set_color("font_color", "Data", TEXT)

	var focus := box(Color.TRANSPARENT, AMBER)
	focus.set_border_width_all(2)
	theme.set_stylebox("focus", "ScrollContainer", focus)
	var normal := box(Color("11353e"), Color("33616b"), 7)
	var hover := box(Color("194951"), TEAL, 7)
	var pressed := box(TEAL, TEAL, 7)
	for type: String in ["Button", "OptionButton", "LineEdit", "Tree"]:
		theme.set_stylebox("focus", type, focus)
		theme.set_stylebox("normal", type, normal)
		theme.set_color("font_color", type, TEXT)
		theme.set_color("font_focus_color", type, TEXT)
		theme.set_color("font_disabled_color", type, MUTED)
		theme.set_stylebox("hover", type, hover)
		theme.set_stylebox("pressed", type, pressed)
		theme.set_stylebox("hover_pressed", type, pressed)
		theme.set_stylebox("disabled", type, box(INK, LINE, 7))
		theme.set_color("font_pressed_color", type, INK)
		theme.set_color("font_hover_pressed_color", type, INK)
	theme.set_color("font_placeholder_color", "LineEdit", MUTED)
	theme.set_stylebox("panel", "Tree", box(INK, LINE, 5))
	theme.set_stylebox("selected", "Tree", box(Color("17494c"), TEAL))
	theme.set_stylebox("selected_focus", "Tree", box(Color("17494c"), TEAL))
	theme.set_constant("draw_relationship_lines", "Tree", 1)
	theme.set_constant("draw_guides", "Tree", 0)
	theme.set_constant("item_margin", "Tree", 16)
	theme.set_color("relationship_line_color", "Tree", Color("5e9f9d"))
	theme.set_color("font_selected_color", "Tree", TEXT)
	theme.set_font_size("title_button_font_size", "Tree", size - 1)
	theme.set_color("title_button_color", "Tree", MUTED)
	for state: String in ["normal", "hover", "pressed"]:
		theme.set_stylebox("title_button_" + state, "Tree", box(INK, INK, 5))
	theme.set_stylebox("background", "ProgressBar", box(INK, INK))
	theme.set_stylebox("fill", "ProgressBar", box(TEAL, TEAL))
	return theme

static func label(parent: Control, text: String, style: String = "", wrap: bool = true) -> Label:
	var result := Label.new()
	result.text = text
	result.theme_type_variation = style
	if wrap:
		result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(result)
	return result

static func button(parent: Control, node_name: String, text: String, action: Callable) -> Button:
	var result := Button.new()
	result.name = node_name
	result.text = text
	result.custom_minimum_size.y = 36
	result.pressed.connect(action)
	parent.add_child(result)
	return result

static func card(parent: Control, node_name: String, weight: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.name = node_name
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = weight
	parent.add_child(panel)
	var body := VBoxContainer.new()
	panel.add_child(body)
	return body

static func scroll(parent: Control) -> ScrollContainer:
	var result := ScrollContainer.new()
	result.size_flags_vertical = Control.SIZE_EXPAND_FILL
	result.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	result.follow_focus = true
	result.focus_mode = Control.FOCUS_ALL
	result.gui_input.connect(_page.bind(result))
	parent.add_child(result)
	return result

static func _page(event: InputEvent, port: ScrollContainer) -> void:
	var down: bool = event.is_action_pressed("ui_page_down", true)
	if down or event.is_action_pressed("ui_page_up", true):
		port.scroll_vertical += int(port.size.y * 0.85) * (1 if down else -1)
		port.accept_event()

static func event_summary(event: Dictionary) -> String:
	var cause: String = event.get("cause", "")
	var target: String = "/7" if event.kind == "candidate" else ""
	return "%s  ·  %.2f%% de distância  ·  %d%s vivos%s" % [
		event.location, float(event.distance) * 100.0, event.population,
		target, "  ·  " + cause if not cause.is_empty() else "",
	]
