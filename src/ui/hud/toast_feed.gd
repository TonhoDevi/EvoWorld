extends VBoxContainer

# Avisos de eventos (canto inferior esquerdo): no máximo 3 empilhados, somem
# sozinhos. Consome GameSession.state.events.since(cursor) exatamente uma vez.

const Style = preload("res://src/ui/hud/hud_style.gd")
const Phrases = preload("res://src/ui/hud/hud_phrases.gd")
const HudIcon = preload("res://src/ui/hud/hud_icon.gd")

const MAX_TOASTS: int = 3
const LIFETIME: float = 4.5
const FADE_TIME: float = 0.6

var reduced_motion: bool = false
var _session: RefCounted = null
var _cursor: int = 0
var _items: Array[Dictionary] = []

func _init() -> void:
	name = "ToastFeed"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	alignment = BoxContainer.ALIGNMENT_END
	add_theme_constant_override("separation", 6)
	set_process(false)

# Começa no fim do log: eventos anteriores ao bind (save, mundo novo) não
# viram aviso.
func bind_session(p_session: RefCounted) -> void:
	clear()
	_session = p_session
	_cursor = int(p_session.state.events.last_seq) if p_session != null else 0

func poll() -> void:
	if _session == null:
		return
	var events: Array[Dictionary] = _session.state.events.since(_cursor)
	for event: Dictionary in events:
		_cursor = maxi(_cursor, int(event["seq"]))
		var toast: Dictionary = Phrases.toast(event)
		if not toast.is_empty():
			push(str(toast["text"]), int(toast["tone"]), int(toast["icon"]))

func push(p_text: String, p_tone: int, p_icon: int) -> void:
	for item: Dictionary in _items:
		if str(item["text"]) == p_text:
			item["age"] = 0.0
			(item["node"] as Control).modulate.a = 1.0
			return
	while _items.size() >= MAX_TOASTS:
		_remove(0)
	var panel := PanelContainer.new()
	panel.name = "Toast"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	panel.add_theme_stylebox_override("panel", Style.box(Style.INK, Phrases.tone_color(p_tone), 12, 10, 6))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	row.add_child(HudIcon.new(p_icon, Phrases.tone_color(p_tone), 20.0))
	var label: Label = Style.label(row, p_text, "", "ToastText")
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	panel.accessibility_name = p_text
	add_child(panel)
	_items.append({"node": panel, "text": p_text, "age": 0.0})
	set_process(true)

func _process(p_delta: float) -> void:
	for index: int in range(_items.size() - 1, -1, -1):
		var item: Dictionary = _items[index]
		item["age"] = float(item["age"]) + p_delta
		var age: float = float(item["age"])
		if age >= LIFETIME:
			_remove(index)
		elif not reduced_motion and age > LIFETIME - FADE_TIME:
			(item["node"] as Control).modulate.a = (LIFETIME - age) / FADE_TIME
	if _items.is_empty():
		set_process(false)

func _remove(p_index: int) -> void:
	var node: Node = _items[p_index]["node"]
	_items.remove_at(p_index)
	remove_child(node)
	node.queue_free()

func clear() -> void:
	while not _items.is_empty():
		_remove(0)

func count() -> int:
	return _items.size()

func texts() -> Array[String]:
	var result: Array[String] = []
	for item: Dictionary in _items:
		result.append(str(item["text"]))
	return result

func panel_controls() -> Array[Control]:
	var result: Array[Control] = []
	for item: Dictionary in _items:
		result.append(item["node"] as Control)
	return result
