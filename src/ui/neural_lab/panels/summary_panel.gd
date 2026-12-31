extends RefCounted

var label: Label = null

func build(p_parent: Container) -> void:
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

	label = Label.new()
	label.name = "NeuralLabSummary"
	label.text = ""
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override(
		"font_color",
		Color(0.93, 0.98, 0.96, 1.0)
	)
	label.add_theme_font_size_override("font_size", 15)
	margin.add_child(label)
