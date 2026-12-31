extends RefCounted

static func make_tab_page(
	p_tab_container: TabContainer,
	p_title: String
) -> MarginContainer:
	var page := MarginContainer.new()
	page.name = p_title.capitalize().replace(" ", "")
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("margin_left", 8)
	page.add_theme_constant_override("margin_top", 10)
	page.add_theme_constant_override("margin_right", 8)
	page.add_theme_constant_override("margin_bottom", 8)
	p_tab_container.add_child(page)
	p_tab_container.set_tab_title(
		p_tab_container.get_child_count() - 1,
		p_title
	)
	return page

static func make_columns_row(
	p_page: Container,
	p_name: String
) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = p_name
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	p_page.add_child(row)
	return row

static func build_scroll_card(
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

static func scroll_content(p_scroll: ScrollContainer) -> VBoxContainer:
	return p_scroll.get_node("ScrollContent") as VBoxContainer

static func make_section_text(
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

static func make_scope_note(
	p_parent: Container,
	p_name: String,
	p_text: String
) -> Label:
	var note: Label = make_section_text(p_parent, p_name, p_text)
	note.add_theme_color_override(
		"font_color",
		Color(0.98, 0.83, 0.34, 1.0)
	)
	return note
