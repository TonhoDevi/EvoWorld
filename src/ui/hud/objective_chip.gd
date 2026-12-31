extends PanelContainer

# UM chip com o objetivo atual do cenário. Fica oculto no Sandbox.

const Style = preload("res://src/ui/hud/hud_style.gd")
const Icons = preload("res://src/ui/hud/hud_icons.gd")
const HudIcon = preload("res://src/ui/hud/hud_icon.gd")

const WIDTH: float = 300.0

var _label: Label = null

func _init() -> void:
	name = "ObjectiveChip"
	mouse_filter = Control.MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(WIDTH, 0.0)
	visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var icon := HudIcon.new(Icons.Kind.CHECK, Style.MINT, 22.0)
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(icon)
	_label = Style.label(row, "", "", "ObjectiveLabel")
	_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func set_objective(p_text: String) -> void:
	if p_text == _label.text and visible == not p_text.is_empty():
		return
	_label.text = p_text
	visible = not p_text.is_empty()
	accessibility_name = "Objetivo: %s" % p_text
	tooltip_text = "Objetivo atual: %s" % p_text

func text() -> String:
	return _label.text

func label_node() -> Label:
	return _label
