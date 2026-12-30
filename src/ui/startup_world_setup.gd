class_name EvoWorldStartupWorldSetup
extends Control

signal world_setup_requested(seed: int, population: int, width: int, height: int, preset: String)
signal setup_cancelled

class StartupWorldPreview:
	extends Control

	var seed: int = 4242
	var population: int = 45
	var world_width: int = 48
	var world_height: int = 48
	var preset: String = "temperate"
	var _badge_style: StyleBoxFlat = null

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func configure(
		p_seed: int,
		p_population: int,
		p_width: int,
		p_height: int,
		p_preset: String
	) -> void:
		seed = p_seed
		population = p_population
		world_width = p_width
		world_height = p_height
		preset = p_preset
		queue_redraw()

	func _draw() -> void:
		var font: Font = ThemeDB.fallback_font
		var width: float = maxf(size.x, 1.0)
		var height: float = maxf(size.y, 1.0)
		draw_string(
			font,
			Vector2(18.0, 30.0),
			"WORLD PREVIEW",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			12,
			Color(0.56, 0.96, 0.85, 1.0)
		)
		draw_string(
			font,
			Vector2(18.0, 60.0),
			preset.capitalize(),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			20,
			Color(0.95, 0.99, 0.98, 1.0)
		)
		draw_string(
			font,
			Vector2(18.0, 80.0),
			str(world_width) + " x " + str(world_height) + " cells",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			13,
			Color(0.66, 0.79, 0.79, 1.0)
		)

		var map_center := Vector2(width * 0.5, height * 0.45)
		var radius_x: float = minf(width * 0.38, 98.0)
		var radius_y: float = minf(height * 0.14, 58.0)
		var outline := PackedVector2Array([
			map_center + Vector2(0.0, -radius_y),
			map_center + Vector2(radius_x, 0.0),
			map_center + Vector2(0.0, radius_y),
			map_center + Vector2(-radius_x, 0.0),
		])
		draw_colored_polygon(outline, Color(0.09, 0.28, 0.22, 1.0))

		for index in range(1, 5):
			var ratio: float = float(index) / 5.0
			var top_left: Vector2 = outline[3].lerp(outline[0], ratio)
			var top_right: Vector2 = outline[1].lerp(outline[0], ratio)
			draw_line(top_left, top_right, Color(0.34, 0.68, 0.52, 0.20), 1.0, true)
			var bottom_left: Vector2 = outline[3].lerp(outline[2], ratio)
			var bottom_right: Vector2 = outline[1].lerp(outline[2], ratio)
			draw_line(bottom_left, bottom_right, Color(0.34, 0.68, 0.52, 0.16), 1.0, true)

		var water := PackedVector2Array([
			map_center + Vector2(radius_x * 0.08, radius_y * 0.02),
			map_center + Vector2(radius_x * 0.58, -radius_y * 0.08),
			map_center + Vector2(radius_x * 0.27, radius_y * 0.38),
			map_center + Vector2(-radius_x * 0.20, radius_y * 0.30),
		])
		draw_colored_polygon(water, Color(0.08, 0.48, 0.66, 0.95))

		var dot_count: int = mini(population, 18)
		for index in range(dot_count):
			var raw_x: float = float(posmod(seed + index * 37, 997)) / 997.0
			var raw_y: float = float(posmod(seed * 3 + index * 61, 991)) / 991.0
			var dot := Vector2(
				map_center.x + (raw_x * 1.4 - 0.7) * radius_x,
				map_center.y + (raw_y * 1.2 - 0.6) * radius_y
			)
			var diamond_distance: float = (
				absf(dot.x - map_center.x) / radius_x
				+ absf(dot.y - map_center.y) / radius_y
			)
			if diamond_distance <= 0.82:
				draw_circle(dot, 2.6, Color(0.95, 0.80, 0.30, 0.96))
				draw_circle(dot, 5.0, Color(0.95, 0.80, 0.30, 0.18))

		var closed_outline: PackedVector2Array = outline.duplicate()
		closed_outline.append(outline[0])
		draw_polyline(closed_outline, Color(0.48, 0.88, 0.72, 0.72), 1.5, true)

		draw_string(
			font,
			Vector2(18.0, height - 90.0),
			"SEED " + str(seed),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			12,
			Color(0.66, 0.79, 0.79, 1.0)
		)
		draw_string(
			font,
			Vector2(18.0, height - 68.0),
			str(population) + " founding creatures",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			14,
			Color(0.94, 0.98, 0.97, 1.0)
		)

		var badge_rect := Rect2(16.0, height - 52.0, width - 32.0, 32.0)
		if _badge_style == null:
			_badge_style = StyleBoxFlat.new()
			_badge_style.bg_color = Color(0.10, 0.31, 0.27, 0.95)
			_badge_style.border_color = Color(0.42, 0.88, 0.72, 0.62)
			_badge_style.set_border_width_all(1)
			_badge_style.set_corner_radius_all(8)
		draw_style_box(_badge_style, badge_rect)
		draw_string(
			font,
			badge_rect.position + Vector2(0.0, 20.0),
			"READY TO EVOLVE",
			HORIZONTAL_ALIGNMENT_CENTER,
			badge_rect.size.x,
			12,
			Color(0.72, 1.0, 0.88, 1.0)
		)

var _backdrop: ColorRect = null
var _panel: PanelContainer = null
var _preview_panel: PanelContainer = null
var _preview: StartupWorldPreview = null
var _seed_input: LineEdit = null
var _population_spin: SpinBox = null
var _width_spin: SpinBox = null
var _height_spin: SpinBox = null
var _preset_option: OptionButton = null
var _summary_label: Label = null
var _reset_button: Button = null
var _start_button: Button = null
var _cancel_button: Button = null
var _reduced_motion: bool = false
var _show_tween: Tween = null

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_wire_focus_navigation()
	get_viewport().size_changed.connect(_apply_responsive_layout)
	_apply_responsive_layout()
	hide_setup()

func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "SetupBackdrop"
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.color = Color(0.008, 0.018, 0.024, 0.78)
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)

	_panel = PanelContainer.new()
	_panel.name = "SetupPanel"
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.custom_minimum_size = Vector2(730.0, 448.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_panel.add_theme_stylebox_override("panel", _panel_style())
	add_child(_panel)

	var layout: HBoxContainer = HBoxContainer.new()
	layout.name = "SetupLayout"
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 0)
	_panel.add_child(layout)

	_preview_panel = PanelContainer.new()
	_preview_panel.name = "SetupPreviewPanel"
	_preview_panel.custom_minimum_size = Vector2(228.0, 0.0)
	_preview_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_panel.add_theme_stylebox_override("panel", _preview_panel_style())
	layout.add_child(_preview_panel)

	_preview = StartupWorldPreview.new()
	_preview.name = "StartupWorldPreview"
	_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_preview_panel.add_child(_preview)

	var form_margin: MarginContainer = MarginContainer.new()
	form_margin.name = "SetupFormMargin"
	form_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form_margin.add_theme_constant_override("margin_left", 24)
	form_margin.add_theme_constant_override("margin_top", 20)
	form_margin.add_theme_constant_override("margin_right", 24)
	form_margin.add_theme_constant_override("margin_bottom", 20)
	layout.add_child(form_margin)

	var column: VBoxContainer = VBoxContainer.new()
	column.name = "SetupColumn"
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	form_margin.add_child(column)

	var eyebrow: Label = Label.new()
	eyebrow.name = "SetupEyebrow"
	eyebrow.text = "NEW SIMULATION"
	eyebrow.add_theme_font_size_override("font_size", 11)
	eyebrow.add_theme_color_override("font_color", Color(0.56, 0.96, 0.85, 1.0))
	column.add_child(eyebrow)

	var title: Label = Label.new()
	title.name = "SetupTitle"
	title.text = "Shape a living world"
	title.add_theme_font_size_override("font_size", 27)
	title.add_theme_color_override("font_color", Color(0.96, 0.99, 0.98, 1.0))
	column.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.name = "SetupSubtitle"
	subtitle.text = "Choose a fixed seed and a founding population. The same setup will reproduce the same starting state."
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color(0.70, 0.82, 0.82, 1.0))
	column.add_child(subtitle)

	var fields: VBoxContainer = VBoxContainer.new()
	fields.name = "SetupFields"
	fields.add_theme_constant_override("separation", 8)
	column.add_child(fields)

	var first_row: HBoxContainer = HBoxContainer.new()
	first_row.name = "SetupSeedPopulationRow"
	first_row.add_theme_constant_override("separation", 12)
	fields.add_child(first_row)

	_seed_input = LineEdit.new()
	_seed_input.name = "SeedInput"
	_seed_input.text = "4242"
	_seed_input.placeholder_text = "Fixed seed"
	_seed_input.focus_mode = Control.FOCUS_ALL
	_seed_input.custom_minimum_size = Vector2(0.0, 38.0)
	_seed_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_input.text_submitted.connect(_on_seed_submitted)
	_seed_input.text_changed.connect(_on_setup_field_changed)
	_style_field(_seed_input)
	_add_field_group(first_row, "SEED", _seed_input)

	_population_spin = SpinBox.new()
	_population_spin.name = "PopulationInput"
	_population_spin.min_value = 10.0
	_population_spin.max_value = 1000.0
	_population_spin.step = 1.0
	_population_spin.value = 45.0
	_population_spin.focus_mode = Control.FOCUS_ALL
	_population_spin.custom_minimum_size = Vector2(0.0, 38.0)
	_population_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_population_spin.value_changed.connect(_on_setup_field_changed)
	_style_field(_population_spin)
	_add_field_group(first_row, "FOUNDING POPULATION", _population_spin)

	var second_row: HBoxContainer = HBoxContainer.new()
	second_row.name = "SetupDimensionsRow"
	second_row.add_theme_constant_override("separation", 12)
	fields.add_child(second_row)

	_width_spin = SpinBox.new()
	_width_spin.name = "WorldWidthInput"
	_width_spin.min_value = 16.0
	_width_spin.max_value = 128.0
	_width_spin.step = 1.0
	_width_spin.value = 48.0
	_width_spin.focus_mode = Control.FOCUS_ALL
	_width_spin.custom_minimum_size = Vector2(0.0, 38.0)
	_width_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_width_spin.value_changed.connect(_on_setup_field_changed)
	_style_field(_width_spin)
	_add_field_group(second_row, "WORLD WIDTH", _width_spin)

	_height_spin = SpinBox.new()
	_height_spin.name = "WorldHeightInput"
	_height_spin.min_value = 16.0
	_height_spin.max_value = 128.0
	_height_spin.step = 1.0
	_height_spin.value = 48.0
	_height_spin.focus_mode = Control.FOCUS_ALL
	_height_spin.custom_minimum_size = Vector2(0.0, 38.0)
	_height_spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_height_spin.value_changed.connect(_on_setup_field_changed)
	_style_field(_height_spin)
	_add_field_group(second_row, "WORLD HEIGHT", _height_spin)

	_preset_option = OptionButton.new()
	_preset_option.name = "PresetInput"
	_preset_option.focus_mode = Control.FOCUS_ALL
	_preset_option.custom_minimum_size = Vector2(0.0, 38.0)
	_preset_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_preset_option.add_item("Temperate")
	_preset_option.add_item("Desert")
	_preset_option.item_selected.connect(_on_preset_changed)
	_style_field(_preset_option)
	_add_field_group(fields, "BIOME PRESET", _preset_option)

	var summary_panel: PanelContainer = PanelContainer.new()
	summary_panel.name = "SetupStatusCard"
	summary_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	summary_panel.add_theme_stylebox_override("panel", _status_card_style())
	column.add_child(summary_panel)

	var summary_margin: MarginContainer = MarginContainer.new()
	summary_margin.add_theme_constant_override("margin_left", 12)
	summary_margin.add_theme_constant_override("margin_top", 7)
	summary_margin.add_theme_constant_override("margin_right", 12)
	summary_margin.add_theme_constant_override("margin_bottom", 7)
	summary_panel.add_child(summary_margin)

	var summary_row: HBoxContainer = HBoxContainer.new()
	summary_row.add_theme_constant_override("separation", 10)
	summary_margin.add_child(summary_row)

	var status_label: Label = Label.new()
	status_label.name = "SetupStatusLabel"
	status_label.text = "READY"
	status_label.custom_minimum_size = Vector2(48.0, 0.0)
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.add_theme_font_size_override("font_size", 11)
	status_label.add_theme_color_override("font_color", Color(0.62, 1.0, 0.83, 1.0))
	summary_row.add_child(status_label)

	_summary_label = Label.new()
	_summary_label.name = "SetupSummary"
	_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_summary_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_label.add_theme_font_size_override("font_size", 13)
	_summary_label.add_theme_color_override("font_color", Color(0.91, 0.97, 0.96, 1.0))
	summary_row.add_child(_summary_label)

	var button_row: HBoxContainer = HBoxContainer.new()
	button_row.name = "SetupButtons"
	button_row.alignment = BoxContainer.ALIGNMENT_END
	button_row.add_theme_constant_override("separation", 8)
	column.add_child(button_row)

	_reset_button = Button.new()
	_reset_button.name = "ResetSetupButton"
	_reset_button.text = "Defaults"
	_reset_button.focus_mode = Control.FOCUS_ALL
	_reset_button.custom_minimum_size = Vector2(92.0, 40.0)
	_style_button(_reset_button)
	_reset_button.pressed.connect(reset_setup)
	button_row.add_child(_reset_button)

	_cancel_button = Button.new()
	_cancel_button.name = "CancelSetupButton"
	_cancel_button.text = "Cancel"
	_cancel_button.focus_mode = Control.FOCUS_ALL
	_cancel_button.custom_minimum_size = Vector2(92.0, 40.0)
	_style_button(_cancel_button)
	_cancel_button.pressed.connect(_on_cancel_pressed)
	button_row.add_child(_cancel_button)

	_start_button = Button.new()
	_start_button.name = "StartWorldButton"
	_start_button.text = "Start World"
	_start_button.focus_mode = Control.FOCUS_ALL
	_start_button.custom_minimum_size = Vector2(132.0, 40.0)
	_style_button(_start_button, true)
	_start_button.pressed.connect(_on_start_pressed)
	button_row.add_child(_start_button)

	_update_summary()

func _add_field_group(p_parent: Container, p_label_text: String, p_field: Control) -> void:
	var group: VBoxContainer = VBoxContainer.new()
	group.name = p_label_text.capitalize().replace(" ", "") + "Field"
	group.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group.add_theme_constant_override("separation", 3)

	var label: Label = Label.new()
	label.text = p_label_text
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.68, 0.80, 0.81, 1.0))
	group.add_child(label)
	group.add_child(p_field)
	p_parent.add_child(group)

func _wire_focus_navigation() -> void:
	_seed_input.focus_neighbor_right = _population_spin.get_path()
	_seed_input.focus_neighbor_bottom = _width_spin.get_path()
	_population_spin.focus_neighbor_left = _seed_input.get_path()
	_population_spin.focus_neighbor_bottom = _height_spin.get_path()
	_width_spin.focus_neighbor_top = _seed_input.get_path()
	_width_spin.focus_neighbor_right = _height_spin.get_path()
	_width_spin.focus_neighbor_bottom = _preset_option.get_path()
	_height_spin.focus_neighbor_top = _population_spin.get_path()
	_height_spin.focus_neighbor_left = _width_spin.get_path()
	_height_spin.focus_neighbor_bottom = _preset_option.get_path()
	_preset_option.focus_neighbor_bottom = _reset_button.get_path()
	_reset_button.focus_neighbor_left = _preset_option.get_path()
	_reset_button.focus_neighbor_right = _cancel_button.get_path()
	_cancel_button.focus_neighbor_left = _reset_button.get_path()
	_cancel_button.focus_neighbor_right = _start_button.get_path()
	_start_button.focus_neighbor_left = _cancel_button.get_path()

func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.018, 0.055, 0.068, 1.0)
	style.border_color = Color(0.36, 0.82, 0.71, 0.98)
	style.set_border_width_all(2)
	style.set_corner_radius_all(16)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.62)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0.0, 7.0)
	style.set_content_margin_all(0.0)
	return style

func _preview_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.015, 0.075, 0.078, 1.0)
	style.border_color = Color(0.26, 0.54, 0.50, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	style.set_content_margin_all(0.0)
	return style

func _status_card_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.12, 0.125, 1.0)
	style.border_color = Color(0.22, 0.53, 0.48, 0.88)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(0.0)
	return style

func _style_field(p_field: Control) -> void:
	p_field.focus_mode = Control.FOCUS_ALL
	p_field.add_theme_font_size_override("font_size", 14)
	p_field.add_theme_color_override("font_color", Color(0.95, 0.99, 0.98, 1.0))
	p_field.add_theme_color_override("font_placeholder_color", Color(0.58, 0.70, 0.71, 1.0))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.035, 0.105, 0.125, 1.0)
	normal.border_color = Color(0.24, 0.45, 0.49, 1.0)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(7)
	normal.content_margin_left = 10.0
	normal.content_margin_right = 10.0
	p_field.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.05, 0.145, 0.16, 1.0)
	hover.border_color = Color(0.48, 0.76, 0.70, 1.0)
	p_field.add_theme_stylebox_override("hover", hover)

	var focus := normal.duplicate() as StyleBoxFlat
	focus.bg_color = Color(0.045, 0.13, 0.145, 1.0)
	focus.border_color = Color(1.0, 0.82, 0.26, 1.0)
	focus.set_border_width_all(3)
	p_field.add_theme_stylebox_override("focus", focus)

func _style_button(p_button: Button, p_primary: bool = false) -> void:
	p_button.add_theme_font_size_override("font_size", 14)
	var text_color: Color = Color(0.015, 0.07, 0.068, 1.0) if p_primary else Color(0.94, 0.98, 0.97, 1.0)
	p_button.add_theme_color_override("font_color", text_color)
	p_button.add_theme_color_override(
		"font_hover_color",
		text_color if p_primary else Color(1.0, 1.0, 1.0, 1.0)
	)
	p_button.add_theme_color_override("font_pressed_color", Color(0.015, 0.07, 0.068, 1.0))

	var normal := StyleBoxFlat.new()
	normal.bg_color = (
		Color(0.32, 0.82, 0.68, 1.0)
		if p_primary
		else Color(0.055, 0.13, 0.15, 1.0)
	)
	normal.border_color = (
		Color(0.66, 1.0, 0.88, 1.0)
		if p_primary
		else Color(0.30, 0.51, 0.53, 1.0)
	)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 14.0
	normal.content_margin_right = 14.0
	p_button.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = (
		Color(0.45, 0.94, 0.78, 1.0)
		if p_primary
		else Color(0.08, 0.19, 0.21, 1.0)
	)
	hover.border_color = Color(0.76, 1.0, 0.90, 1.0)
	p_button.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.26, 0.69, 0.57, 1.0)
	pressed.border_color = Color(0.84, 1.0, 0.94, 1.0)
	p_button.add_theme_stylebox_override("pressed", pressed)

	var focus := hover.duplicate() as StyleBoxFlat
	focus.border_color = Color(1.0, 0.82, 0.26, 1.0)
	focus.set_border_width_all(3)
	p_button.add_theme_stylebox_override("focus", focus)

func _apply_responsive_layout() -> void:
	if _panel == null:
		return
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var panel_width: float = clampf(viewport_size.x * 0.57, 720.0, 780.0)
	var panel_height: float = 448.0
	panel_width = minf(panel_width, maxf(viewport_size.x - 32.0, 0.0))
	panel_height = minf(panel_height, maxf(viewport_size.y - 32.0, 0.0))
	_panel.offset_left = -panel_width * 0.5
	_panel.offset_right = panel_width * 0.5
	_panel.offset_top = -panel_height * 0.5
	_panel.offset_bottom = panel_height * 0.5
	_panel.custom_minimum_size = Vector2(panel_width, panel_height)
	_preview_panel.custom_minimum_size.x = clampf(panel_width * 0.31, 220.0, 244.0)

func show_setup() -> void:
	visible = true
	_backdrop.visible = true
	_panel.visible = true
	if _show_tween != null and _show_tween.is_valid():
		_show_tween.kill()
	_panel.pivot_offset_ratio = Vector2(0.5, 0.5)
	if _reduced_motion:
		_panel.scale = Vector2.ONE
		_panel.modulate = Color(1.0, 1.0, 1.0, 1.0)
	else:
		_panel.scale = Vector2(0.985, 0.985)
		_panel.modulate = Color(1.0, 1.0, 1.0, 0.96)
		_show_tween = create_tween().set_parallel(true).set_ignore_time_scale(true)
		_show_tween.tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_show_tween.tween_property(_panel, "modulate:a", 1.0, 0.14)
	_seed_input.call_deferred("grab_focus")

func hide_setup() -> void:
	visible = false
	if _show_tween != null and _show_tween.is_valid():
		_show_tween.kill()

func set_reduced_motion(p_reduced_motion: bool) -> void:
	_reduced_motion = p_reduced_motion

func reset_setup() -> void:
	_seed_input.text = "4242"
	_population_spin.value = 45.0
	_width_spin.value = 48.0
	_height_spin.value = 48.0
	_preset_option.selected = 0
	_update_summary()

func get_configuration() -> Dictionary:
	return {
		"seed": get_seed(),
		"population": get_initial_population(),
		"width": get_world_width(),
		"height": get_world_height(),
		"preset": get_preset(),
	}

func get_seed() -> int:
	var parsed: int = int(_seed_input.text)
	return clampi(parsed, 0, 2147483647)

func get_initial_population() -> int:
	return clampi(roundi(_population_spin.value), 10, 1000)

func get_world_width() -> int:
	return clampi(roundi(_width_spin.value), 16, 128)

func get_world_height() -> int:
	return clampi(roundi(_height_spin.value), 16, 128)

func get_preset() -> String:
	return _preset_option.get_item_text(_preset_option.selected).to_lower()

func _on_setup_field_changed(_value: Variant) -> void:
	_update_summary()

func _on_seed_submitted(_text: String) -> void:
	_on_start_pressed()

func _on_preset_changed(_index: int) -> void:
	_update_summary()

func _update_summary() -> void:
	if _summary_label == null:
		return
	var seed_value: int = get_seed()
	var population_value: int = get_initial_population()
	var width_value: int = get_world_width()
	var height_value: int = get_world_height()
	var preset_name: String = get_preset()
	_summary_label.text = (
		preset_name.capitalize()
		+ "  " + str(width_value) + "x" + str(height_value)
		+ "  /  " + str(population_value) + " creatures  /  seed " + str(seed_value)
	)
	_preview.configure(seed_value, population_value, width_value, height_value, preset_name)

func _on_start_pressed() -> void:
	world_setup_requested.emit(
		get_seed(),
		get_initial_population(),
		get_world_width(),
		get_world_height(),
		get_preset()
	)

func _on_cancel_pressed() -> void:
	setup_cancelled.emit()
