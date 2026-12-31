extends PanelContainer

const UI = preload("res://src/ui/evolution/evolution_style.gd")
const MAX_WAITING := 3

var _waiting: Array[Dictionary] = []
var _current: Dictionary = {}
var _latest_id: int = -1
var _title: Label
var _details: Label
var _timer := Timer.new()
var _intro: Tween
var _settings: Dictionary = {}

func _ready() -> void:
	name = "DiscoveryBanner"
	hide()
	mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	offset_left = -294
	offset_right = 294
	offset_top = 96
	offset_bottom = 96
	offset_transform_enabled = true
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	add_child(body)
	_title = UI.label(body, "", "Heading", false)
	_details = UI.label(body, "", "Note", false)
	for line: Label in [_title, _details]:
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer.one_shot = true
	_timer.ignore_time_scale = true
	_timer.timeout.connect(_advance)
	add_child(_timer)

func configure(settings: Dictionary, style: Theme) -> void:
	_settings = settings
	theme = style
	_settle()

func reset() -> void:
	_timer.stop()
	_settle()
	hide()
	_current = {}
	_latest_id = -1
	_waiting.clear()
	_title.text = ""
	_details.text = ""

func enqueue(event: Dictionary) -> void:
	# O diário atribui IDs crescentes dentro de cada mundo.
	if event.is_empty() or event.id <= _latest_id:
		return
	_latest_id = event.id
	if _waiting.size() >= MAX_WAITING:
		_waiting.pop_front()
	_waiting.append(event.duplicate())
	if _current.is_empty() and not _timer.paused:
		_advance()

func set_obscured(obscured: bool) -> void:
	_timer.paused = obscured
	visible = not obscured and not _current.is_empty()
	if not obscured and _current.is_empty() and not _waiting.is_empty():
		_advance()

func _advance() -> void:
	_settle()
	if _waiting.is_empty():
		_current = {}
		hide()
		return
	_current = _waiting.pop_front()
	var kind: String = _current.kind
	var color: Color = UI.accent(kind)
	add_theme_stylebox_override("panel", UI.box(UI.INK, color, 10))
	_title.add_theme_color_override("font_color", color)
	_title.text = "%s  ·  %s  /  Passo %d" % [UI.STATES.get(kind, kind), _current.code, _current.step]
	_details.text = UI.event_summary(_current)
	show()
	if not _settings.get("reduce_motion", false):
		offset_transform_position = Vector2(0, -5)
		_intro = create_tween().set_ignore_time_scale(true).set_trans(Tween.TRANS_QUAD)
		_intro.tween_property(self, "offset_transform_position", Vector2.ZERO, 0.18)
		if not _settings.get("reduce_flash", false):
			_intro.parallel().tween_property(self, "modulate:a", 1.0, 0.18).from(0.86)
	_timer.start(5.0)

func _settle() -> void:
	if _intro:
		_intro.kill()
		_intro = null
	offset_transform_position = Vector2.ZERO
	modulate = Color.WHITE
