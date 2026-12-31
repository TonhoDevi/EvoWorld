extends SceneTree

const EvolutionView = preload("res://src/ui/evolution/evolution_view.gd")
const SIZES := [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1707, 720)]

var _passed: int = 0
var _failed: int = 0

func _initialize() -> void:
	await process_frame
	for size: Vector2i in SIZES:
		_check(await _layout(size), "layout completed at %s" % size)
	_check(await _exercise(), "interaction scenario completed")
	print("Evolution UI: %d passed, %d failures" % [_passed, _failed])
	quit(1 if _failed else 0)

func _check(ok: bool, message: String) -> void:
	if ok:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + message)

func _fixture() -> Dictionary:
	var branches: Array[Dictionary] = []
	for id: int in [3, 1, 2, 4, 5]:
		branches.append({
			"id": id, "parent_id": [0, 0, 1, 2, 1, 1][id],
			"founder_id": 100 + id, "representative_id": 200 + id if id < 4 else -1,
			"status": ["", "root", "candidate", "confirmed", "extinct", "merged"][id],
			"code": "L. nova-%02d" % id, "nickname": "Nômades" if id == 3 else "",
			"step": [0, 0, 80, 970, 200, 305][id], "confirmed_step": 990 if id == 3 else -1,
			"population": [0, 990, 2, 8, 0, 0][id], "biome": "Mata" if id == 3 else "Vale",
			"location": "Leste (31, 28)", "distance": 0.2312 if id > 1 else 0.0,
			"traits": "Corpo 1,12  /  Velocidade 0,98  /  Metabolismo 0,65",
			"cause": "Sede" if id == 4 else "", "isolated": id == 3, "intervals": id,
			"efficiency": 0.42, "peer_efficiency": 0.6, "sample": 6 if id == 3 else 0,
			"peers": 9 if id == 3 else 0,
		})
	var journal: Array[Dictionary] = []
	for branch: Dictionary in branches:
		if branch.id == 1:
			continue
		journal.append({
			"id": branch.id + 30, "branch_id": branch.id, "kind": branch.status,
			"step": branch.step + 20, "code": branch.code, "location": "Margem norte",
			"distance": branch.distance, "population": branch.population, "cause": branch.cause,
		})
	var objectives: Array[Dictionary] = []
	for label: String in ["Cruzar 20% de divergência", "Observar descendentes", "Sete sobreviventes",
			"Manter isolamento", "Confirmar uma linhagem", "Comparar com pares", "Nomear o ramo"]:
		objectives.append({"label": label, "done": objectives.size() < 5})
	return {
		"branches": branches, "journal": journal, "objectives": objectives,
		"objectives_active": true, "step": 1000, "ancestry_incomplete": true,
	}

func _viewport(size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = size
	root.add_child(viewport)
	return viewport

func _layout(size: Vector2i) -> bool:
	var viewport: SubViewport = _viewport(size)
	var view := EvolutionView.new()
	viewport.add_child(view)
	var data := _fixture()
	for large: bool in [false, true]:
		view.apply_settings({"large_text": large, "reduce_motion": true, "reduce_flash": true})
		view.show_banner(data.journal[0])
		await process_frame
		await process_frame
		_bounds(view, size, "banner")
		view.open_view(data)
		await process_frame
		await process_frame
		_bounds(view, size, "tree")
		_check(not view._banner.visible, "banner never covers the open panel")
		_check(view._table.size.y > 220 and view._table.size.x > 360, "space for archive at %s" % size)
		_press(view, "Compare")
		await process_frame
		await process_frame
		_bounds(view, size, "comparison")
		_press(view, "ShowJournal")
		await process_frame
		await process_frame
		_bounds(view, size, "journal")
		view.close_view()
	viewport.free()
	return true

func _bounds(view: EvolutionView, size: Vector2i, page: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(size)).grow(1)
	for control: Control in view.find_children("*", "Control", true, false):
		if not control.is_visible_in_tree():
			continue
		var bounds := control.get_global_rect()
		var parent: Node = control.get_parent()
		while parent and not parent is ScrollContainer:
			parent = parent.get_parent()
		if parent:
			var port: Rect2 = parent.get_global_rect().grow(1)
			_check(bounds.position.x >= port.position.x and bounds.end.x <= port.end.x,
				"%s: horizontal overflow %s at %s" % [page, control.get_path(), size])
		else:
			_check(screen.encloses(bounds), "%s: %s outside %s: %s" % [page, control.get_path(), size, bounds])

func _press(view: EvolutionView, node_name: String) -> void:
	var button := view.find_child(node_name, true, false) as Button
	_check(button.is_visible_in_tree() and not button.disabled, "%s available" % node_name)
	button.pressed.emit()

func _filter(button: OptionButton, index: int) -> void:
	button.select(index)
	button.item_selected.emit(index)

func _key(viewport: SubViewport, key: Key) -> void:
	for pressed: bool in [true, false]:
		var input := InputEventKey.new()
		input.keycode = key
		input.pressed = pressed
		viewport.push_input(input)

func _exercise() -> bool:
	var viewport := _viewport(SIZES[0])
	var previous := Button.new()
	viewport.add_child(previous)
	previous.grab_focus()
	var view := EvolutionView.new()
	viewport.add_child(view)
	var data := _fixture()
	var original := data.duplicate(true)
	var commands: Array = []
	view.compared.connect(func(id: int) -> void: commands.append(id))
	view.comparison_toggled.connect(func(active: bool) -> void: commands.append("pause" if active else "resume"))
	view.nickname_requested.connect(func(id: int, value: String) -> void: commands.append([id, value]))
	view.objectives_toggled.connect(func(active: bool) -> void: commands.append(active))
	view.focus_requested.connect(func(id: int) -> void: commands.append("focus:%d" % id))
	view.photo_requested.connect(func(id: int) -> void: commands.append("photo:%d" % id))
	view.restore_requested.connect(func() -> void: commands.append("restore"))
	view.restart_requested.connect(func() -> void: commands.append("restart"))
	view.closed.connect(func() -> void: commands.append("closed"))
	view.refresh(data)
	_check(not view.is_open() and not view._banner.visible, "starts empty and refresh does not open")
	for id: int in range(10):
		var event: Dictionary = data.journal[0].duplicate()
		event.id = id
		view.show_banner(event)
		view.show_banner(event)
	_check(view._banner.visible and view._banner._waiting.size() == 3, "bounded discovery queue")
	_check(view._banner.get_mouse_filter_with_override() == Control.MOUSE_FILTER_IGNORE and previous.has_focus(),
		"banner never captures pointer or focus")
	view._banner._timer.timeout.emit()
	_check(view._banner._current.id == 7, "queue retains recent distinct discoveries in order")
	view.reset_banners()
	_check(not view._banner.visible and view._banner._timer.is_stopped() and view._banner._waiting.is_empty(),
		"changing worlds drops current and pending notifications")
	var fresh_event: Dictionary = data.journal[0].duplicate()
	fresh_event.id = 7
	view.show_banner(fresh_event)
	_check(view._banner.visible, "new world can reuse a previous event id")
	view._banner._timer.timeout.emit()
	view.show_banner(fresh_event)
	_check(not view._banner.visible, "journal replay never duplicates a finished notification")
	fresh_event.id = 8
	view.show_banner(fresh_event)
	view.open_view(data)
	view.reset_banners()
	await process_frame
	await process_frame
	_check(view._table.has_focus() and view._warning.visible, "initial tree focus and migration warning")
	var current := view._table.get_selected()
	_check(current.get_parent().get_metadata(0).id == 2 and current.get_metadata(0).id == 3,
		"parent before child not required in snapshot")
	_key(viewport, KEY_TAB)
	_check(view._overview._scroll.has_focus(), "Tab moves into the branch card")
	_press(view, "Focus")
	_press(view, "Photo")
	_press(view, "ToggleObjectives")
	var edit: LineEdit = view._overview._nickname
	edit.grab_focus()
	edit.text = "  Brisa  "
	view.refresh(data)
	_check(edit.has_focus() and edit.text == "  Brisa  ", "live refresh preserves edits and focus")
	_press(view, "SaveNickname")
	_check(commands == ["focus:203", "photo:203", false, [3, "Brisa"]], "commands target selected branch and representative")
	commands.clear()
	view._overview._compare.grab_focus()
	_key(viewport, KEY_ENTER)
	view.refresh(data)
	_check(commands == ["pause", 3], "comparison notified once, only on demand")
	_check(view._overview._samples.text.contains("n=6") and view._overview._samples.text.contains("n=9")
			and view._overview._difference.text.contains("-0.180"), "signed evidence with both sample counts")
	_check(data == original, "read-only UI")
	var changed: Dictionary = data.duplicate(true)
	changed.branches[0].peers = 0
	view.refresh(changed)
	_check(commands == ["pause", 3, "resume"] and view._overview._compare.disabled,
		"loss of peers dismisses comparison")
	changed.branches[0].sample = 0
	changed.branches[0].peers = 3
	view.refresh(changed)
	_check(view._overview._compare.disabled, "sample also required")
	changed.branches[0].traits = "Observação de campo. ".repeat(90)
	view.refresh(changed)
	await process_frame
	await process_frame
	view._overview.focus_card()
	_key(viewport, KEY_PAGEDOWN)
	_check(view._overview._scroll.scroll_vertical > 0, "long details scroll without a pointer")
	view.refresh(data)
	_filter(view._time, 1)
	_check(view._table.get_root().get_child_count() == 1 and view._branch_id == 3, "time window")
	_filter(view._population, 2)
	_check(view._table.get_selected() == null and not view._overview._actions.visible, "combined filters and empty state")
	_press(view, "ClearFilters")
	_filter(view._biome, 1)
	_check(view._table.get_root().get_child_count() == 1 and view._branch_id == 3, "biome match")
	_press(view, "ClearFilters")
	_filter(view._status, 2)
	commands.clear()
	edit.text_submitted.emit("Outro")
	_check(view._branch_id == 2 and not edit.is_visible_in_tree() and commands.is_empty(), "candidate cannot be named")
	_filter(view._status, 4)
	_check(view._overview._epitaph.text.contains("Sede") and not view._overview._focus.visible,
		"epitaph and no dead representative commands")
	_press(view, "Restore")
	_press(view, "Restart")
	_press(view, "OtherBranches")
	_check(commands == ["restore", "restart"] and view._branch_id != 4, "recovery choices")
	_press(view, "ShowJournal")
	_check(view._event_id == 33 and view._overview._entry.text.contains("Margem norte"), "historical entry, newest first")
	_press(view, "LocateRecord")
	_check(view._branch_id == 3 and not view._journal, "return to recorded branch")
	commands.clear()
	_press(view, "Compare")
	view.close_view()
	view.close_view()
	_check(commands == ["pause", 3, "resume", "closed"] and previous.has_focus() and not view._banner.visible,
		"close releases reading pause, restores focus once and never revives old banner")
	view.open_view({})
	_check(not view._overview._actions.visible and not view._warning.visible and view._goal_help.visible,
		"safe empty snapshot after close")
	view.close_view()
	viewport.free()
	return true
