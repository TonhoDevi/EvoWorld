extends CanvasLayer

signal closed
signal focus_requested(creature_id: int)
signal nickname_requested(branch_id: int, nickname: String)
signal objectives_toggled(active: bool)
signal compared(branch_id: int)
signal restart_requested
signal restore_requested
signal photo_requested(creature_id: int)
signal comparison_toggled(active: bool)

const UI = preload("res://src/ui/evolution/evolution_style.gd")
const Banner = preload("res://src/ui/evolution/discovery_banner.gd")
const LineageTree = preload("res://src/ui/evolution/lineage_tree_view.gd")
const Overview = preload("res://src/ui/evolution/species_overview.gd")
const STATES := ["", "root", "candidate", "confirmed", "extinct", "merged"]
const WINDOWS := [0, 100, 500, 2000]

var _backdrop := ColorRect.new()
var _panel := PanelContainer.new()
var _banner := Banner.new()
var _table := LineageTree.new()
var _overview := Overview.new()
var _previous_focus: Control
var _focusable: Array[Control] = []
var _title: Label
var _step_label: Label
var _warning: Label
var _tree_button: Button
var _journal_button: Button
var _filters: HBoxContainer
var _status: OptionButton
var _time: OptionButton
var _biome: OptionButton
var _population: OptionButton
var _record_count: Label
var _locate: Button
var _toggle_objectives: Button
var _progress: ProgressBar
var _progress_text: Label
var _goal_help: Label
var _steps: VBoxContainer
var _step: int
var _branches: Dictionary[int, Dictionary] = {}
var _events: Array = []
var _branch_id: int = -1
var _event_id: int = -1
var _journal: bool = false
var _objectives_active: bool = false
var _settings: Dictionary = {}

func _ready() -> void:
	layer = 135
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_banner)
	_backdrop.name = "EvolutionOverlay"
	_backdrop.color = Color("020d16cb")
	_backdrop.hide()
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.name = "EvolutionPanel"
	_panel.add_theme_stylebox_override("panel", UI.box(UI.INK, UI.LINE, 17))
	_backdrop.add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var content := VBoxContainer.new()
	_panel.add_child(content)
	_build_header(content)
	_build_filters(content)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(columns)
	_build_archive(UI.card(columns, "Archive", 40))
	UI.card(columns, "Details", 37).add_child(_overview)
	_build_objectives(UI.card(columns, "Objectives", 23))
	_warning = UI.label(content, "", "Note", false)
	_warning.add_theme_color_override("font_color", UI.AMBER)
	_overview.focus_requested.connect(focus_requested.emit)
	_overview.photo_requested.connect(photo_requested.emit)
	_overview.nickname_requested.connect(nickname_requested.emit)
	_overview.restart_requested.connect(restart_requested.emit)
	_overview.restore_requested.connect(restore_requested.emit)
	_overview.others_requested.connect(_show_others)
	_overview.comparison_changed.connect(_on_comparison)
	for control: Control in _panel.find_children("*", "Control", true, false):
		if control.focus_mode == Control.FOCUS_ALL:
			_focusable.append(control)
	get_viewport().size_changed.connect(_resize)
	_panel.minimum_size_changed.connect(_resize)
	_resize()
	apply_settings(_settings)

func _resize() -> void:
	var viewport: Vector2 = get_viewport().get_visible_rect().size
	_panel.size = (viewport - Vector2(32, 28)).min(Vector2(1620, 880))
	_panel.position = ((viewport - _panel.size) * 0.5).round()

func _build_header(content: VBoxContainer) -> void:
	var header := HBoxContainer.new()
	content.add_child(header)
	var identity := VBoxContainer.new()
	identity.add_theme_constant_override("separation", 0)
	identity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(identity)
	_step_label = UI.label(identity, "", "Caption", false)
	_title = UI.label(identity, "", "Title", false)
	_tree_button = UI.button(header, "ShowTree", "Árvore", _switch.bind(false))
	_journal_button = UI.button(header, "ShowJournal", "Diário", _switch.bind(true))
	for button: Button in [_tree_button, _journal_button]:
		button.toggle_mode = true
		button.custom_minimum_size.x = 110
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var close := UI.button(header, "Close", "Fechar  ·  Esc", close_view)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER

func _build_filters(content: VBoxContainer) -> void:
	_filters = HBoxContainer.new()
	content.add_child(_filters)
	var states := PackedStringArray(["Todos os estados"])
	for key: String in STATES.slice(1):
		states.append(UI.STATES[key])
	_status = _filter("StatusFilter", "Estado do ramo", states)
	_time = _filter("TimeFilter", "Passo de fundação", [
		"Qualquer data", "Últimos 100 passos", "Últimos 500 passos", "Últimos 2000 passos",
	])
	_biome = _filter("BiomeFilter", "Bioma", ["Todos os biomas"])
	_population = _filter("PopulationFilter", "População atual", [
		"Qualquer população", "Sem vivos", "1 a 6 vivos", "7 ou mais vivos",
	])
	UI.button(_filters, "ClearFilters", "Limpar filtros", _clear_filters)

func _filter(node_name: String, title: String, options: PackedStringArray) -> OptionButton:
	var button := OptionButton.new()
	button.name = node_name
	button.accessibility_name = title
	button.tooltip_text = title
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.fit_to_longest_item = false
	button.clip_text = true
	button.custom_minimum_size.y = 36
	for option: String in options:
		button.add_item(option)
	button.item_selected.connect(_display_records.unbind(1))
	_filters.add_child(button)
	return button

func _build_archive(body: VBoxContainer) -> void:
	_record_count = UI.label(body, "", "Caption")
	body.add_child(_table)
	_table.item_selected.connect(_on_selection)
	_table.item_activated.connect(_activate)
	_locate = UI.button(body, "LocateRecord", "Ver ramo na árvore", _switch.bind(false))
	UI.label(body, "Setas: explorar   ·   Tab: navegar   ·   PgUp/PgDn: rolar", "Note")

func _build_objectives(body: VBoxContainer) -> void:
	UI.label(body, "OBJETIVOS OPCIONAIS", "Caption")
	UI.label(body, "A Primeira Divergência", "Heading")
	_progress = ProgressBar.new()
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 7
	body.add_child(_progress)
	_progress_text = UI.label(body, "", "Data")
	_goal_help = UI.label(body, "Acompanhe a primeira candidata, compare seu ramo e dê um apelido à linhagem confirmada. O desafio não altera as regras do mundo.", "Note")
	var scroll: ScrollContainer = UI.scroll(body)
	scroll.accessibility_name = "Etapas de A Primeira Divergência"
	_steps = VBoxContainer.new()
	_steps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_steps)
	_toggle_objectives = UI.button(body, "ToggleObjectives", "", _toggle_goals)

func apply_settings(values: Dictionary) -> void:
	_settings = values.duplicate()
	if not is_inside_tree():
		return
	var large: bool = _settings.get("large_text", false)
	_backdrop.theme = UI.build(large)
	_banner.configure(_settings, _backdrop.theme)
	_table.configure(large)

func show_banner(event: Dictionary) -> void:
	_banner.enqueue(event)

func reset_banners() -> void:
	_banner.reset()

func is_open() -> bool:
	return _backdrop.visible and is_inside_tree()

func open_view(snapshot: Dictionary) -> void:
	if not is_open():
		_previous_focus = get_viewport().gui_get_focus_owner()
		_banner.set_obscured(true)
		_backdrop.show()
		_journal = false
		_branch_id = -1
		_event_id = -1
		_reset_filters()
	refresh(snapshot)
	_table.grab_focus()

func close_view() -> void:
	if not is_open():
		return
	_backdrop.hide()
	_overview.display({}, "", {})
	_branches.clear()
	_events = []
	_banner.set_obscured(false)
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree() \
			and _previous_focus.get_focus_mode_with_override() != Control.FOCUS_NONE \
			and not (_previous_focus is BaseButton and _previous_focus.disabled):
		_previous_focus.grab_focus()
	_previous_focus = null
	closed.emit()

func refresh(snapshot: Dictionary) -> void:
	if not is_open():
		return
	_step = snapshot.get("step", 0)
	_step_label.text = "EVOWORLD   /   PASSO %d" % _step
	var warnings := PackedStringArray()
	if snapshot.get("ancestry_incomplete", false):
		warnings.append("Ancestralidade incompleta: este mundo não registra todos os pais anteriores.")
	if snapshot.get("capacity_reached", false):
		warnings.append("Árvore cheia: novas candidaturas não serão registradas.")
	_warning.visible = not warnings.is_empty()
	_warning.text = "  ·  ".join(warnings)
	_branches.clear()
	var biomes := PackedStringArray()
	for branch: Dictionary in snapshot.get("branches", []):
		_branches[branch.id] = branch
		if not branch.biome.is_empty() and not biomes.has(branch.biome):
			biomes.append(branch.biome)
	_update_biomes(biomes)
	_events = snapshot.get("journal", [])
	_journal_button.text = "Diário (%d)" % _events.size()
	_objectives_active = snapshot.get("objectives_active", false)
	_display_goals(snapshot.get("objectives", []))
	_display_records()

func _update_biomes(biomes: PackedStringArray) -> void:
	biomes.sort()
	var previous: String = _biome.text if _biome.selected > 0 else ""
	var old := PackedStringArray()
	for index: int in range(1, _biome.item_count):
		old.append(_biome.get_item_text(index))
	if biomes == old:
		return
	_biome.clear()
	_biome.add_item("Todos os biomas")
	for biome: String in biomes:
		_biome.add_item(biome)
	_biome.select(biomes.find(previous) + 1)

func _matches(branch: Dictionary) -> bool:
	if _status.selected > 0 and branch.status != STATES[_status.selected]:
		return false
	if _time.selected > 0 and _step - int(branch.step) >= WINDOWS[_time.selected]:
		return false
	if _biome.selected > 0 and branch.biome != _biome.text:
		return false
	match _population.selected:
		1: return branch.population == 0
		2: return branch.population > 0 and branch.population < 7
		3: return branch.population >= 7
		_: return true

func _display_records() -> void:
	_tree_button.set_pressed_no_signal(not _journal)
	_journal_button.set_pressed_no_signal(_journal)
	_filters.visible = not _journal
	_locate.visible = _journal
	var records: Array
	if _journal:
		_title.text = "Diário de descobertas"
		records = _events.duplicate()
		records.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return a.id > b.id if a.step == b.step else a.step > b.step
		)
		_record_count.text = "EVENTOS  /  MAIS RECENTES PRIMEIRO" if records else "NENHUM EVENTO REGISTRADO"
	else:
		_title.text = "Árvore evolutiva"
		records = _branches.values().filter(_matches)
		_record_count.text = "RAMOS   /   %d DE %d" % [records.size(), _branches.size()]
		if records.is_empty():
			_record_count.text = "SEM RAMOS REGISTRADOS" if _branches.is_empty() else "SEM RESULTADOS  /  REVISE OS FILTROS"
	_select(_table.display(records, _event_id if _journal else _branch_id, _journal))

func _on_selection() -> void:
	if _table.get_selected():
		_select(_table.get_selected().get_metadata(0))

func _select(record: Dictionary) -> void:
	if _journal:
		_event_id = record.get("id", -1)
		_branch_id = record.get("branch_id", -1)
	else:
		_branch_id = record.get("id", -1)
	var branch: Dictionary = _branches.get(_branch_id, {})
	var parent_id: int = branch.get("parent_id", 0)
	var origin: String = "raiz" if parent_id == 0 else "ramo #%d sem registro" % parent_id
	if _branches.has(parent_id):
		origin = _branches[parent_id].code
	_locate.disabled = branch.is_empty()
	_overview.display(branch, origin, record if _journal else {})
	_wire_focus()

func _switch(journal: bool) -> void:
	if _journal and not journal:
		_reset_filters()
	_journal = journal
	_display_records()
	_table.grab_focus()

func _activate() -> void:
	if _journal and not _locate.disabled:
		_switch(false)
	else:
		_overview.focus_card()

func _show_others() -> void:
	_branch_id = -1
	for branch: Dictionary in _branches.values():
		if branch.population > 0:
			_branch_id = branch.id
			break
	_reset_filters()
	_switch(false)

func _reset_filters() -> void:
	for option: OptionButton in [_status, _time, _biome, _population]:
		option.select(0)

func _clear_filters() -> void:
	_reset_filters()
	_display_records()

func _display_goals(goals: Array) -> void:
	var done: int = 0
	while _steps.get_child_count() < goals.size():
		UI.label(_steps, "")
	for index: int in range(_steps.get_child_count()):
		var label: Label = _steps.get_child(index)
		label.visible = index < goals.size()
		if not label.visible:
			continue
		var goal: Dictionary = goals[index]
		if goal.done:
			done += 1
		label.text = "%s  ·  %s" % ["Feito" if goal.done else "%02d" % (index + 1), goal.label]
		label.add_theme_color_override("font_color", UI.TEAL if goal.done else UI.TEXT)
	_progress.max_value = maxi(1, goals.size())
	_progress.value = done
	_goal_help.visible = goals.is_empty()
	_progress.visible = not goals.is_empty()
	_progress_text.visible = _progress.visible
	_progress_text.text = "%d/%d  ·  %s" % [done, goals.size(), "Ativos" if _objectives_active else "Inativos"]
	_toggle_objectives.text = "Desativar objetivos" if _objectives_active else "Ativar objetivos"

func _toggle_goals() -> void:
	objectives_toggled.emit(not _objectives_active)

func _on_comparison(active: bool, branch_id: int) -> void:
	if is_open():
		_wire_focus()
	comparison_toggled.emit(active)
	if active:
		compared.emit(branch_id)

func _wire_focus() -> void:
	var route: Array[Control] = []
	for control: Control in _focusable:
		if control.is_visible_in_tree() and not (control is BaseButton and control.disabled):
			route.append(control)
	for index: int in range(route.size()):
		var control := route[index]
		var previous: NodePath = route[index - 1].get_path()
		var next: NodePath = route[(index + 1) % route.size()].get_path()
		control.focus_previous = previous
		control.focus_next = next
		control.focus_neighbor_top = previous
		control.focus_neighbor_bottom = next
		control.focus_neighbor_left = previous
		control.focus_neighbor_right = next
	if not get_viewport().gui_get_focus_owner():
		_table.grab_focus()
