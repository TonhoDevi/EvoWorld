class_name EvoWorldHUD
extends CanvasLayer

const EvoWorldMetricsViewScript = preload("res://src/ui/metrics_view.gd")
const EvoWorldStartupWorldSetupScript = preload("res://src/ui/startup_world_setup.gd")
const NeuralLabScript = preload("res://src/ui/neural_lab/neural_lab.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

signal pause_requested
signal speed_changed(time_scale: float)
signal tool_changed(tool_name: String)
signal world_setup_requested(seed: int, population: int, width: int, height: int, preset: String)
signal setup_cancelled
signal world_setup_opened
signal world_setup_closed
signal neural_lab_requested
signal neural_lab_opened
signal neural_lab_closed
signal evolution_requested
signal menu_requested
signal intervention_requested(operation: String)
signal world_edit_requested
signal world_edit_apply_requested
signal world_edit_cancel_requested

var _root: Control = null
var _main_ui: Control = null
var _top_bar: PanelContainer = null
var _left_panel: Control = null
var _right_panel: Control = null
var _metrics_panel: PanelContainer = null
var _inspector_panel: Control = null
var _lineage_panel: Control = null
var _brain_panel: PanelContainer = null
var _status_label: Label = null
var _inspector_badge: Label = null
var _inspector_label: Label = null
var _lineage_label: Label = null
var _metrics_label: Label = null
var _metric_population_label: Label = null
var _metric_births_label: Label = null
var _metric_deaths_label: Label = null
var _metric_food_label: Label = null
var _display_font: FontFile = null
var _mono_font: FontFile = null
var _metrics_view: EvoWorldMetricsViewScript = null
var _startup_setup: EvoWorldStartupWorldSetupScript = null
var _neural_lab: NeuralLabScript = null
var _neural_lab_button: Button = null
var _brain_summary_label: Label = null
var _pause_button: Button = null
var _setup_button: Button = null
var _speed_buttons: Dictionary[String, Button] = {}
var _tool_buttons: Dictionary[String, Button] = {}
var _running: bool = true
var _active_tool: String = "Select"
var _main_ui_tween: Tween = null
var _compact_mode: bool = false
var reduce_motion: bool = false
var open_setup_on_ready: bool = true
var _tree_button: Button
var _world_edit_button: Button = null
var _world_edit_apply_button: Button = null
var _world_edit_cancel_button: Button = null
var _world_edit_pending_label: Label = null
var _interventions_button: MenuButton = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 120

	_display_font = load("res://assets/fonts/SpaceGrotesk.ttf") as FontFile
	_mono_font = load("res://assets/fonts/JetBrainsMono.ttf") as FontFile

	_build_ui()
	_wire_main_focus_navigation()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	if open_setup_on_ready:
		show_world_setup()

func _build_ui() -> void:
	_root = Control.new()
	_root.name = "EvoWorldHUDRoot"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	var theme := Theme.new()
	if _display_font != null:
		theme.default_font = _display_font
	theme.default_font_size = 15
	_root.theme = theme

	_main_ui = Control.new()
	_main_ui.name = "MainUI"
	_main_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_main_ui)

	_build_top_bar()
	_build_left_panel()
	_build_right_panel()
	_build_metrics_panel()

	_startup_setup = EvoWorldStartupWorldSetupScript.new()
	_startup_setup.name = "StartupWorldSetup"
	_startup_setup.world_setup_requested.connect(_on_world_setup_requested)
	_startup_setup.setup_cancelled.connect(_on_setup_cancelled)
	_root.add_child(_startup_setup)

func _build_top_bar() -> void:
	_top_bar = PanelContainer.new()
	_top_bar.name = "TopBar"
	_top_bar.mouse_filter = Control.MOUSE_FILTER_STOP
	_top_bar.add_theme_stylebox_override("panel", _panel_style())
	_main_ui.add_child(_top_bar)

	var margin := MarginContainer.new()
	margin.name = "TopBarMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_bottom", 8)
	_top_bar.add_child(margin)

	var row := HBoxContainer.new()
	row.name = "TopBarRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 7)
	margin.add_child(row)

	var title_box := VBoxContainer.new()
	title_box.name = "WorldIdentity"
	title_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_box.custom_minimum_size = Vector2(112.0, 0.0)
	title_box.add_theme_constant_override("separation", 0)
	row.add_child(title_box)

	var title := Label.new()
	title.name = "WorldTitle"
	title.text = "EVOWORLD"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(0.59, 0.98, 0.86, 1.0))
	title_box.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "WorldSubtitle"
	subtitle.text = "EVOLUTION LAB"
	subtitle.add_theme_font_size_override("font_size", 10)
	subtitle.add_theme_color_override("font_color", Color(0.61, 0.75, 0.75, 1.0))
	title_box.add_child(subtitle)

	_status_label = Label.new()
	_status_label.name = "StatusLabel"
	_status_label.text = "PAUSED  |  1.00x\nPOP 0  STEP 0"
	_status_label.add_theme_font_override("font", _mono_font)
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color(0.94, 0.99, 0.98, 1.0))
	_status_label.custom_minimum_size = Vector2(184.0, 0.0)
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_status_label)

	var time_box := VBoxContainer.new()
	time_box.name = "TimeControls"
	time_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_box.add_theme_constant_override("separation", 2)
	time_box.custom_minimum_size = Vector2(246.0, 0.0)
	row.add_child(time_box)

	var time_label := Label.new()
	time_label.text = "TIME"
	time_label.add_theme_font_size_override("font_size", 10)
	time_label.add_theme_color_override("font_color", Color(0.62, 0.76, 0.76, 1.0))
	time_box.add_child(time_label)

	var time_row := HBoxContainer.new()
	time_row.name = "TimeControlRow"
	time_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	time_row.add_theme_constant_override("separation", 5)
	time_box.add_child(time_row)

	_pause_button = Button.new()
	_pause_button.name = "PauseButton"
	_pause_button.text = "Pause"
	_pause_button.focus_mode = Control.FOCUS_ALL
	_pause_button.custom_minimum_size = Vector2(64.0, 36.0)
	_style_button(_pause_button)
	_pause_button.pressed.connect(_on_pause_pressed)
	time_row.add_child(_pause_button)

	for speed: float in [0.25, 1.0, 4.0]:
		var speed_button := Button.new()
		speed_button.name = "Speed" + str(speed) + "xButton"
		speed_button.text = str(speed) + "x"
		speed_button.toggle_mode = true
		speed_button.focus_mode = Control.FOCUS_ALL
		speed_button.custom_minimum_size = Vector2(50.0, 36.0)
		_style_button(speed_button)
		speed_button.pressed.connect(_on_speed_pressed.bind(speed))
		time_row.add_child(speed_button)
		_speed_buttons[str(speed)] = speed_button
	_set_speed_selection(1.0)

	var tools_box := VBoxContainer.new()
	tools_box.name = "ToolsPanel"
	tools_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tools_box.add_theme_constant_override("separation", 2)
	tools_box.custom_minimum_size = Vector2(368.0, 0.0)
	row.add_child(tools_box)

	var actions_row := HBoxContainer.new()
	actions_row.name = "ToolActionRow"
	actions_row.add_theme_constant_override("separation", 5)
	tools_box.add_child(actions_row)
	_interventions_button = MenuButton.new()
	_interventions_button.name = "Interventions"
	_interventions_button.text = "INTERVENÇÕES   +"
	_interventions_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_interventions_button.add_theme_font_size_override("font_size", 11)
	_interventions_button.add_theme_color_override("font_color", Color(0.62, 0.95, 0.84))
	var popup := _interventions_button.get_popup()
	popup.add_item("Chuva global · 30 s", 0)
	popup.add_item("Seca global · 30 s", 1)
	popup.add_item("Realocar seleção · clique no destino", 2)
	popup.id_pressed.connect(func(index: int) -> void:
		intervention_requested.emit(["rain", "drought", "relocate"][index])
	)
	actions_row.add_child(_interventions_button)

	var editor_row := HBoxContainer.new()
	editor_row.name = "WorldEditControls"
	editor_row.add_theme_constant_override("separation", 5)
	actions_row.add_child(editor_row)
	_world_edit_button = Button.new()
	_world_edit_button.name = "WorldEditButton"
	_world_edit_button.text = "EDITAR MUNDO"
	_world_edit_button.custom_minimum_size = Vector2(110.0, 32.0)
	_style_button(_world_edit_button)
	_world_edit_button.pressed.connect(world_edit_requested.emit)
	editor_row.add_child(_world_edit_button)
	_world_edit_pending_label = Label.new()
	_world_edit_pending_label.name = "WorldEditPendingLabel"
	_world_edit_pending_label.custom_minimum_size = Vector2(86.0, 0.0)
	_world_edit_pending_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_world_edit_pending_label.add_theme_color_override("font_color", Color(0.62, 0.95, 0.84))
	_world_edit_pending_label.hide()
	editor_row.add_child(_world_edit_pending_label)
	_world_edit_apply_button = Button.new()
	_world_edit_apply_button.name = "WorldEditApplyButton"
	_world_edit_apply_button.text = "Aplicar"
	_style_button(_world_edit_apply_button)
	_world_edit_apply_button.pressed.connect(world_edit_apply_requested.emit)
	_world_edit_apply_button.hide()
	editor_row.add_child(_world_edit_apply_button)
	_world_edit_cancel_button = Button.new()
	_world_edit_cancel_button.name = "WorldEditCancelButton"
	_world_edit_cancel_button.text = "Cancelar"
	_style_button(_world_edit_cancel_button)
	_world_edit_cancel_button.pressed.connect(world_edit_cancel_requested.emit)
	_world_edit_cancel_button.hide()
	editor_row.add_child(_world_edit_cancel_button)

	var tools_row := HBoxContainer.new()
	tools_row.name = "ToolControlRow"
	tools_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tools_row.add_theme_constant_override("separation", 5)
	tools_box.add_child(tools_row)

	for tool_name: String in [
		"Select",
		"Water",
		"Food",
		"Raise",
		"Lower",
		"Flatten",
	]:
		var tool_button := Button.new()
		tool_button.name = tool_name + "ToolButton"
		tool_button.text = tool_name
		tool_button.toggle_mode = true
		tool_button.focus_mode = Control.FOCUS_ALL
		tool_button.custom_minimum_size = Vector2(56.0, 36.0)
		_style_button(tool_button)
		tool_button.pressed.connect(_on_tool_pressed.bind(tool_name))
		tools_row.add_child(tool_button)
		_tool_buttons[tool_name] = tool_button
	_set_tool_selection("Select")

	_tree_button = Button.new()
	_tree_button.name = "EvolutionButton"
	_tree_button.text = "Árvore"
	_tree_button.tooltip_text = "Evolução, diário e objetivos opcionais (T)"
	_tree_button.custom_minimum_size = Vector2(62.0, 36.0)
	_style_button(_tree_button)
	_tree_button.pressed.connect(evolution_requested.emit)
	row.add_child(_tree_button)

	_setup_button = Button.new()
	_setup_button.name = "WorldSetupButton"
	_setup_button.text = "Menu"
	_setup_button.focus_mode = Control.FOCUS_ALL
	_setup_button.custom_minimum_size = Vector2(82.0, 36.0)
	_style_button(_setup_button)
	_setup_button.pressed.connect(menu_requested.emit)
	row.add_child(_setup_button)

func _build_left_panel() -> void:
	_left_panel = Control.new()
	_left_panel.name = "LeftPanel"
	_left_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_main_ui.add_child(_left_panel)

	var background := PanelContainer.new()
	background.name = "LeftPanelBackground"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", _panel_style())
	_left_panel.add_child(background)

	_inspector_panel = _build_detail_panel(
		"InspectorPanel",
		"INSPECTOR",
		"AWAITING",
		"No creature selected\n\nChoose Select, then click a creature in the world."
	)
	_left_panel.add_child(_inspector_panel)
	_inspector_badge = _inspector_panel.get_node("InspectorMargin/InspectorColumn/InspectorHeader/InspectorBadge") as Label
	_inspector_label = _inspector_panel.get_node("InspectorMargin/InspectorColumn/InspectorLabel") as Label

	_lineage_panel = _build_detail_panel(
		"LineagePanel",
		"LINEAGE",
		"GENETIC RECORD",
		"Select a creature to inspect lineage depth."
	)
	_left_panel.add_child(_lineage_panel)
	_lineage_label = _lineage_panel.get_node("LineageMargin/LineageColumn/LineageLabel") as Label

func _build_detail_panel(
	p_panel_name: String,
	p_title: String,
	p_badge_text: String,
	p_body_text: String
) -> Control:
	var panel := Control.new()
	panel.name = p_panel_name
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background := PanelContainer.new()
	background.name = p_panel_name + "Background"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", _inner_panel_style())
	panel.add_child(background)

	var detail_name: String = p_panel_name.trim_suffix("Panel")
	var margin := MarginContainer.new()
	margin.name = detail_name + "Margin"
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 11)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_right", 11)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var column := VBoxContainer.new()
	column.name = detail_name + "Column"
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	var header := HBoxContainer.new()
	header.name = detail_name + "Header"
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(header)

	var title := Label.new()
	title.name = detail_name + "Title"
	title.text = p_title
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.59, 0.98, 0.86, 1.0))
	header.add_child(title)

	var badge := Label.new()
	badge.name = detail_name + "Badge"
	badge.text = p_badge_text
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	badge.add_theme_font_size_override("font_size", 10)
	badge.add_theme_color_override(
		"font_color",
		Color(0.98, 0.78, 0.31, 1.0) if detail_name == "Inspector" else Color(0.61, 0.75, 0.75, 1.0)
	)
	header.add_child(badge)

	var rule := ColorRect.new()
	rule.name = detail_name + "Rule"
	rule.custom_minimum_size = Vector2(0.0, 1.0)
	rule.color = Color(0.29, 0.58, 0.56, 0.46)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(rule)

	var body := Label.new()
	body.name = detail_name + "Label"
	body.text = p_body_text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_font_override("font", _mono_font)
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", Color(0.90, 0.96, 0.95, 1.0))
	body.add_theme_constant_override("line_spacing", 3)
	column.add_child(body)
	return panel

func _build_right_panel() -> void:
	_right_panel = Control.new()
	_right_panel.name = "RightPanel"
	_right_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_main_ui.add_child(_right_panel)

	var background := PanelContainer.new()
	background.name = "RightPanelBackground"
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_theme_stylebox_override("panel", _panel_style())
	_right_panel.add_child(background)

	_brain_panel = PanelContainer.new()
	_brain_panel.name = "BrainPanel"
	_brain_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_brain_panel.add_theme_stylebox_override("panel", _inner_panel_style())
	_right_panel.add_child(_brain_panel)

	var brain_margin := MarginContainer.new()
	brain_margin.name = "BrainMargin"
	brain_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brain_margin.add_theme_constant_override("margin_left", 11)
	brain_margin.add_theme_constant_override("margin_top", 10)
	brain_margin.add_theme_constant_override("margin_right", 11)
	brain_margin.add_theme_constant_override("margin_bottom", 10)
	_brain_panel.add_child(brain_margin)

	var brain_column := VBoxContainer.new()
	brain_column.name = "BrainColumn"
	brain_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brain_column.add_theme_constant_override("separation", 8)
	brain_margin.add_child(brain_column)

	var brain_header := HBoxContainer.new()
	brain_header.name = "BrainHeader"
	brain_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	brain_column.add_child(brain_header)

	var brain_title := Label.new()
	brain_title.name = "BrainTitle"
	brain_title.text = "NEURAL OBSERVATORY"
	brain_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brain_title.add_theme_font_size_override("font_size", 14)
	brain_title.add_theme_color_override("font_color", Color(0.59, 0.98, 0.86, 1.0))
	brain_header.add_child(brain_title)

	var brain_status := Label.new()
	brain_status.name = "BrainStatus"
	brain_status.text = "ON DEMAND"
	brain_status.add_theme_font_size_override("font_size", 10)
	brain_status.add_theme_color_override("font_color", Color(0.98, 0.78, 0.31, 1.0))
	brain_header.add_child(brain_status)

	var brain_subtitle := Label.new()
	brain_subtitle.name = "BrainSubtitle"
	brain_subtitle.text = "Utility AI · memória · evolução"
	brain_subtitle.add_theme_font_size_override("font_size", 11)
	brain_subtitle.add_theme_color_override("font_color", Color(0.64, 0.78, 0.78, 1.0))
	brain_column.add_child(brain_subtitle)

	_brain_summary_label = Label.new()
	_brain_summary_label.name = "NeuralLabLauncherSummary"
	_brain_summary_label.text = (
		"Select an animal to inspect its live goal, route, memory and inherited traits."
	)
	_brain_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_brain_summary_label.custom_minimum_size = Vector2(220.0, 58.0)
	_brain_summary_label.size_flags_vertical = Control.SIZE_FILL
	_brain_summary_label.clip_text = true
	_brain_summary_label.add_theme_color_override(
		"font_color",
		Color(0.74, 0.84, 0.83, 1.0)
	)
	brain_column.add_child(_brain_summary_label)

	_neural_lab_button = Button.new()
	_neural_lab_button.name = "OpenNeuralLabButton"
	_neural_lab_button.text = "Open Neural Lab"
	_neural_lab_button.disabled = true
	_neural_lab_button.focus_mode = Control.FOCUS_ALL
	_neural_lab_button.custom_minimum_size = Vector2(0.0, 38.0)
	_style_button(_neural_lab_button)
	_neural_lab_button.pressed.connect(_on_neural_lab_requested)
	brain_column.add_child(_neural_lab_button)

func _build_metrics_panel() -> void:
	_metrics_panel = PanelContainer.new()
	_metrics_panel.name = "MetricsPanel"
	_metrics_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_metrics_panel.add_theme_stylebox_override("panel", _panel_style())
	_main_ui.add_child(_metrics_panel)

	var margin := MarginContainer.new()
	margin.name = "MetricsMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 11)
	margin.add_theme_constant_override("margin_top", 9)
	margin.add_theme_constant_override("margin_right", 11)
	margin.add_theme_constant_override("margin_bottom", 9)
	_metrics_panel.add_child(margin)

	var body := HBoxContainer.new()
	body.name = "MetricsBody"
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_constant_override("separation", 12)
	margin.add_child(body)

	var overview := VBoxContainer.new()
	overview.name = "MetricsOverview"
	overview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overview.custom_minimum_size = Vector2(270.0, 0.0)
	overview.add_theme_constant_override("separation", 5)
	body.add_child(overview)

	var metrics_header := HBoxContainer.new()
	metrics_header.name = "MetricsHeader"
	metrics_header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overview.add_child(metrics_header)

	var metrics_title := Label.new()
	metrics_title.name = "MetricsTitle"
	metrics_title.text = "LIVE METRICS"
	metrics_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	metrics_title.add_theme_font_size_override("font_size", 13)
	metrics_title.add_theme_color_override("font_color", Color(0.59, 0.98, 0.86, 1.0))
	metrics_header.add_child(metrics_title)

	_metrics_label = Label.new()
	_metrics_label.name = "MetricsEnvironment"
	_metrics_label.text = "22.0 C  /  RAIN 1.0"
	_metrics_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_metrics_label.add_theme_font_override("font", _mono_font)
	_metrics_label.add_theme_font_size_override("font_size", 10)
	_metrics_label.add_theme_color_override("font_color", Color(0.65, 0.79, 0.79, 1.0))
	metrics_header.add_child(_metrics_label)

	var cards := GridContainer.new()
	cards.name = "MetricCards"
	cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cards.columns = 2
	cards.add_theme_constant_override("h_separation", 6)
	cards.add_theme_constant_override("v_separation", 6)
	overview.add_child(cards)

	_metric_population_label = _add_metric_card(
		cards,
		"Population",
		"0",
		Color(0.59, 0.98, 0.86, 1.0)
	)
	_metric_births_label = _add_metric_card(
		cards,
		"Births",
		"0",
		Color(0.62, 0.94, 0.74, 1.0)
	)
	_metric_deaths_label = _add_metric_card(
		cards,
		"Deaths",
		"0",
		Color(1.0, 0.48, 0.56, 1.0)
	)
	_metric_food_label = _add_metric_card(
		cards,
		"Food / step",
		"0.000",
		Color(1.0, 0.79, 0.35, 1.0)
	)

	var chart_column := VBoxContainer.new()
	chart_column.name = "MetricsChartColumn"
	chart_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chart_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart_column.add_theme_constant_override("separation", 3)
	body.add_child(chart_column)

	var chart_title := Label.new()
	chart_title.name = "MetricsChartTitle"
	chart_title.text = "LAST 60 SNAPSHOTS"
	chart_title.add_theme_font_size_override("font_size", 10)
	chart_title.add_theme_color_override("font_color", Color(0.62, 0.76, 0.76, 1.0))
	chart_column.add_child(chart_title)

	_metrics_view = EvoWorldMetricsViewScript.new()
	_metrics_view.name = "MetricsSparkline"
	_metrics_view.custom_minimum_size = Vector2(270.0, 90.0)
	_metrics_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_metrics_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chart_column.add_child(_metrics_view)

func _add_metric_card(
	p_parent: Container,
	p_caption: String,
	p_value: String,
	p_color: Color
) -> Label:
	var card := PanelContainer.new()
	card.name = p_caption.replace(" ", "") + "MetricCard"
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _metric_card_style())
	p_parent.add_child(card)

	var margin := MarginContainer.new()
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_top", 4)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_bottom", 4)
	card.add_child(margin)

	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	margin.add_child(row)

	var caption := Label.new()
	caption.text = p_caption.to_upper()
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.add_theme_font_size_override("font_size", 9)
	caption.add_theme_color_override("font_color", Color(0.64, 0.77, 0.77, 1.0))
	row.add_child(caption)

	var value := Label.new()
	value.text = p_value
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	value.add_theme_font_override("font", _mono_font)
	value.add_theme_font_size_override("font_size", 15)
	value.add_theme_color_override("font_color", p_color)
	row.add_child(value)
	return value

func _apply_responsive_layout() -> void:
	if _root == null:
		return

	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var width: float = viewport_size.x
	var height: float = viewport_size.y
	var edge: float = 14.0
	var left_width: float = 280.0
	var right_width: float = 300.0
	if width >= 2200.0:
		edge = 20.0
		left_width = 340.0
		right_width = 380.0
	elif width >= 1500.0:
		edge = 16.0
		left_width = 310.0
		right_width = 350.0

	var top_height: float = 68.0
	_top_bar.position = Vector2(edge, edge)
	_top_bar.size = Vector2(maxf(width - edge * 2.0, 0.0), top_height)

	var panel_top: float = edge + top_height + 10.0
	var metrics_height: float = 148.0
	var metrics_width: float = clampf(
		width - left_width - right_width - edge * 6.0,
		600.0,
		840.0
	)
	metrics_width = minf(metrics_width, maxf(width - edge * 2.0, 0.0))
	_metrics_panel.position = Vector2(
		(width - metrics_width) * 0.5,
		height - metrics_height - edge
	)
	_metrics_panel.size = Vector2(metrics_width, metrics_height)

	var left_bottom: float = _metrics_panel.position.y - 18.0
	var left_height: float = clampf(left_bottom - panel_top, 390.0, 520.0)
	_left_panel.position = Vector2(edge, panel_top)
	_left_panel.size = Vector2(left_width, left_height)
	_left_panel.custom_minimum_size = Vector2(left_width, left_height)

	var inspector_height: float = clampf(
		left_height * 0.66,
		248.0,
		maxf(left_height - 142.0, 248.0)
	)
	var lineage_height: float = maxf(left_height - inspector_height - 24.0, 126.0)
	_inspector_panel.position = Vector2(8.0, 8.0)
	_inspector_panel.size = Vector2(left_width - 16.0, inspector_height)
	_lineage_panel.position = Vector2(8.0, 16.0 + inspector_height)
	_lineage_panel.size = Vector2(left_width - 16.0, lineage_height)

	var right_height: float = clampf(height * 0.28, 190.0, 260.0)
	_right_panel.position = Vector2(maxf(width - right_width - edge, 0.0), panel_top)
	_right_panel.size = Vector2(right_width, right_height)
	_right_panel.custom_minimum_size = Vector2(right_width, right_height)
	_brain_panel.position = Vector2(8.0, 8.0)
	_brain_panel.size = Vector2(right_width - 16.0, right_height - 16.0)

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.022, 0.055, 0.068, 0.98)
	style.border_color = Color(0.24, 0.51, 0.53, 0.96)
	style.set_border_width_all(1)
	style.set_corner_radius_all(11)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	style.shadow_size = 8
	style.shadow_offset = Vector2(0.0, 3.0)
	style.set_content_margin_all(0.0)
	return style

func _inner_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.014, 0.041, 0.052, 0.99)
	style.border_color = Color(0.17, 0.38, 0.40, 0.92)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(0.0)
	return style

func _metric_card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.027, 0.095, 0.108, 0.98)
	style.border_color = Color(0.18, 0.39, 0.41, 0.88)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(0.0)
	return style

func _style_button(p_button: Button) -> void:
	p_button.custom_minimum_size = Vector2(
		maxf(p_button.custom_minimum_size.x, 58.0),
		maxf(p_button.custom_minimum_size.y, 36.0)
	)
	p_button.add_theme_font_size_override("font_size", 13)
	p_button.add_theme_color_override("font_color", Color(0.94, 0.98, 0.97, 1.0))
	p_button.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	p_button.add_theme_color_override("font_pressed_color", Color(0.015, 0.07, 0.075, 1.0))
	p_button.add_theme_color_override("font_disabled_color", Color(0.45, 0.56, 0.57, 1.0))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.045, 0.11, 0.13, 0.98)
	normal.border_color = Color(0.25, 0.48, 0.50, 0.95)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(7)
	p_button.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.075, 0.18, 0.19, 1.0)
	hover.border_color = Color(0.52, 0.89, 0.80, 1.0)
	p_button.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.50, 0.88, 0.76, 1.0)
	pressed.border_color = Color(0.76, 1.0, 0.92, 1.0)
	p_button.add_theme_stylebox_override("pressed", pressed)

	var focus := hover.duplicate() as StyleBoxFlat
	focus.border_color = Color(1.0, 0.82, 0.26, 1.0)
	focus.set_border_width_all(3)
	p_button.add_theme_stylebox_override("focus", focus)

func _wire_main_focus_navigation() -> void:
	var speed_quarter: Button = _speed_buttons["0.25"]
	var speed_normal: Button = _speed_buttons["1.0"]
	var speed_fast: Button = _speed_buttons["4.0"]
	_pause_button.focus_neighbor_right = speed_quarter.get_path()
	speed_quarter.focus_neighbor_left = _pause_button.get_path()
	speed_quarter.focus_neighbor_right = speed_normal.get_path()
	speed_normal.focus_neighbor_left = speed_quarter.get_path()
	speed_normal.focus_neighbor_right = speed_fast.get_path()
	speed_fast.focus_neighbor_left = speed_normal.get_path()
	speed_fast.focus_neighbor_right = _tool_buttons["Select"].get_path()
	_tool_buttons["Select"].focus_neighbor_left = speed_fast.get_path()
	_tool_buttons["Select"].focus_neighbor_right = _tool_buttons["Water"].get_path()
	_tool_buttons["Water"].focus_neighbor_left = _tool_buttons["Select"].get_path()
	_tool_buttons["Water"].focus_neighbor_right = _tool_buttons["Food"].get_path()
	_tool_buttons["Food"].focus_neighbor_left = _tool_buttons["Water"].get_path()
	_tool_buttons["Food"].focus_neighbor_right = _tool_buttons["Raise"].get_path()
	_tool_buttons["Raise"].focus_neighbor_left = _tool_buttons["Food"].get_path()
	_tool_buttons["Raise"].focus_neighbor_right = _tool_buttons["Lower"].get_path()
	_tool_buttons["Lower"].focus_neighbor_left = _tool_buttons["Raise"].get_path()
	_tool_buttons["Lower"].focus_neighbor_right = _tool_buttons["Flatten"].get_path()
	_tool_buttons["Flatten"].focus_neighbor_left = _tool_buttons["Lower"].get_path()
	_tool_buttons["Flatten"].focus_neighbor_right = _tree_button.get_path()
	_tree_button.focus_neighbor_left = _tool_buttons["Flatten"].get_path()
	_tree_button.focus_neighbor_right = _setup_button.get_path()
	_setup_button.focus_neighbor_left = _tree_button.get_path()

func restore_focus(tree: bool = false) -> void:
	var target: Button = _tree_button if tree else _pause_button
	target.call_deferred("grab_focus")

func setup_speed() -> float:
	return _startup_setup.get_time_scale()

func apply_settings(values: Dictionary) -> void:
	reduce_motion = values.reduce_motion or values.reduce_flash
	_startup_setup.set_reduced_motion(reduce_motion)
	_root.theme.default_font_size = 17 if values.large_text else 15

func _on_pause_pressed() -> void:
	_running = not _running
	_pause_button.text = "Play" if not _running else "Pause"
	pause_requested.emit()

func _on_speed_pressed(p_time_scale: float) -> void:
	_set_speed_selection(p_time_scale)
	speed_changed.emit(p_time_scale)

func _set_speed_selection(p_time_scale: float) -> void:
	for key: String in _speed_buttons:
		var button: Button = _speed_buttons[key]
		var speed: float = float(key)
		button.button_pressed = absf(speed - p_time_scale) < 0.001

func _on_tool_pressed(p_tool_name: String) -> void:
	_active_tool = p_tool_name
	_set_tool_selection(p_tool_name)
	tool_changed.emit(p_tool_name)

func _set_tool_selection(p_tool_name: String) -> void:
	_active_tool = p_tool_name
	for tool_name: String in _tool_buttons:
		var button: Button = _tool_buttons[tool_name]
		button.button_pressed = tool_name == p_tool_name

func show_world_setup() -> void:
	if _startup_setup == null:
		return
	_main_ui.visible = false
	_set_main_controls_focus_enabled(false)
	_startup_setup.show_setup()
	world_setup_opened.emit()

func close_world_setup() -> void:
	hide_world_setup()
	world_setup_closed.emit()

func hide_world_setup() -> void:
	if _startup_setup == null:
		return
	_startup_setup.hide_setup()
	_main_ui.visible = true
	_set_main_controls_focus_enabled(true)
	_animate_main_ui_entry()
	_pause_button.call_deferred("grab_focus")

func get_setup_life_form() -> int:
	return _startup_setup.get_life_form() if _startup_setup != null else 0

func set_world_edit_mode(p_enabled: bool) -> void:
	_interventions_button.visible = not p_enabled
	_world_edit_button.visible = not p_enabled
	_world_edit_apply_button.visible = p_enabled
	_world_edit_cancel_button.visible = p_enabled
	_world_edit_pending_label.visible = p_enabled
	_world_edit_apply_button.disabled = p_enabled
	set_world_edit_pending(0)

func set_world_edit_pending(p_count: int) -> void:
	if _world_edit_pending_label == null:
		return
	_world_edit_pending_label.text = "%d alterações" % maxi(p_count, 0)
	_world_edit_apply_button.disabled = p_count <= 0

func _animate_main_ui_entry() -> void:
	if _main_ui_tween != null and _main_ui_tween.is_valid():
		_main_ui_tween.kill()
	if reduce_motion:
		_main_ui.modulate.a = 1.0
		return
	_main_ui.modulate.a = 0.72
	_main_ui_tween = create_tween().set_ignore_time_scale(true)
	_main_ui_tween.tween_property(_main_ui, "modulate:a", 1.0, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _set_main_controls_focus_enabled(p_enabled: bool) -> void:
	if _main_ui == null:
		return
	for node in _main_ui.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if control is Button:
			control.focus_mode = Control.FOCUS_ALL if p_enabled else Control.FOCUS_NONE

func _on_world_setup_requested(
	p_seed: int,
	p_population: int,
	p_width: int,
	p_height: int,
	p_preset: String
) -> void:
	hide_world_setup()
	world_setup_requested.emit(p_seed, p_population, p_width, p_height, p_preset)

func _on_setup_cancelled() -> void:
	hide_world_setup()
	setup_cancelled.emit()

func set_running(p_running: bool) -> void:
	_running = p_running
	if _pause_button != null:
		_pause_button.text = "Pause" if p_running else "Play"

func set_time_scale(p_time_scale: float) -> void:
	_set_speed_selection(p_time_scale)

func set_active_tool(p_tool_name: String) -> void:
	_set_tool_selection(p_tool_name)

func set_compact_mode(p_enabled: bool) -> void:
	_compact_mode = p_enabled
	if _metrics_panel != null:
		_metrics_panel.visible = not _compact_mode

func open_neural_lab(
	p_creature: CreatureStateScript,
	p_decision_trace: Dictionary
) -> bool:
	if p_creature == null:
		return false
	_ensure_neural_lab()
	_neural_lab.open_for_creature(
		p_creature,
		p_decision_trace,
		_neural_lab_button
	)
	return true

func close_neural_lab() -> void:
	if _neural_lab != null:
		_neural_lab.close_lab()

func is_neural_lab_open() -> bool:
	return _neural_lab != null and _neural_lab.is_lab_open()

func _ensure_neural_lab() -> void:
	if _neural_lab != null:
		return
	_neural_lab = NeuralLabScript.new()
	_neural_lab.name = "NeuralLab"
	_neural_lab.lab_opened.connect(_on_neural_lab_opened)
	_neural_lab.lab_closed.connect(_on_neural_lab_closed)
	_root.add_child(_neural_lab)

func _on_neural_lab_requested() -> void:
	neural_lab_requested.emit()

func _on_neural_lab_opened() -> void:
	neural_lab_opened.emit()

func _on_neural_lab_closed() -> void:
	neural_lab_closed.emit()

func update_status(p_snapshot: Dictionary, p_running: bool, p_time_scale: float) -> void:
	if _status_label == null:
		return
	set_running(p_running)
	set_time_scale(p_time_scale)
	var running_text: String = "RUNNING" if p_running else "PAUSED"
	var population: int = int(p_snapshot.get("population", 0))
	var step_count: int = int(p_snapshot.get("step_count", 0))
	_status_label.text = (
		running_text
		+ "  |  " + str(snapped(p_time_scale, 0.01)) + "x\n"
		+ "POP " + str(population)
		+ "  STEP " + str(step_count)
	)
	update_metrics(p_snapshot)

func clear_metrics() -> void:
	_metrics_view.clear()


func update_metrics(p_snapshot: Dictionary) -> void:
	if _metrics_view != null:
		_metrics_view.update_snapshot(p_snapshot)
	if _metrics_label == null:
		return
	var population: int = int(p_snapshot.get("population", 0))
	var births: int = int(p_snapshot.get("births", 0))
	var deaths: int = int(p_snapshot.get("deaths", 0))
	var food_obtained: float = float(p_snapshot.get("food_obtained", 0.0))
	var step_count: int = int(p_snapshot.get("step_count", 0))
	var food_per_step: float = food_obtained / float(maxi(step_count, 1))
	var temperature: float = float(p_snapshot.get("temperature", 22.0))
	var rainfall: float = float(p_snapshot.get("rainfall", 1.0))
	_metric_population_label.text = str(population)
	_metric_births_label.text = "+" + str(births)
	_metric_deaths_label.text = "-" + str(deaths)
	_metric_food_label.text = str(snapped(food_per_step, 0.001))
	_metrics_label.text = (
		str(snapped(temperature, 0.1)) + " C  /  RAIN "
		+ str(snapped(rainfall, 0.1))
	)

func update_inspector(p_text: String) -> void:
	if _inspector_label == null:
		return
	var empty_selection: bool = p_text.strip_edges() == "No creature selected"
	if empty_selection:
		_left_panel.visible = false
		_right_panel.visible = false
		_inspector_badge.text = "AWAITING"
		_inspector_badge.add_theme_color_override("font_color", Color(0.98, 0.78, 0.31, 1.0))
		_inspector_label.text = "No creature selected\n\nChoose Select, then click a creature in the world."
	else:
		_left_panel.visible = true
		_right_panel.visible = true
		_inspector_badge.text = "TRACKING"
		_inspector_badge.add_theme_color_override("font_color", Color(0.62, 0.98, 0.77, 1.0))
		_inspector_label.text = p_text

func update_lineage(p_creature: CreatureStateScript) -> void:
	if _lineage_label == null:
		return
	if p_creature == null:
		_lineage_label.text = "Select a creature to inspect lineage depth."
		return
	var parents: String = "Unknown" if p_creature.ancestry_incomplete else "Founding population"
	if p_creature.parent_a_id > 0:
		parents = str(p_creature.parent_a_id)
		if p_creature.parent_b_id > 0:
			parents += " + " + str(p_creature.parent_b_id)
	_lineage_label.text = (
		"Branch %d  |  D %.2f%%\nParents: %s\nBorn: %s  |  Young: %d"
		% [p_creature.branch_id, p_creature.ancestral_distance * 100.0, parents,
			"?" if p_creature.ancestry_incomplete else str(p_creature.birth_step), p_creature.offspring_count]
	)

func update_brain(p_creature: CreatureStateScript) -> void:
	if _neural_lab_button == null:
		return
	if p_creature == null:
		_neural_lab_button.disabled = true
		_brain_summary_label.text = (
			"Select an animal to inspect its live goal, route, memory and inherited traits."
		)
		update_lineage(null)
		return
	_neural_lab_button.disabled = false
	_brain_summary_label.text = (
		"ID " + str(p_creature.id)
		+ " · geração " + str(p_creature.generation)
		+ "\nUtility AI escolhe; Navigation rotas; rede modula movimento."
	)
	update_lineage(p_creature)
