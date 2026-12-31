extends Button

# Botão com ícone desenhado (hud_icons.gd) e uma dica de atalho opcional no
# canto. Sem texto, o ícone fica centralizado (botões compactos).

const Icons = preload("res://src/ui/hud/hud_icons.gd")
const ICON_SIZE: float = 22.0
const STATES: Array[String] = ["normal", "hover", "pressed", "hover_pressed", "disabled"]

var icon_kind: int = -1:
	set(value):
		icon_kind = value
		_apply_padding()
		queue_redraw()
var key_hint: String = "":
	set(value):
		key_hint = value
		_apply_padding()
		queue_redraw()
# Cor própria do ícone (alfa 0 = usa a cor do texto do botão).
var icon_tint: Color = Color(0.0, 0.0, 0.0, 0.0):
	set(value):
		icon_tint = value
		queue_redraw()

func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_text = false

func _ready() -> void:
	_apply_padding()

func _notification(p_what: int) -> void:
	if p_what == NOTIFICATION_THEME_CHANGED or p_what == NOTIFICATION_ENTER_TREE:
		_apply_padding()

func _apply_padding() -> void:
	if not is_inside_tree():
		return
	for state: String in STATES:
		remove_theme_stylebox_override(state)
	var extra_left: float = ICON_SIZE + 7.0 if icon_kind >= 0 and not text.is_empty() else 0.0
	var extra_right: float = 11.0 if not key_hint.is_empty() else 0.0
	if extra_left == 0.0 and extra_right == 0.0:
		return
	for state: String in STATES:
		var base := get_theme_stylebox(state) as StyleBoxFlat
		if base == null:
			continue
		var padded := base.duplicate() as StyleBoxFlat
		padded.content_margin_left = base.content_margin_left + extra_left
		padded.content_margin_right = base.content_margin_right + extra_right
		add_theme_stylebox_override(state, padded)

func _draw() -> void:
	var color: Color = _current_color()
	if icon_kind >= 0:
		var slot := Rect2(0.0, (size.y - ICON_SIZE) * 0.5, ICON_SIZE, ICON_SIZE)
		if text.is_empty():
			slot.position.x = (size.x - ICON_SIZE) * 0.5
		else:
			slot.position.x = get_theme_stylebox("normal").get_margin(SIDE_LEFT) - 1.0
		var tint: Color = icon_tint if icon_tint.a > 0.0 and not disabled else color
		Icons.paint(self, icon_kind, slot, tint)
	if not key_hint.is_empty():
		var font: Font = get_theme_default_font()
		var hint_color := Color(color.r, color.g, color.b, 0.72)
		draw_string(font, Vector2(size.x - 14.0, 15.0), key_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, hint_color)

func _current_color() -> Color:
	if disabled:
		return get_theme_color("font_disabled_color")
	if button_pressed:
		return get_theme_color("font_pressed_color")
	if is_hovered():
		return get_theme_color("font_hover_color")
	return get_theme_color("font_color")
