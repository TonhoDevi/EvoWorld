extends Control

const Creature = preload("res://src/creatures/creature_state.gd")
const World = preload("res://src/3d/world_3d.gd")
const Behavior = preload("res://src/creatures/behavior/behavior_types.gd")
const Presentation = preload("res://src/creatures/presentation/creature_presentation.gd")
const MAX_MARKERS: int = 8
const DECISION_MARKER_SECONDS: float = 1.8
const INK := Color("102526")
const MINT := Color("9cf6cc")
const GOLD := Color("ffd17b")
const LABELS := ["Repouso", "Fugir", "Água", "Comida", "Descanso", "Abrigo", "Clima", "Par", "Reprodução", "Explorar", "Brincar"]

var _view: World
var _camera: Camera3D
var _representatives: Dictionary = {}
var _parents: Dictionary = {}
var _selected: int = -1
var _effect_at: Vector3
var _effect_text: String
var _effect_time: float = 0.0
var _success: bool
var _pulse: float = 0.0
var _pulse_id: int = -1
var options: Dictionary = {}
var _members: Dictionary[int, Creature] = {}
var _last_intents: Dictionary[int, StringName] = {}
var _marker_events: Dictionary[int, Dictionary] = {}
var _selected_partner_id: int = -1

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func bind_world(view: World, camera: Camera3D) -> void:
	_view = view
	_camera = camera
	_effect_time = 0.0
	_pulse = 0.0
	_representatives.clear()
	_parents.clear()
	_selected = -1
	_selected_partner_id = -1
	_members.clear()
	_last_intents.clear()
	_marker_events.clear()

func observe(members: Array, branches: Dictionary, selected: int) -> void:
	var selected_changed: bool = selected != _selected
	_selected = selected
	_selected_partner_id = -1
	_representatives.clear()
	_parents.clear()
	_members.clear()
	for member: Creature in members:
		_members[member.id] = member
		var branch: Dictionary = branches[member.branch_id]
		if member.alive and member.id == branch.representative_id:
			_representatives[member.branch_id] = member
			_parents[member.branch_id] = branch.parent_id
	var selected_member: Creature = _members.get(selected, null) as Creature
	if selected_member != null:
		var selected_presentation: Dictionary = Presentation.describe(selected_member)
		_selected_partner_id = int(selected_presentation.get("attention_id", -1))
		_observe_marker(
			selected_member,
			selected_presentation,
			true,
			selected_changed
		)
	var partner: Creature = _members.get(_selected_partner_id, null) as Creature
	if partner != null:
		_observe_marker(
			partner,
			Presentation.describe(partner),
			false,
			selected_changed
		)

func tool_feedback(position_3d: Vector3, success: bool, message: String) -> void:
	_effect_time = 0.95
	_effect_at = position_3d
	_success = success
	_effect_text = message

func pulse(id: int) -> void:
	_pulse = 1.6
	_pulse_id = id

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_effect_time = maxf(0.0, _effect_time - delta)
	_pulse = maxf(0.0, _pulse - delta)
	for member_id: int in _marker_events.keys():
		var event: Dictionary = _marker_events[member_id]
		event.remaining = maxf(float(event.remaining) - delta, 0.0)
		if event.remaining <= 0.0:
			_marker_events.erase(member_id)
	queue_redraw()

func _screen(id: int) -> Vector2:
	var point: Vector3 = _view.get_creature_visual_world_position(id)
	if not point.is_finite() or _camera.is_position_behind(point):
		return Vector2.INF
	return _camera.unproject_position(point)

func _draw() -> void:
	if not is_instance_valid(_view) or not is_instance_valid(_camera):
		return
	var reduced: bool = options.get("reduce_motion", false)
	var safe := Rect2(64, 134, size.x - 128, size.y - 160)
	var cap: int = clampi(floori(size.x / 230), 1, MAX_MARKERS)
	var placed: Array[Rect2] = []
	if _selected >= 0:
		var selected := _screen(_selected)
		if selected.is_finite():
			draw_arc(selected, 15.0, 0, TAU, 32, MINT, 2.0, true)
	if options.get("intent_markers", true):
		for member_id: int in [_selected, _selected_partner_id]:
			if member_id < 0 or not _marker_events.has(member_id):
				continue
			var event: Dictionary = _marker_events[member_id]
			var member: Creature = _members.get(member_id, null) as Creature
			if member == null or not member.alive:
				continue
			var at := _screen(member_id)
			if not safe.has_point(at) or placed.size() >= cap:
				continue
			var full: bool = member_id == _selected
			var title: String = String(event.title) if full else String(event.icon)
			var width: float = 132.0 if full else 34.0
			var bubble := Rect2(
				at + Vector2(-width * 0.5, -52.0),
				Vector2(width, 24.0)
			)
			var crowded: bool = false
			for previous: Rect2 in placed:
				if previous.intersects(bubble):
					crowded = true
					break
			if crowded:
				continue
			placed.append(bubble)
			_tag(bubble, title, MINT if full else GOLD)
	if _pulse > 0.0:
		var point := _screen(_pulse_id)
		if point.is_finite():
			draw_arc(point, 24.0 if reduced else 35.0 - _pulse * 13.0, 0.0, TAU, 32, GOLD, 2.0, true)
	if _effect_time > 0.0:
		var at := _camera.unproject_position(_effect_at)
		var color := MINT if _success else GOLD
		if not reduced and not options.get("reduce_flash", false) and _success:
			for i in range(6):
				draw_circle(at + Vector2.from_angle(i * TAU / 6) * (30.0 - _effect_time * 22.0), 3.0 * _effect_time, color)
		_tag(Rect2(at + Vector2(-66, -42), Vector2(132, 24)), _effect_text, color)

func _tag(rect: Rect2, title: String, color: Color) -> void:
	draw_rect(rect, INK)
	draw_rect(rect, color, false, 1.0)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 16), title,
		HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 14 if options.get("large_text", false) else 12, color)

func _observe_marker(
	p_member: Creature,
	p_presentation: Dictionary,
	p_full: bool,
	p_force: bool
) -> void:
	var intent: StringName = p_presentation.get("intent", &"idle")
	var previous: StringName = _last_intents.get(p_member.id, &"")
	_last_intents[p_member.id] = intent
	if not p_force and previous == intent:
		return
	_marker_events[p_member.id] = {
		"remaining": DECISION_MARKER_SECONDS,
		"title": "%s %s" % [
			_symbol_for(intent),
			String(p_presentation.get("label", "Atento")),
		],
		"icon": _symbol_for(intent),
		"full": p_full,
	}

func _symbol_for(p_intent: StringName) -> String:
	match p_intent:
		&"observe":
			return "?"
		&"walk":
			return ">"
		&"eat":
			return "*"
		&"drink":
			return "~"
		&"rest":
			return "z"
		&"social":
			return "o"
		&"escape":
			return "!"
		&"dead":
			return "x"
		_:
			return "."
