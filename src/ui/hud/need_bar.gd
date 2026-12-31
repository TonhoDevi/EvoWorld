extends Control

# Necessidade como barra com ícone: cheia = bem atendida. Sem número cru;
# o valor por extenso fica no accessibility_name ("Sede: 72%").

const Icons = preload("res://src/ui/hud/hud_icons.gd")
const Style = preload("res://src/ui/hud/hud_style.gd")
const LOW_THRESHOLD: float = 0.25
const ROW_HEIGHT: float = 26.0
const ICON_SIZE: float = 22.0
const NAME_WIDTH: float = 74.0

var need_name: String = ""
var icon_kind: int = Icons.Kind.DROP
var color: Color = Style.SKY
var reduced_motion: bool = false
var value: float = 1.0
var _shown: float = 1.0

func _init(p_name: String = "", p_icon: int = Icons.Kind.DROP, p_color: Color = Style.SKY) -> void:
	need_name = p_name
	icon_kind = p_icon
	color = p_color
	custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(false)

# p_satisfaction: 0 = crítica, 1 = plena.
func set_satisfaction(p_satisfaction: float) -> void:
	value = clampf(p_satisfaction, 0.0, 1.0)
	accessibility_name = "%s: %d%%" % [need_name, roundi(value * 100.0)]
	if reduced_motion:
		_shown = value
		queue_redraw()
	else:
		set_process(true)

func is_low() -> bool:
	return value < LOW_THRESHOLD

func _process(p_delta: float) -> void:
	_shown = move_toward(_shown, value, p_delta * 0.6)
	queue_redraw()
	if is_equal_approx(_shown, value):
		set_process(false)

func _draw() -> void:
	var low: bool = _shown < LOW_THRESHOLD
	var tone: Color = Style.CORAL if low else color
	Icons.paint(self, icon_kind, Rect2(0.0, (size.y - ICON_SIZE) * 0.5, ICON_SIZE, ICON_SIZE), tone)
	var font: Font = get_theme_default_font()
	var font_size: int = get_theme_font_size("font_size", "Caption")
	draw_string(font, Vector2(ICON_SIZE + 6.0, size.y * 0.5 + font_size * 0.36), need_name, HORIZONTAL_ALIGNMENT_LEFT, NAME_WIDTH, font_size, Style.CORAL if low else Style.MUTED)
	var track_x: float = ICON_SIZE + 6.0 + NAME_WIDTH
	var track := Rect2(track_x, size.y * 0.5 - 5.0, maxf(size.x - track_x, 24.0), 10.0)
	draw_rect(track, Color(1.0, 1.0, 1.0, 0.14))
	draw_rect(Rect2(track.position, Vector2(track.size.x * _shown, track.size.y)), tone)
