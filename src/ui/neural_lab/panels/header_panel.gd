extends RefCounted

const STEP_ENABLED_TEXT: String = "Step one simulation tick"
const STEP_DISABLED_TEXT: String = "Step unavailable — parent opt-in required"

var identity_label: Label = null
var step_button: Button = null
var close_button: Button = null

func build(
	p_parent: Container,
	p_on_step_pressed: Callable,
	p_on_close_pressed: Callable
) -> void:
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

	identity_label = Label.new()
	identity_label.name = "NeuralLabIdentity"
	identity_label.text = "No creature snapshot · paused observation"
	identity_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	identity_label.add_theme_color_override(
		"font_color",
		Color(0.63, 0.79, 0.78, 1.0)
	)
	identity_label.add_theme_font_size_override("font_size", 13)
	title_column.add_child(identity_label)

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

	step_button = Button.new()
	step_button.name = "StepButton"
	step_button.custom_minimum_size = Vector2(230.0, 36.0)
	step_button.focus_mode = Control.FOCUS_ALL
	step_button.pressed.connect(p_on_step_pressed)
	step_button.disabled = true
	step_button.text = STEP_DISABLED_TEXT
	row.add_child(step_button)

	close_button = Button.new()
	close_button.name = "CloseNeuralLabButton"
	close_button.text = "Close  Esc"
	close_button.custom_minimum_size = Vector2(112.0, 36.0)
	close_button.focus_mode = Control.FOCUS_ALL
	close_button.pressed.connect(p_on_close_pressed)
	row.add_child(close_button)

func apply_step_enabled(p_enabled: bool) -> void:
	step_button.disabled = not p_enabled
	step_button.text = STEP_ENABLED_TEXT if p_enabled else STEP_DISABLED_TEXT
