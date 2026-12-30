class_name NeuralLab
extends Control

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const NeuralLabSnapshotScript = preload(
	"res://src/ui/neural_lab/neural_lab_snapshot.gd"
)
const NeuralLabNetworkViewScript = preload(
	"res://src/ui/neural_lab/neural_lab_network_view.gd"
)

signal lab_opened
signal lab_closed
signal step_requested

var _snapshot: Dictionary = {}
var _backdrop: ColorRect = null
var _outer_margin: MarginContainer = null
var _shell: PanelContainer = null
var _identity_label: Label = null
var _summary_label: Label = null
var _utility_choice_label: Label = null
var _utility_scores_label: Label = null
var _utility_commitment_label: Label = null
var _utility_target_label: Label = null
var _network_note_label: Label = null
var _network_filter_label: Label = null
var _network_semantics_label: Label = null
var _network_contribution_label: Label = null
var _network_view: NeuralLabNetworkViewScript = null
var _memory_summary_label: Label = null
var _memory_records_label: Label = null
var _territory_label: Label = null
var _habits_label: Label = null
var _evolution_summary_label: Label = null
var _genotype_label: Label = null
var _phenotype_label: Label = null
var _parent_difference_label: Label = null
var _availability_label: Label = null
var _tab_container: TabContainer = null
var _close_button: Button = null
var _step_button: Button = null
var _show_all_edges: CheckButton = null
var _output_buttons: Array[Button] = []
var _sensor_labels: Array[Label] = []
var _previous_focus: Control = null
var _surrounding_states: Array[Dictionary] = []
var _step_enabled: bool = false

func _ready() -> void:
	name = "NeuralLab"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = _build_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	_build_ui()
	_wire_focus_navigation()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	visible = false

func open_for_creature(
	p_creature: CreatureStateScript,
	p_decision_trace: Dictionary = {},
	p_return_focus: Control = null
) -> void:
	open_snapshot(
		NeuralLabSnapshotScript.from_creature(
			p_creature,
			p_decision_trace
		),
		p_return_focus
	)

func open_snapshot(
	p_snapshot: Dictionary,
	p_return_focus: Control = null
) -> void:
	_set_snapshot(p_snapshot)
	if visible:
		_focus_close_button()
		return
	_previous_focus = (
		p_return_focus
		if p_return_focus != null
		else get_viewport().gui_get_focus_owner()
	)
	_disable_surrounding_screens()
	visible = true
	_focus_close_button.call_deferred()
	lab_opened.emit()

func open_lab(
	p_snapshot: Dictionary,
	p_return_focus: Control = null
) -> void:
	open_snapshot(p_snapshot, p_return_focus)

func close_lab() -> void:
	if not visible:
		return
	visible = false
	_restore_surrounding_screens()
	_restore_focus()
	lab_closed.emit()

func set_snapshot(p_snapshot: Dictionary) -> void:
	_set_snapshot(p_snapshot)

func get_snapshot() -> Dictionary:
	return _snapshot.duplicate(true)

func get_summary_text() -> String:
	return _summary_label.text if _summary_label != null else ""

func is_lab_open() -> bool:
	return visible

func is_pause_requested() -> bool:
	return visible

func is_focus_inside_lab() -> bool:
	var focus: Control = get_viewport().gui_get_focus_owner()
	return focus != null and is_ancestor_of(focus)

func set_step_enabled(p_enabled: bool) -> void:
	_step_enabled = p_enabled
	if _step_button != null:
		_step_button.disabled = not _step_enabled
		_step_button.text = (
			"Step one simulation tick"
			if _step_enabled
			else "Step unavailable — parent opt-in required"
		)
	_wire_focus_navigation()

func select_output(p_output_index: int) -> void:
	if _network_view == null:
		return
	var selected: int = clampi(p_output_index, 0, 3)
	_network_view.select_output(selected)
	_update_output_selection(selected)
	_update_contribution_panel()

func cycle_focus(p_backward: bool = false) -> void:
	var focusable: Array[Control] = _focusable_controls()
	if focusable.is_empty():
		return
	var current: Control = get_viewport().gui_get_focus_owner()
	var current_index: int = focusable.find(current)
	if current_index < 0:
		focusable[0].grab_focus()
		return
	var direction: int = -1 if p_backward else 1
	var next_index: int = posmod(
		current_index + direction,
		focusable.size()
	)
	focusable[next_index].grab_focus()

func get_visible_text() -> String:
	var lines: Array[String] = []
	for node in find_children("*", "Label", true, false):
		var label: Label = node as Label
		if label.is_visible_in_tree():
			lines.append(label.text)
	for node in find_children("*", "Button", true, false):
		var button: Button = node as Button
		if button.is_visible_in_tree():
			lines.append(button.text)
	return "\n".join(lines)

func _input(p_event: InputEvent) -> void:
	if not visible:
		return
	if (
		p_event.is_action_pressed("ui_cancel")
		or (
			p_event is InputEventKey
			and (p_event as InputEventKey).pressed
			and (p_event as InputEventKey).keycode == KEY_ESCAPE
		)
	):
		get_viewport().set_input_as_handled()
		close_lab()
		return
	if p_event is InputEventKey:
		var key: InputEventKey = p_event as InputEventKey
		if key.pressed and key.keycode == KEY_TAB:
			get_viewport().set_input_as_handled()
			cycle_focus(key.shift_pressed)

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "NeuralLabBackdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.002, 0.012, 0.018, 0.96)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_outer_margin = MarginContainer.new()
	_outer_margin.name = "NeuralLabOuterMargin"
	_outer_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_outer_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_outer_margin.add_theme_constant_override("margin_left", 20)
	_outer_margin.add_theme_constant_override("margin_top", 18)
	_outer_margin.add_theme_constant_override("margin_right", 20)
	_outer_margin.add_theme_constant_override("margin_bottom", 18)
	add_child(_outer_margin)

	_shell = PanelContainer.new()
	_shell.name = "NeuralLabShell"
	_shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shell.mouse_filter = Control.MOUSE_FILTER_STOP
	_outer_margin.add_child(_shell)

	var shell_margin := MarginContainer.new()
	shell_margin.name = "NeuralLabShellMargin"
	shell_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shell_margin.add_theme_constant_override("margin_left", 18)
	shell_margin.add_theme_constant_override("margin_top", 14)
	shell_margin.add_theme_constant_override("margin_right", 18)
	shell_margin.add_theme_constant_override("margin_bottom", 14)
	_shell.add_child(shell_margin)

	var column := VBoxContainer.new()
	column.name = "NeuralLabColumn"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 9)
	shell_margin.add_child(column)

	_build_header(column)
	_build_summary(column)

	_tab_container = TabContainer.new()
	_tab_container.name = "NeuralLabTabs"
	_tab_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tab_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tab_container.tab_focus_mode = Control.FOCUS_NONE
	column.add_child(_tab_container)

	_build_now_tab()
	_build_memory_tab()
	_build_evolution_tab()
	_set_snapshot(NeuralLabSnapshotScript.empty())

func _build_header(p_parent: Container) -> void:
	var row := HBoxContainer.new()
	row.name = "NeuralLabHeader"
	row.custom_minimum_size = Vector2(0.0, 46.0)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	p_parent.add_child(row)

	var title_column := VBoxContainer.new()
	title_column.name = "NeuralLabTitleColumn"
	title_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_column)

	var title := Label.new()
	title.name = "NeuralLabTitle"
	title.text = "NEURAL LAB"
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override(
		"font_color",
		Color(0.59, 0.98, 0.86, 1.0)
	)
	title_column.add_child(title)

	_identity_label = Label.new()
	_identity_label.name = "NeuralLabIdentity"
	_identity_label.text = "No creature snapshot · paused observation"
	_identity_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_identity_label.add_theme_color_override(
		"font_color",
		Color(0.63, 0.79, 0.78, 1.0)
	)
	_identity_label.add_theme_font_size_override("font_size", 13)
	title_column.add_child(_identity_label)

	var paused := Label.new()
	paused.name = "NeuralLabPauseRequest"
	paused.text = "PAUSED · OBSERVABILITY ONLY"
	paused.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	paused.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	paused.custom_minimum_size = Vector2(220.0, 34.0)
	paused.add_theme_color_override(
		"font_color",
		Color(1.0, 0.82, 0.30, 1.0)
	)
	paused.add_theme_font_size_override("font_size", 13)
	row.add_child(paused)

	_step_button = Button.new()
	_step_button.name = "StepButton"
	_step_button.custom_minimum_size = Vector2(230.0, 36.0)
	_step_button.focus_mode = Control.FOCUS_ALL
	_step_button.pressed.connect(_on_step_pressed)
	_step_button.disabled = true
	_step_button.text = "Step unavailable — parent opt-in required"
	row.add_child(_step_button)

	_close_button = Button.new()
	_close_button.name = "CloseNeuralLabButton"
	_close_button.text = "Close  Esc"
	_close_button.custom_minimum_size = Vector2(112.0, 36.0)
	_close_button.focus_mode = Control.FOCUS_ALL
	_close_button.pressed.connect(close_lab)
	row.add_child(_close_button)

func _build_summary(p_parent: Container) -> void:
	var card := PanelContainer.new()
	card.name = "NeuralLabSummaryCard"
	card.custom_minimum_size = Vector2(0.0, 50.0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p_parent.add_child(card)

	var margin := MarginContainer.new()
	margin.name = "NeuralLabSummaryMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 13)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 13)
	margin.add_theme_constant_override("margin_bottom", 8)
	card.add_child(margin)

	_summary_label = Label.new()
	_summary_label.name = "NeuralLabSummary"
	_summary_label.text = ""
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_summary_label.add_theme_color_override(
		"font_color",
		Color(0.93, 0.98, 0.96, 1.0)
	)
	_summary_label.add_theme_font_size_override("font_size", 15)
	margin.add_child(_summary_label)

func _build_now_tab() -> void:
	var page := _make_tab_page("WHAT IS IT THINKING NOW?")
	var row := HBoxContainer.new()
	row.name = "NeuralLabNowColumns"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)

	var utility_scroll := _build_scroll_card(
		row,
		"UtilityAiPanel",
		"UTILITY AI CHOOSES THE GOAL",
		1.0,
		280.0
	)
	var utility_column: VBoxContainer = utility_scroll.get_node(
		"ScrollContent"
	) as VBoxContainer

	_utility_choice_label = _make_section_text(
		utility_column,
		"UtilityChoiceLabel",
		"Utility AI is the top-level chooser. The neural network does not choose the goal."
	)
	_utility_scores_label = _make_section_text(
		utility_column,
		"UtilityTopScores",
		""
	)
	_utility_commitment_label = _make_section_text(
		utility_column,
		"UtilityCommitment",
		""
	)
	_utility_target_label = _make_section_text(
		utility_column,
		"UtilityTargetPath",
		""
	)

	var network_card := PanelContainer.new()
	network_card.name = "NeuralNetworkPanel"
	network_card.mouse_filter = Control.MOUSE_FILTER_STOP
	network_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	network_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	network_card.size_flags_stretch_ratio = 2.25
	network_card.custom_minimum_size.x = 520.0
	row.add_child(network_card)

	var network_margin := MarginContainer.new()
	network_margin.name = "NeuralNetworkPanelMargin"
	network_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	network_margin.add_theme_constant_override("margin_left", 10)
	network_margin.add_theme_constant_override("margin_top", 8)
	network_margin.add_theme_constant_override("margin_right", 10)
	network_margin.add_theme_constant_override("margin_bottom", 8)
	network_card.add_child(network_margin)

	var network_column := VBoxContainer.new()
	network_column.name = "NeuralNetworkColumn"
	network_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	network_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	network_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	network_column.add_theme_constant_override("separation", 6)
	network_margin.add_child(network_column)

	_network_note_label = Label.new()
	_network_note_label.name = "NeuralNetworkRole"
	_network_note_label.text = (
		"NEURAL NETWORK: movement modulation only; not the Utility AI chooser."
	)
	_network_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_network_note_label.add_theme_font_size_override("font_size", 15)
	_network_note_label.add_theme_color_override(
		"font_color",
		Color(0.98, 0.83, 0.34, 1.0)
	)
	network_column.add_child(_network_note_label)

	var output_row := HBoxContainer.new()
	output_row.name = "NeuralOutputSelector"
	output_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	output_row.custom_minimum_size.y = 36.0
	output_row.add_theme_constant_override("separation", 5)
	network_column.add_child(output_row)

	var output_prompt := Label.new()
	output_prompt.text = "Inspect output"
	output_prompt.custom_minimum_size.x = 90.0
	output_prompt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	output_row.add_child(output_prompt)
	for output_index in range(4):
		var button := Button.new()
		button.name = "InspectOutput" + str(output_index) + "Button"
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_ALL
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(
			_on_output_selected.bind(output_index)
		)
		_output_buttons.append(button)
		output_row.add_child(button)

	_show_all_edges = CheckButton.new()
	_show_all_edges.name = "ShowAllEdgesToggle"
	_show_all_edges.text = "All edges"
	_show_all_edges.focus_mode = Control.FOCUS_ALL
	_show_all_edges.toggled.connect(_on_show_all_edges_toggled)
	output_row.add_child(_show_all_edges)

	var network_row := HBoxContainer.new()
	network_row.name = "NeuralNetworkRow"
	network_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	network_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	network_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	network_row.add_theme_constant_override("separation", 8)
	network_column.add_child(network_row)

	_network_view = NeuralLabNetworkViewScript.new()
	_network_view.size_flags_stretch_ratio = 1.45
	network_row.add_child(_network_view)

	var inspector_scroll := ScrollContainer.new()
	inspector_scroll.name = "NetworkInspectorScroll"
	inspector_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector_scroll.size_flags_stretch_ratio = 0.95
	inspector_scroll.custom_minimum_size.x = 230.0
	inspector_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	network_row.add_child(inspector_scroll)

	var inspector := VBoxContainer.new()
	inspector.name = "NetworkInspectorContent"
	inspector.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inspector.add_theme_constant_override("separation", 8)
	inspector_scroll.add_child(inspector)

	_network_filter_label = _make_section_text(
		inspector,
		"NetworkFilterDescription",
		""
	)
	_network_semantics_label = _make_section_text(
		inspector,
		"NeuralOutputSemantics",
		""
	)
	_network_contribution_label = Label.new()
	_network_contribution_label.name = "NetworkContributionDetails"
	_network_contribution_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_network_contribution_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_network_contribution_label.add_theme_font_size_override("font_size", 12)
	_network_contribution_label.text = ""
	inspector.add_child(_network_contribution_label)

	var sensor_header := Label.new()
	sensor_header.name = "SensorDefinitionsHeader"
	sensor_header.text = "16 NORMALIZED SENSORS · CURRENT ORDER"
	sensor_header.add_theme_color_override(
		"font_color",
		Color(0.58, 0.96, 0.84, 1.0)
	)
	inspector.add_child(sensor_header)
	for sensor_index in range(16):
		var sensor := Label.new()
		sensor.name = "Sensor%02dLabel" % sensor_index
		sensor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		sensor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sensor.add_theme_font_size_override("font_size", 11)
		_sensor_labels.append(sensor)
		inspector.add_child(sensor)

func _build_memory_tab() -> void:
	var page := _make_tab_page("WHAT DID IT LEARN IN LIFE?")
	var row := HBoxContainer.new()
	row.name = "MemoryColumns"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)

	var left := _build_scroll_card(
		row,
		"LifetimeMemoryPanel",
		"LIFETIME MEMORY · OUTCOMES, NOT GENETICS",
		1.0,
		320.0
	)
	var left_column: VBoxContainer = left.get_node("ScrollContent") as VBoxContainer
	_memory_summary_label = _make_section_text(
		left_column,
		"MemorySummary",
		""
	)
	_memory_records_label = _make_section_text(
		left_column,
		"MemoryRecords",
		""
	)

	var right := _build_scroll_card(
		row,
		"TerritoryHabitsPanel",
		"FAMILIAR PLACES, TERRITORY & RECENT HABITS",
		1.0,
		320.0
	)
	var right_column: VBoxContainer = right.get_node(
		"ScrollContent"
	) as VBoxContainer
	_territory_label = _make_section_text(
		right_column,
		"TerritorySummary",
		""
	)
	_habits_label = _make_section_text(
		right_column,
		"RecentHabits",
		""
	)
	var scope := _make_section_text(
		right_column,
		"MemoryEvolutionSeparation",
		"Lifetime memory changes from observed successes/failures. "
		+ "It is not the same as inherited neural evolution."
	)
	scope.add_theme_color_override(
		"font_color",
		Color(0.98, 0.83, 0.34, 1.0)
	)

func _build_evolution_tab() -> void:
	var page := _make_tab_page("WHAT IS INHERITED / EVOLVED?")
	var row := HBoxContainer.new()
	row.name = "EvolutionColumns"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	page.add_child(row)

	var left := _build_scroll_card(
		row,
		"GenotypePanel",
		"GENOTYPE, PHENOTYPE & NEURAL INHERITANCE",
		1.0,
		320.0
	)
	var left_column: VBoxContainer = left.get_node("ScrollContent") as VBoxContainer
	_evolution_summary_label = _make_section_text(
		left_column,
		"EvolutionSummary",
		""
	)
	_genotype_label = _make_section_text(
		left_column,
		"GenotypeTraits",
		""
	)
	_phenotype_label = _make_section_text(
		left_column,
		"PhenotypeTraits",
		""
	)

	var right := _build_scroll_card(
		row,
		"LineagePanel",
		"PARENTS, DIFFERENCES & UNIMPLEMENTED FIELDS",
		1.0,
		320.0
	)
	var right_column: VBoxContainer = right.get_node("ScrollContent") as VBoxContainer
	_parent_difference_label = _make_section_text(
		right_column,
		"ParentDifferences",
		""
	)
	_availability_label = _make_section_text(
		right_column,
		"EvolutionAvailability",
		""
	)
	var distinction := _make_section_text(
		right_column,
		"EvolutionMemorySeparation",
		"Inherited weights can change across generations. "
		+ "This lab does not turn life memory into neural weight updates."
	)
	distinction.add_theme_color_override(
		"font_color",
		Color(0.98, 0.83, 0.34, 1.0)
	)

func _make_tab_page(p_title: String) -> MarginContainer:
	var page := MarginContainer.new()
	page.name = p_title.capitalize().replace(" ", "")
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("margin_left", 8)
	page.add_theme_constant_override("margin_top", 10)
	page.add_theme_constant_override("margin_right", 8)
	page.add_theme_constant_override("margin_bottom", 8)
	_tab_container.add_child(page)
	_tab_container.set_tab_title(_tab_container.get_child_count() - 1, p_title)
	return page

func _build_scroll_card(
	p_parent: Container,
	p_name: String,
	p_heading: String,
	p_stretch_ratio: float,
	p_minimum_width: float
) -> ScrollContainer:
	var card := PanelContainer.new()
	card.name = p_name
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.size_flags_stretch_ratio = p_stretch_ratio
	card.custom_minimum_size.x = p_minimum_width
	p_parent.add_child(card)

	var scroll := ScrollContainer.new()
	scroll.name = p_name + "Scroll"
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0.0, 120.0)
	card.add_child(scroll)

	var column := VBoxContainer.new()
	column.name = "ScrollContent"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	scroll.add_child(column)

	var heading := Label.new()
	heading.name = p_name + "Heading"
	heading.text = p_heading
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_color_override(
		"font_color",
		Color(0.59, 0.98, 0.86, 1.0)
	)
	heading.add_theme_font_size_override("font_size", 15)
	column.add_child(heading)
	return scroll

func _make_section_text(
	p_parent: Container,
	p_name: String,
	p_text: String
) -> Label:
	var label := Label.new()
	label.name = p_name
	label.text = p_text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 13)
	p_parent.add_child(label)
	return label

func _set_snapshot(p_snapshot: Dictionary) -> void:
	_snapshot = NeuralLabSnapshotScript.normalize(p_snapshot)
	_refresh_text()

func _refresh_text() -> void:
	if _summary_label == null:
		return
	var identity: Dictionary = _snapshot.get("identity", {}) as Dictionary
	_identity_label.text = _identity_text(identity)
	_summary_label.text = str(_snapshot.get("summary", ""))
	_refresh_utility()
	_refresh_network()
	_refresh_memory()
	_refresh_evolution()

func _refresh_utility() -> void:
	var decision: Dictionary = _snapshot.get("decision", {}) as Dictionary
	var goal: Dictionary = decision.get("goal", {}) as Dictionary
	var action: Dictionary = decision.get("action", {}) as Dictionary
	var score: Dictionary = decision.get("selected_score", {}) as Dictionary
	var reason: Dictionary = decision.get("selection_reason", {}) as Dictionary
	var decision_reason: Dictionary = decision.get(
		"decision_reason",
		{}
	) as Dictionary
	_utility_choice_label.text = (
		"CURRENT CHOICE\n"
		+ "Goal: " + _named_entry_text(goal)
		+ "\nAction: " + _named_entry_text(action)
		+ "\nScore: " + _numeric_entry_text(score, 2)
		+ "\nSelection: " + _named_entry_text(reason)
		+ "\nReason: " + _named_entry_text(decision_reason)
		+ "\n\nUtility AI is the top-level goal/action chooser. "
		+ "The neural network is not the top-level chooser."
	)

	var scores: Array = decision.get("top_scores", []) as Array
	var score_lines: Array[String] = ["TOP 3 UTILITY SCORES"]
	if scores.is_empty():
		score_lines.append("no observation — no Utility AI trace was supplied")
	else:
		for index in range(mini(scores.size(), 3)):
			var item: Dictionary = scores[index] as Dictionary
			score_lines.append(
				"%d. %s  %s  (%s)%s" % [
					index + 1,
					str(item.get("name", "unknown")).to_upper(),
					NeuralLabSnapshotScript.format_number(
						item.get("score", null),
						2
					),
					str(item.get("reason", "no observation")),
					"  SELECTED" if bool(item.get("selected", false)) else "",
				]
			)
	_utility_scores_label.text = "\n".join(score_lines)

	var hysteresis: Dictionary = decision.get("hysteresis", {}) as Dictionary
	var commitment: Dictionary = decision.get("commitment", {}) as Dictionary
	_utility_commitment_label.text = (
		"HYSTERESIS & COMMITMENT\n"
		+ "Hysteresis: " + _hysteresis_text(hysteresis)
		+ "\nCommitment: " + _commitment_text(commitment)
	)

	var target: Dictionary = decision.get("target", {}) as Dictionary
	var path: Dictionary = decision.get("path", {}) as Dictionary
	_utility_target_label.text = (
		"TARGET, PATH & OBSTACLE SOURCE\n"
		+ "Target: " + _target_text(target)
		+ "\nTarget reason: " + _available_field_text(target, "reason")
		+ "\nPath status: " + _available_field_text(path, "status")
		+ "\nPath/memory reason: " + _available_field_text(path, "reason")
		+ "\nObstacle source: " + _available_field_text(
			path,
			"obstacle_source"
		)
	)

func _refresh_network() -> void:
	_network_view.set_snapshot(_snapshot)
	_show_all_edges.button_pressed = _network_view.show_all_edges
	_update_output_selection(_network_view.selected_output_index)
	_network_filter_label.text = (
		"EDGE FILTER\n"
		+ _network_view.get_filter_description()
		+ "\nAll 16 sensor nodes, 6 hidden nodes and 4 output nodes remain visible."
	)

	var network: Dictionary = _snapshot.get("network", {}) as Dictionary
	var outputs: Array = network.get("outputs", []) as Array
	var lines: Array[String] = [
		"4 OUTPUTS & LIVE-MECHANIC STATUS",
	]
	for output_index in range(mini(outputs.size(), 4)):
		var output: Dictionary = outputs[output_index] as Dictionary
		var value_text: String = _entry_value_text(output, 3)
		lines.append(
			"O%d %s = %s [%s] — %s" % [
				output_index,
				str(output.get("label", "output")),
				value_text,
				str(output.get("range_text", "")),
				str(output.get(
					"mechanics_status",
					NeuralLabSnapshotScript.NO_OBSERVATION
				)),
			]
		)
		var short_labels: Array[String] = [
			"Move X",
			"Move Y",
			"Rest",
			"Social",
		]
		_output_buttons[output_index].text = (
			"O" + str(output_index) + " " + short_labels[output_index]
		)
	_network_semantics_label.text = "\n".join(lines)

	var sensors: Array = _snapshot.get("sensors", []) as Array
	for sensor_index in range(mini(sensors.size(), _sensor_labels.size())):
		var sensor: Dictionary = sensors[sensor_index] as Dictionary
		_sensor_labels[sensor_index].text = (
			"%02d  %s = %s [%s]\n%s" % [
				sensor_index,
				str(sensor.get("label", "sensor")),
				_entry_value_text(sensor, 3),
				str(sensor.get("range_text", "")),
				str(sensor.get("description", "")),
			]
		)
	_update_contribution_panel()

func _refresh_memory() -> void:
	var memory: Dictionary = _snapshot.get("memory", {}) as Dictionary
	if not bool(memory.get("observation_available", false)):
		_memory_summary_label.text = (
			"LIFETIME MEMORY\n"
			+ "no observation — no creature snapshot was supplied\n"
			+ "Lifetime memory is observation and outcome evidence, not genetic learning."
		)
		_memory_records_label.text = "Memory records: no observation"
		_territory_label.text = (
			"FAMILIAR PLACES & TERRITORY\n"
			+ "Familiar places: no observation\n"
			+ "Territory: no observation"
		)
		_habits_label.text = (
			"RECENT HABITS\n"
			+ "not yet implemented / no observation"
		)
		return

	_memory_summary_label.text = (
		"LIFETIME MEMORY\n"
		+ "Active records: " + str(int(memory.get("active_count", 0)))
		+ "\nAverage confidence: " + NeuralLabSnapshotScript.format_number(
			memory.get("average_confidence", null),
			2
		)
		+ "\nAverage usefulness: " + NeuralLabSnapshotScript.format_number(
			memory.get("average_usefulness", null),
			2
		)
		+ "\nObserved outcomes: " + str(int(memory.get("successes", 0)))
		+ " successes / " + str(int(memory.get("failures", 0))) + " failures"
		+ "\n\n"
		+ str(memory.get(
			"learning_scope",
			"Lifetime outcomes; not genetic learning."
		))
	)

	var records: Array = memory.get("records", []) as Array
	var record_lines: Array[String] = ["MEMORY RECORDS"]
	if records.is_empty():
		record_lines.append("no active memory records")
	else:
		for record_raw: Variant in records:
			var record: Dictionary = record_raw as Dictionary
			record_lines.append(
				(
					"#%d %s at %s  confidence %s  usefulness %s  "
					+ "success %d / failure %d"
				) % [
					int(record.get("id", 0)),
					str(record.get("kind", "unknown")).to_upper(),
					_position_text(record.get("position", null)),
					NeuralLabSnapshotScript.format_number(
						record.get("confidence", null),
						2
					),
					NeuralLabSnapshotScript.format_number(
						record.get("usefulness", null),
						2
					),
					int(record.get("successes", 0)),
					int(record.get("failures", 0)),
				]
			)
	_memory_records_label.text = "\n".join(record_lines)

	var familiar_lines: Array[String] = ["FAMILIAR PLACES"]
	var familiar: Array = memory.get("familiar_places", []) as Array
	if familiar.is_empty():
		familiar_lines.append(
			str(memory.get("familiar_places_status", "no observation"))
		)
	else:
		for place_raw: Variant in familiar:
			var place: Dictionary = place_raw as Dictionary
			familiar_lines.append(
				"- %s at %s  familiarity %s" % [
					str(place.get("label", "familiar place")),
					_position_text(place.get("position", null)),
					NeuralLabSnapshotScript.format_number(
						place.get("familiarity", null),
						2
					),
				]
			)
	var territory: Dictionary = memory.get("territory", {}) as Dictionary
	familiar_lines.append("")
	familiar_lines.append("TERRITORY")
	familiar_lines.append(_territory_text(territory))
	_territory_label.text = "\n".join(familiar_lines)

	var habits: Array = memory.get("recent_habits", []) as Array
	if habits.is_empty():
		_habits_label.text = (
			"RECENT HABITS\n"
			+ str(memory.get("recent_habits_status", "not yet implemented"))
			+ " / no observation"
		)
	else:
		_habits_label.text = "RECENT HABITS\n" + "\n".join(
			habits.map(func(value: Variant) -> String: return "- " + str(value))
		)

func _refresh_evolution() -> void:
	var evolution: Dictionary = _snapshot.get("evolution", {}) as Dictionary
	if not bool(evolution.get("observation_available", false)):
		_evolution_summary_label.text = (
			"INHERITED / EVOLVED\nno observation — no genome was supplied"
		)
		_genotype_label.text = "Genotype tendencies: no observation"
		_phenotype_label.text = "Phenotype tendencies: no observation"
		_parent_difference_label.text = (
			"Parents / generation differences: no observation"
		)
		_availability_label.text = (
			"Personality traits: not yet implemented\n"
			+ "Swim capacity: not yet implemented"
		)
		return

	_evolution_summary_label.text = (
		"INHERITED / EVOLVED\n"
		+ "Generation: " + str(evolution.get("generation", "no observation"))
		+ "\n" + str(evolution.get("learning_scope", ""))
		+ "\nInherited network parameters: 96 input weights + 24 output weights "
		+ "(and biases) are inspectable in the NOW tab."
		+ "\nCurrent hidden/output activations are runtime state, not inherited memory."
	)
	_genotype_label.text = _traits_text(
		"GENOTYPE TENDENCIES",
		evolution.get("genotype_traits", [])
	)
	_phenotype_label.text = _traits_text(
		"PHENOTYPE TENDENCIES",
		evolution.get("phenotype_traits", [])
	)

	var parent_lines: Array[String] = ["PARENTS & GENERATION DIFFERENCES"]
	var parents: Dictionary = evolution.get("parents", {}) as Dictionary
	if not bool(parents.get("observation_available", false)):
		parent_lines.append(str(parents.get("status", "no observation")))
	else:
		for parent_raw: Variant in parents.get("items", []) as Array:
			var parent: Dictionary = parent_raw as Dictionary
			parent_lines.append(
				"Parent ID %s · generation %s" % [
					str(parent.get("id", "no observation")),
					NeuralLabSnapshotScript.format_number(
						parent.get("generation", null),
						0
					),
				]
			)
		var differences: Array = evolution.get(
			"parent_differences",
			[]
		) as Array
		for difference_raw: Variant in differences:
			var difference: Dictionary = difference_raw as Dictionary
			parent_lines.append(
				"%s vs parent %s: %s -> %s (delta %s)" % [
					str(difference.get("label", "trait")),
					str(difference.get("parent_id", "?")),
					NeuralLabSnapshotScript.format_number(
						difference.get("parent_value", null),
						3
					),
					NeuralLabSnapshotScript.format_number(
						difference.get("current_value", null),
						3
					),
					NeuralLabSnapshotScript.format_number(
						difference.get("difference", null),
						3
					),
				]
			)
		for weight_raw: Variant in evolution.get(
			"network_weight_differences",
			[]
		) as Array:
			var weight: Dictionary = weight_raw as Dictionary
			parent_lines.append(
				"%s vs parent %s: %d/%d changed; mean |delta| %s" % [
					str(weight.get("label", "weights")),
					str(weight.get("parent_id", "?")),
					int(weight.get("changed_count", 0)),
					int(weight.get("count", 0)),
					NeuralLabSnapshotScript.format_number(
						weight.get("mean_absolute_difference", null),
						4
					),
				]
			)
	_parent_difference_label.text = "\n".join(parent_lines)

	var personality: Dictionary = evolution.get("personality", {}) as Dictionary
	var swim: Dictionary = evolution.get("swim_capacity", {}) as Dictionary
	var availability_lines: Array[String] = [
		"AVAILABLE / UNIMPLEMENTED FIELDS",
		"Personality traits: " + (
			_trait_array_inline(personality.get("traits", []))
			if bool(personality.get("observation_available", false))
			else str(personality.get("status", "not yet implemented"))
		),
		"Swim capacity: " + (
			NeuralLabSnapshotScript.format_number(swim.get("value", null), 2)
			if bool(swim.get("observation_available", false))
			else str(swim.get("status", "not yet implemented"))
		),
	]
	_availability_label.text = "\n".join(availability_lines)

func _update_output_selection(p_selected: int) -> void:
	for index in range(_output_buttons.size()):
		_output_buttons[index].button_pressed = index == p_selected

func _update_contribution_panel() -> void:
	if _network_contribution_label != null and _network_view != null:
		_network_contribution_label.text = (
			_network_view.get_contribution_text()
		)

func _wire_focus_navigation() -> void:
	var focusable: Array[Control] = _focusable_controls()
	for index in range(focusable.size()):
		var control: Control = focusable[index]
		var previous: NodePath = focusable[posmod(
			index - 1,
			focusable.size()
		)].get_path()
		var next: NodePath = focusable[posmod(
			index + 1,
			focusable.size()
		)].get_path()
		control.focus_neighbor_left = previous
		control.focus_neighbor_right = next
		control.focus_neighbor_top = previous
		control.focus_neighbor_bottom = next
		control.focus_next = next
		control.focus_previous = previous

func _focusable_controls() -> Array[Control]:
	var result: Array[Control] = []
	if _close_button != null:
		result.append(_close_button)
	for button: Button in _output_buttons:
		result.append(button)
	if _show_all_edges != null:
		result.append(_show_all_edges)
	if _step_button != null and _step_enabled:
		result.append(_step_button)
	return result

func _focus_close_button() -> void:
	if is_instance_valid(_close_button) and visible:
		_close_button.grab_focus()

func _restore_focus() -> void:
	var target: Control = _previous_focus
	_previous_focus = null
	if (
		is_instance_valid(target)
		and target.is_visible_in_tree()
		and target.get_focus_mode_with_override() != Control.FOCUS_NONE
		and not (target is BaseButton and (target as BaseButton).disabled)
	):
		target.grab_focus()

func _disable_surrounding_screens() -> void:
	_restore_surrounding_screens()
	var parent: Node = get_parent()
	if parent == null:
		return
	for child: Node in parent.get_children():
		if child == self or not child is Control:
			continue
		var control: Control = child as Control
		_surrounding_states.append({
			"control": control,
			"focus_behavior": control.focus_behavior_recursive,
			"mouse_behavior": control.mouse_behavior_recursive,
		})
		control.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
		control.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED

func _restore_surrounding_screens() -> void:
	for state: Dictionary in _surrounding_states:
		var control: Control = state.get("control", null) as Control
		if not is_instance_valid(control):
			continue
		control.focus_behavior_recursive = state.get(
			"focus_behavior",
			Control.FOCUS_BEHAVIOR_INHERITED
		)
		control.mouse_behavior_recursive = state.get(
			"mouse_behavior",
			Control.MOUSE_BEHAVIOR_INHERITED
		)
	_surrounding_states.clear()

func _on_output_selected(p_output_index: int) -> void:
	select_output(p_output_index)

func _on_show_all_edges_toggled(p_enabled: bool) -> void:
	_network_view.set_show_all_edges(p_enabled)
	_network_filter_label.text = (
		"EDGE FILTER\n"
		+ _network_view.get_filter_description()
		+ "\nAll 16 sensor nodes, 6 hidden nodes and 4 output nodes remain visible."
	)
	_update_contribution_panel()

func _on_step_pressed() -> void:
	if visible and _step_enabled:
		step_requested.emit()

func _apply_responsive_layout() -> void:
	if _outer_margin == null:
		return
	var viewport_size: Vector2 = get_viewport_rect().size
	var vertical_margin: int = 14 if viewport_size.y <= 720.0 else 20
	var horizontal_margin: int = 16
	if viewport_size.x >= 1920.0:
		horizontal_margin = 28
	_outer_margin.add_theme_constant_override(
		"margin_left",
		horizontal_margin
	)
	_outer_margin.add_theme_constant_override(
		"margin_right",
		horizontal_margin
	)
	_outer_margin.add_theme_constant_override(
		"margin_top",
		vertical_margin
	)
	_outer_margin.add_theme_constant_override(
		"margin_bottom",
		vertical_margin
	)

func _build_theme() -> Theme:
	var theme := Theme.new()
	var display_font: Font = load("res://assets/fonts/SpaceGrotesk.ttf") as Font
	if display_font != null:
		theme.default_font = display_font
	theme.default_font_size = 15
	theme.set_color(
		"font_color",
		"Label",
		Color(0.81, 0.91, 0.90, 1.0)
	)

	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.018, 0.052, 0.064, 0.99)
	panel.border_color = Color(0.22, 0.49, 0.50, 0.95)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(9)
	panel.content_margin_left = 6.0
	panel.content_margin_top = 5.0
	panel.content_margin_right = 6.0
	panel.content_margin_bottom = 5.0
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_stylebox(
		"panel",
		"TabContainer",
		panel.duplicate() as StyleBoxFlat
	)
	theme.set_stylebox(
		"panel",
		"NeuralLabNetworkView",
		panel.duplicate() as StyleBoxFlat
	)

	var button_normal := StyleBoxFlat.new()
	button_normal.bg_color = Color(0.035, 0.105, 0.125, 0.99)
	button_normal.border_color = Color(0.25, 0.49, 0.50, 0.98)
	button_normal.set_border_width_all(1)
	button_normal.set_corner_radius_all(7)
	button_normal.content_margin_left = 10.0
	button_normal.content_margin_right = 10.0
	theme.set_stylebox("normal", "Button", button_normal)
	theme.set_stylebox("normal", "CheckButton", button_normal)
	theme.set_color("font_color", "Button", Color(0.89, 0.96, 0.94, 1.0))
	theme.set_color(
		"font_hover_color",
		"Button",
		Color(1.0, 0.86, 0.42, 1.0)
	)
	theme.set_color(
		"font_pressed_color",
		"Button",
		Color(0.015, 0.065, 0.070, 1.0)
	)
	theme.set_color(
		"font_disabled_color",
		"Button",
		Color(0.45, 0.55, 0.55, 1.0)
	)

	var button_hover := button_normal.duplicate() as StyleBoxFlat
	button_hover.bg_color = Color(0.065, 0.18, 0.19, 1.0)
	button_hover.border_color = Color(0.55, 0.90, 0.81, 1.0)
	theme.set_stylebox("hover", "Button", button_hover)

	var button_pressed := button_normal.duplicate() as StyleBoxFlat
	button_pressed.bg_color = Color(0.49, 0.88, 0.76, 1.0)
	button_pressed.border_color = Color(0.74, 1.0, 0.92, 1.0)
	theme.set_stylebox("pressed", "Button", button_pressed)
	theme.set_stylebox("pressed", "CheckButton", button_pressed)

	var button_focus := button_hover.duplicate() as StyleBoxFlat
	button_focus.border_color = Color(1.0, 0.82, 0.26, 1.0)
	button_focus.set_border_width_all(3)
	theme.set_stylebox("focus", "Button", button_focus)
	theme.set_stylebox("focus", "CheckButton", button_focus)

	var scroll_panel := panel.duplicate() as StyleBoxFlat
	scroll_panel.bg_color = Color(0.010, 0.031, 0.040, 0.86)
	theme.set_stylebox("panel", "ScrollContainer", scroll_panel)
	return theme

func _identity_text(p_identity: Dictionary) -> String:
	if not bool(p_identity.get("available", false)):
		return "No creature snapshot · paused observation"
	return (
		"Creature " + str(p_identity.get("id", "?"))
		+ " · generation " + str(p_identity.get("generation", "?"))
		+ " · position " + _position_text(p_identity.get("position", null))
		+ " · " + ("alive" if bool(p_identity.get("alive", false)) else "dead")
		+ " · snapshot is read-only"
	)

func _traits_text(p_title: String, p_raw: Variant) -> String:
	var traits: Array = p_raw as Array if p_raw is Array else []
	if traits.is_empty():
		return p_title + "\nno observation"
	var lines: Array[String] = [p_title]
	for trait_raw: Variant in traits:
		var trait_entry: Dictionary = trait_raw as Dictionary
		lines.append(
			"- %s: %s" % [
				str(trait_entry.get(
					"label",
					trait_entry.get("id", "trait")
				)),
				_entry_value_text(trait_entry, 3),
			]
		)
	return "\n".join(lines)

func _trait_array_inline(p_raw: Variant) -> String:
	var traits: Array = p_raw as Array if p_raw is Array else []
	if traits.is_empty():
		return "no observation"
	var parts: Array[String] = []
	for item_raw: Variant in traits:
		if item_raw is Dictionary:
			var item: Dictionary = item_raw as Dictionary
			parts.append(
				str(item.get("label", item.get("id", "trait")))
				+ " " + _entry_value_text(item, 2)
			)
		else:
			parts.append(str(item_raw))
	return ", ".join(parts)

func _hysteresis_text(p_hysteresis: Dictionary) -> String:
	if not bool(p_hysteresis.get("observation_available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	var active: Variant = p_hysteresis.get("active", null)
	var active_text: String = (
		"active"
		if active is bool and bool(active)
		else "inactive"
	)
	return (
		active_text
		+ " · bonus "
		+ NeuralLabSnapshotScript.format_number(
			p_hysteresis.get("bonus", null),
			2
		)
	)

func _commitment_text(p_commitment: Dictionary) -> String:
	if not bool(p_commitment.get("observation_available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	return (
		(
			"active"
			if bool(p_commitment.get("active", false))
			else "inactive"
		)
		+ " · goal "
		+ NeuralLabSnapshotScript.format_number(
			p_commitment.get("goal_remaining", null),
			2
		) + "s · action "
		+ NeuralLabSnapshotScript.format_number(
			p_commitment.get("action_remaining", null),
			2
		) + "s"
	)

func _target_text(p_target: Dictionary) -> String:
	if not bool(p_target.get("observation_available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	if not bool(p_target.get("active", false)):
		return "none (no active target)"
	return (
		str(p_target.get("label", "target"))
		+ " at " + _position_text(p_target.get("position", null))
		+ " · source " + str(p_target.get(
			"source",
			NeuralLabSnapshotScript.NO_OBSERVATION
		))
		+ (
			" · memory #" + str(p_target.get("memory_id"))
			if p_target.get("memory_id", null) != null
			else ""
		)
	)

func _territory_text(p_territory: Dictionary) -> String:
	if not bool(p_territory.get("observation_available", false)):
		return str(p_territory.get("status", "no observation"))
	return (
		"anchor " + _position_text(p_territory.get("anchor", null))
		+ " · radius " + NeuralLabSnapshotScript.format_number(
			p_territory.get("radius", null),
			2
		)
		+ " · confidence " + NeuralLabSnapshotScript.format_number(
			p_territory.get("confidence", null),
			2
		)
		+ " · claim " + NeuralLabSnapshotScript.format_number(
			p_territory.get("claim_strength", null),
			2
		)
		+ " · familiarity " + NeuralLabSnapshotScript.format_number(
			p_territory.get("familiarity", null),
			2
		)
	)

func _named_entry_text(p_entry: Dictionary) -> String:
	if not bool(p_entry.get("available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	return str(p_entry.get("name", NeuralLabSnapshotScript.NO_OBSERVATION))

func _numeric_entry_text(
	p_entry: Dictionary,
	p_decimals: int
) -> String:
	if not bool(p_entry.get("available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	return NeuralLabSnapshotScript.format_number(
		p_entry.get("value", null),
		p_decimals
	)

func _available_field_text(
	p_data: Dictionary,
	p_field: String
) -> String:
	if not bool(p_data.get("observation_available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	var value: String = str(
		p_data.get(p_field, NeuralLabSnapshotScript.NO_OBSERVATION)
	).strip_edges()
	return (
		value
		if not value.is_empty() and value != NeuralLabSnapshotScript.NO_OBSERVATION
		else NeuralLabSnapshotScript.NO_OBSERVATION
	)

func _entry_value_text(
	p_entry: Dictionary,
	p_decimals: int
) -> String:
	return (
		NeuralLabSnapshotScript.format_number(
			p_entry.get("value", null),
			p_decimals
		)
		if bool(p_entry.get("available", false))
		else NeuralLabSnapshotScript.NO_OBSERVATION
	)

func _position_text(p_raw: Variant) -> String:
	if not p_raw is Array:
		return NeuralLabSnapshotScript.NO_OBSERVATION
	var coordinates: Array = p_raw as Array
	if (
		coordinates.size() != 2
		or not (
			(coordinates[0] is int or coordinates[0] is float)
			and (coordinates[1] is int or coordinates[1] is float)
		)
	):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	return "(%s, %s)" % [
		NeuralLabSnapshotScript.format_number(coordinates[0], 2),
		NeuralLabSnapshotScript.format_number(coordinates[1], 2),
	]
