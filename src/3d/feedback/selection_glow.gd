extends RefCounted

const GroundRing = preload("res://src/3d/feedback/ground_ring.gd")
const CreatureTracker = preload("res://src/3d/feedback/creature_tracker.gd")
const Anchors = preload("res://src/3d/feedback/feedback_anchors.gd")
const RingPresets = preload("res://src/3d/feedback/ring_presets.gd")

# Destaque suave da criatura selecionada: um halo menta no chao, sob o corpo,
# que respira devagar. Fica abaixo do bicho (nunca o cobre) e muda sem pulso
# quando o movimento reduzido esta ativo.

const FADE_SECONDS: float = 0.22
const BREATH_RATE: float = 1.3

var _marks: GroundRing = null
var _view: Object = null
var _tracker: CreatureTracker = null
var _slot: int = -1
var _shown_id: int = -1
var _intensity: float = 0.0
var _clock: float = 0.0

func configure(p_marks: GroundRing, p_view: Object, p_tracker: CreatureTracker) -> void:
	clear()
	_marks = p_marks
	_view = p_view
	_tracker = p_tracker
	_slot = _marks.spawn_persistent(Vector3(0.0, -1000.0, 0.0), RingPresets.SELECTION)

func clear() -> void:
	if _marks != null and _slot >= 0:
		_marks.release(_slot)
	_slot = -1
	_shown_id = -1
	_intensity = 0.0

func current_intensity() -> float:
	return _intensity

func shown_id() -> int:
	return _shown_id

func update(p_delta: float, p_reduced: bool, p_selected_id: int, p_visible: bool) -> void:
	if _slot < 0:
		return
	_clock += p_delta
	var wanted: int = -1
	if p_selected_id >= 0 and p_visible and _tracker.find(p_selected_id) != null:
		wanted = p_selected_id
	var step: float = 1.0 if p_reduced else p_delta / FADE_SECONDS
	if wanted >= 0:
		if wanted != _shown_id:
			_shown_id = wanted
			_intensity = 0.0
		_intensity = minf(_intensity + step, 1.0)
	else:
		_intensity = maxf(_intensity - step, 0.0)
		if _intensity <= 0.0:
			_shown_id = -1
	var creature: Object = _tracker.find(_shown_id) if _shown_id >= 0 else null
	if creature == null:
		_marks.place(_slot, Vector3(0.0, -1000.0, 0.0), 0.0)
		return
	var breath: float = 1.0 if p_reduced else 0.86 + 0.14 * sin(_clock * BREATH_RATE)
	_marks.place(_slot, Anchors.creature_point(_view, creature), _intensity * breath)
