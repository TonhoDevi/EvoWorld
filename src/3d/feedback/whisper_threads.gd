extends RefCounted

const WhisperThread = preload("res://src/3d/feedback/whisper_thread.gd")
const GroundRing = preload("res://src/3d/feedback/ground_ring.gd")
const CreatureTracker = preload("res://src/3d/feedback/creature_tracker.gd")
const Anchors = preload("res://src/3d/feedback/feedback_anchors.gd")
const RingPresets = preload("res://src/3d/feedback/ring_presets.gd")

# Mantem um fio de luz por Sussurro ativo. A fonte da verdade e
# `state.active_whispers`: o fio nasce quando o comando aparece, segue a
# criatura quadro a quadro e some quando o comando sai da lista, tenha ele sido
# concluido, interrompido ou expirado, e mesmo em saves restaurados.

const MAX_THREADS: int = 8

var _threads: Array[WhisperThread] = []
var _target_slot: Dictionary = {}
var _marks: GroundRing = null
var _view: Object = null
var _tracker: CreatureTracker = null
var _known: Dictionary = {}
var _outcomes: Dictionary = {}

func configure(p_parent: Node3D, p_marks: GroundRing, p_view: Object, p_tracker: CreatureTracker) -> void:
	_marks = p_marks
	_view = p_view
	_tracker = p_tracker
	if _threads.is_empty():
		for index: int in range(MAX_THREADS):
			var thread := WhisperThread.new()
			thread.name = "WhisperThread%d" % index
			p_parent.add_child(thread)
			_threads.append(thread)

# Chamado pelo evento de resultado, antes de `sync`: define como o fio termina.
func note_outcome(p_command_id: int, p_completed: bool) -> void:
	_outcomes[p_command_id] = p_completed

func active_count() -> int:
	var count: int = 0
	for thread: WhisperThread in _threads:
		if thread.state == WhisperThread.State.GROWING or thread.state == WhisperThread.State.ACTIVE:
			count += 1
	return count

func visible_count() -> int:
	var count: int = 0
	for thread: WhisperThread in _threads:
		if not thread.is_finished():
			count += 1
	return count

func thread_for(p_command_id: int) -> WhisperThread:
	for thread: WhisperThread in _threads:
		if thread.command_id == p_command_id and not thread.is_finished():
			return thread
	return null

func clear() -> void:
	for thread: WhisperThread in _threads:
		thread.state = WhisperThread.State.DONE
		thread.visible = false
	for command_id: Variant in _target_slot.keys():
		_marks.release(int(_target_slot[command_id]))
	_target_slot.clear()
	_known.clear()
	_outcomes.clear()

# `p_first_sync`: comandos ja existentes (save restaurado) aparecem formados.
func sync(p_records: Array, p_delta: float, p_reduced: bool, p_first_sync: bool = false) -> void:
	var present: Dictionary = {}
	for record: Variant in p_records:
		if not record is Dictionary:
			continue
		var command_id: int = int((record as Dictionary).get("command_id", -1))
		present[command_id] = true
		if not _known.has(command_id):
			if thread_for(command_id) == null and _start(record as Dictionary, p_reduced or p_first_sync):
				_known[command_id] = record
		else:
			_known[command_id] = record
	for command_id: Variant in _known.keys():
		if present.has(command_id):
			continue
		_end(int(command_id))
		_known.erase(command_id)
	for thread: WhisperThread in _threads:
		if not thread.is_finished():
			_follow(thread)
			thread.tick(p_delta, p_reduced)

func _start(p_record: Dictionary, p_formed: bool) -> bool:
	var thread: WhisperThread = _free_thread()
	if thread == null:
		return false
	var ends: Array = _endpoints(p_record)
	if ends.is_empty():
		return false
	var command_id: int = int(p_record.get("command_id", -1))
	thread.begin(command_id, ends[0], ends[1], not p_formed)
	_target_slot[command_id] = _marks.spawn_persistent(ends[1], RingPresets.TARGET_MARK)
	return true

func _end(p_command_id: int) -> void:
	var completed: bool = bool(_outcomes.get(p_command_id, false))
	_outcomes.erase(p_command_id)
	var thread: WhisperThread = thread_for(p_command_id)
	if thread != null:
		thread.finish(completed)
	var slot: int = int(_target_slot.get(p_command_id, -1))
	_target_slot.erase(p_command_id)
	if slot < 0:
		return
	var end_point: Vector3 = _mark_position(slot)
	_marks.release(slot)
	if completed:
		_marks.spawn(end_point, RingPresets.TARGET_DONE, false)

func _follow(p_thread: WhisperThread) -> void:
	var record: Variant = _known.get(p_thread.command_id, null)
	if record == null:
		return
	var ends: Array = _endpoints(record as Dictionary)
	if ends.is_empty():
		return
	p_thread.set_endpoints(ends[0], ends[1])
	var slot: int = int(_target_slot.get(p_thread.command_id, -1))
	if slot >= 0:
		_marks.place(slot, ends[1] - Vector3(0.0, Anchors.BODY_LIFT, 0.0), 1.0)

func _mark_position(p_slot: int) -> Vector3:
	return _marks.slot_position(p_slot)

func _free_thread() -> WhisperThread:
	for thread: WhisperThread in _threads:
		if thread.is_finished():
			return thread
	return null

# [inicio, fim] em coordenadas do mundo; vazio se a criatura nao existe mais.
func _endpoints(p_record: Dictionary) -> Array:
	var creature: Object = _tracker.find(int(p_record.get("creature_id", -1)))
	if creature == null:
		return []
	var start: Vector3 = Anchors.body_point(Anchors.creature_point(_view, creature))
	var end_ground: Vector3 = Vector3.ZERO
	var target: Object = null
	if str(p_record.get("target_kind", "")) == "creature":
		target = _tracker.find(int(p_record.get("target_creature_id", -1)))
	if target != null:
		end_ground = Anchors.creature_point(_view, target)
	else:
		var cell: Vector2 = Anchors.cell_center(p_record.get("target_cell", null))
		if cell.x < 0.0:
			return []
		end_ground = Anchors.ground_point(_view, cell)
	return [start, end_ground + Vector3(0.0, Anchors.BODY_LIFT, 0.0)]
