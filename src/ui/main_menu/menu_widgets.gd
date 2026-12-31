extends RefCounted

# Fábricas de controles do menu, para que as páginas montem a interface sem repetição.

static func label(parent: Container, text: String, variation: String = "", wrap: bool = false) -> Label:
	var result := Label.new()
	result.text = text
	result.theme_type_variation = variation
	if wrap:
		result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(result)
	return result

static func button(parent: Container, node_name: String, caption: String, height: float = 46.0) -> Button:
	var result := Button.new()
	result.name = node_name
	result.text = caption
	result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result.custom_minimum_size.y = height
	parent.add_child(result)
	return result

static func spacer(parent: Container, height: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.y = height
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(gap)

# Limpa vizinhos direcionais para o Godot navegar pela geometria da página.
static func use_spatial_focus(controls: Array[Control]) -> void:
	for i in range(controls.size()):
		var control := controls[i]
		control.focus_previous = controls[i - 1].get_path()
		control.focus_next = controls[(i + 1) % controls.size()].get_path()
		control.focus_neighbor_top = NodePath()
		control.focus_neighbor_bottom = NodePath()
		control.focus_neighbor_left = NodePath()
		control.focus_neighbor_right = NodePath()

# Ciclo simples: cima/esquerda vão ao anterior e baixo/direita ao próximo.
static func use_ring_focus(controls: Array[Control]) -> void:
	for i in range(controls.size()):
		var control := controls[i]
		control.focus_previous = controls[i - 1].get_path()
		control.focus_next = controls[(i + 1) % controls.size()].get_path()
		control.focus_neighbor_top = control.focus_previous
		control.focus_neighbor_bottom = control.focus_next
		control.focus_neighbor_left = control.focus_previous
		control.focus_neighbor_right = control.focus_next
