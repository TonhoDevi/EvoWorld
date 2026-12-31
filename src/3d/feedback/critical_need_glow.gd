extends RefCounted

const GroundRing = preload("res://src/3d/feedback/ground_ring.gd")
const CreatureTracker = preload("res://src/3d/feedback/creature_tracker.gd")
const Anchors = preload("res://src/3d/feedback/feedback_anchors.gd")
const RingPresets = preload("res://src/3d/feedback/ring_presets.gd")

# Presenca sutil para necessidade critica: um halo baixo no chao, com a cor da
# necessidade (sede azul, fome ambar, cansaco lavanda, saude rosada). Nada de
# setas nem icones: so a criatura mais pressionada ganha brilho, no maximo 3 ao
# mesmo tempo, e somente de perto ou quando selecionada, para nao poluir a tela.

const MAX_GLOWS: int = 3
const SCAN_INTERVAL: float = 0.5
const FADE_FROM: float = 0.88
const FADE_TO: float = 0.97
const BREATH_RATE: float = 1.7

var _marks: GroundRing = null
var _view: Object = null
var _tracker: CreatureTracker = null
var _slots: Dictionary = {}
var _levels: Dictionary = {}
var _clock: float = 0.0
var _scan_timer: float = 0.0

func configure(p_marks: GroundRing, p_view: Object, p_tracker: CreatureTracker) -> void:
	_marks = p_marks
	_view = p_view
	_tracker = p_tracker
	clear()

func clear() -> void:
	for id: Variant in _slots:
		if _marks != null:
			_marks.release(int(_slots[id]))
	_slots.clear()
	_levels.clear()
	_scan_timer = 0.0

func glow_count() -> int:
	return _slots.size()

# `p_visible=false` (modo Foto, zoom longe) apaga sem perder o estado da varredura.
func update(p_delta: float, p_reduced: bool, p_selected_id: int, p_visible: bool) -> void:
	_clock += p_delta
	_scan_timer -= p_delta
	if _scan_timer <= 0.0:
		_scan_timer = SCAN_INTERVAL
		_scan(p_selected_id)
	for id: Variant in _slots.keys():
		var creature: Object = _tracker.find(int(id))
		var slot: int = int(_slots[id])
		if creature == null or not p_visible:
			_marks.place(slot, Vector3(0.0, -1000.0, 0.0), 0.0)
			continue
		var level: float = float(_levels.get(id, 0.0))
		var intensity: float = smoothstep(FADE_FROM, FADE_TO, level)
		if int(id) != p_selected_id:
			intensity *= 0.8
		if not p_reduced:
			intensity *= 0.78 + 0.22 * sin(_clock * BREATH_RATE + float(int(id)))
		_marks.place(slot, Anchors.creature_point(_view, creature), intensity)

func _scan(p_selected_id: int) -> void:
	var ranked: Array[Dictionary] = []
	for creature: Object in _tracker.living():
		var need: Dictionary = pressing_need(creature)
		var level: float = float(need["level"])
		if level >= FADE_FROM:
			ranked.append({"id": int(creature.get("id")), "level": level, "preset": need["preset"]})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["id"]) == p_selected_id:
			return true
		if int(b["id"]) == p_selected_id:
			return false
		return float(a["level"]) > float(b["level"])
	)
	var keep: Dictionary = {}
	for entry: Dictionary in ranked.slice(0, MAX_GLOWS):
		var id: int = int(entry["id"])
		keep[id] = true
		_levels[id] = entry["level"]
		if not _slots.has(id):
			_slots[id] = _marks.spawn_persistent(Vector3(0.0, -1000.0, 0.0), entry["preset"])
	for id: Variant in _slots.keys():
		if not keep.has(id):
			_marks.release(int(_slots[id]))
			_slots.erase(id)
			_levels.erase(id)

# A necessidade mais alta da criatura e o preset visual correspondente.
static func pressing_need(p_creature: Object) -> Dictionary:
	var thirst: float = float(p_creature.get("thirst")) / 100.0
	var hunger: float = float(p_creature.get("hunger")) / 100.0
	var tired: float = float(p_creature.get("tiredness")) / 100.0
	var harm: float = 1.0 - clampf(float(p_creature.get("health")), 0.0, 1.0)
	var level: float = maxf(maxf(thirst, hunger), maxf(tired, harm))
	var preset: Dictionary = RingPresets.NEED_THIRST
	if level == hunger:
		preset = RingPresets.NEED_HUNGER
	elif level == tired:
		preset = RingPresets.NEED_REST
	elif level == harm:
		preset = RingPresets.NEED_HEALTH
	return {"level": level, "preset": preset}
