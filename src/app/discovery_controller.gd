extends Node

const Core = preload("res://src/core/simulation_core.gd")
const World = preload("res://src/3d/world_3d.gd")
const AudioManager = preload("res://src/audio/audio_manager.gd")
const EvolutionView = preload("res://src/ui/evolution/evolution_view.gd")
const Markers = preload("res://src/ui/evolution/intent_marker_layer.gd")
const Objectives = preload("res://src/gameplay/objective_system.gd")

var audio := AudioManager.new()
var view := EvolutionView.new()
var markers := Markers.new()
var objectives := Objectives.new()
var opened: bool = false
var _core: Core
var _cursor: int = 0
var _comparing: bool = false
var _before_comparison: bool = false
var _last_food: float
var _last_water: float
var _last_births: int
var _last_deaths: int
var _snapshot: Dictionary

func _ready() -> void:
	add_child(audio)
	var overlay := CanvasLayer.new()
	overlay.layer = 110
	add_child(overlay)
	overlay.add_child(markers)
	add_child(view)
	view.closed.connect(_closed)
	view.comparison_toggled.connect(_comparison)
	view.compared.connect(_compared)
	view.nickname_requested.connect(_name)
	view.objectives_toggled.connect(_toggle)

func bind_world(core: Core, world: World, camera: Camera3D) -> void:
	if opened:
		view.close_view()
	_core = core
	_snapshot.clear()
	objectives = Objectives.new()
	_cursor = core.creatures.lineages.last_event_id
	_last_food = core.creatures.food_obtained_total
	_last_water = core.creatures.water_obtained_total
	_last_births = core.creatures.birth_count
	_last_deaths = core.creatures.death_count
	markers.bind_world(world, camera)
	view.reset_banners()

func apply_settings(values: Dictionary) -> void:
	markers.options = values
	audio.apply_settings(values)
	view.apply_settings(values)

func set_obscured(obscured: bool) -> void:
	markers.visible = not obscured and not opened
	view.visible = not obscured

func open() -> void:
	opened = true
	markers.hide()
	view.show()
	audio.cue("tree")
	view.open_view(_report())

func _report() -> Dictionary:
	_snapshot = _core.get_lineage_snapshot()
	_snapshot.objectives_active = objectives.active
	_snapshot.objectives = objectives.describe(_snapshot)
	return _snapshot

func _closed() -> void:
	_comparison(false)
	opened = false
	markers.show()

func _comparison(active: bool) -> void:
	if active == _comparing:
		return
	_comparing = active
	if active:
		_before_comparison = _core.is_running()
		_core.set_running(false)
	else:
		_core.set_running(_before_comparison)

func _compared(id: int) -> void:
	objectives.record_comparison(_snapshot, id)
	view.refresh(_report())

func _name(id: int, nickname: String) -> void:
	if _core.creatures.lineages.rename_branch(id, nickname, _core.step_count):
		view.refresh(_report())

func _toggle(value: bool) -> void:
	objectives.active = value
	view.refresh(_report())

func refresh(selected: int) -> void:
	var creatures := _core.creatures
	var history := creatures.lineages
	if _cursor < history.last_event_id:
		for event: Dictionary in history.journal:
			if event.id <= _cursor:
				continue
			_cursor = event.id
			if event.kind in ["candidate", "confirmed", "extinct"]:
				view.show_banner(event)
				audio.cue(event.kind)
				markers.pulse(history.branches[event.branch_id].representative_id)
	if creatures.birth_count > _last_births:
		audio.cue("reproduction")
		audio.cue("birth")
		_last_births = creatures.birth_count
	if creatures.death_count > _last_deaths:
		audio.cue("death")
		_last_deaths = creatures.death_count
	if creatures.food_obtained_total > _last_food:
		audio.cue("feed")
		_last_food = creatures.food_obtained_total
	if creatures.water_obtained_total > _last_water:
		audio.cue("drink")
		_last_water = creatures.water_obtained_total
	audio.set_instability(maxf(float(_last_deaths) / maxi(1, creatures.get_population() + _last_deaths),
		0.65 if _core.day_cycle.weather == DayCycle.Weather.DROUGHT else 0.0))
	if opened:
		if not _comparing and _snapshot.get("step") != _core.step_count:
			view.refresh(_report())
	elif markers.visible:
		markers.observe(creatures.creatures, history.branches, selected)
