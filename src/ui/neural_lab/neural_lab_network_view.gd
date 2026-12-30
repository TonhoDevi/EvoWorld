class_name NeuralLabNetworkView
extends Control

const NeuralLabSnapshotScript = preload(
	"res://src/ui/neural_lab/neural_lab_snapshot.gd"
)

const DEFAULT_TOP_K: int = 12

var selected_output_index: int = 0
var show_all_edges: bool = false
var top_k_edges: int = DEFAULT_TOP_K

var _snapshot: Dictionary = {}
var _sensors: Array = []
var _network: Dictionary = {}
var _input_positions: Array[Vector2] = []
var _hidden_positions: Array[Vector2] = []
var _output_positions: Array[Vector2] = []
var _visible_edges: Array[Dictionary] = []
var _highlighted_hidden: Array[int] = []
var _fallback_panel: StyleBoxFlat = null

func _ready() -> void:
	name = "NeuralLabNetworkView"
	custom_minimum_size = Vector2(360.0, 300.0)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	if _snapshot.is_empty():
		set_snapshot(NeuralLabSnapshotScript.empty())

func set_snapshot(p_snapshot: Dictionary) -> void:
	_snapshot = NeuralLabSnapshotScript.normalize(p_snapshot)
	_sensors = _snapshot.get("sensors", []) as Array
	_network = _snapshot.get("network", {}) as Dictionary
	_rebuild_visible_edges()
	queue_redraw()

func select_output(p_output_index: int) -> void:
	selected_output_index = clampi(p_output_index, 0, 3)
	_rebuild_visible_edges()
	queue_redraw()

func set_show_all_edges(p_enabled: bool) -> void:
	show_all_edges = p_enabled
	_rebuild_visible_edges()
	queue_redraw()

func get_selected_output_index() -> int:
	return selected_output_index

func get_visible_edge_count() -> int:
	return _visible_edges.size()

func get_visible_node_counts() -> Vector3i:
	return Vector3i(
		_sensors.size(),
		(_network.get("hidden", []) as Array).size(),
		(_network.get("outputs", []) as Array).size()
	)

func get_highlighted_hidden_indices() -> Array[int]:
	return _highlighted_hidden.duplicate()

func get_contribution_text() -> String:
	var outputs: Array = _network.get("outputs", []) as Array
	var hidden: Array = _network.get("hidden", []) as Array
	var output_weights: Array = _network.get(
		"output_weights",
		[]
	) as Array
	var output_biases: Array = _network.get("output_biases", []) as Array
	var selected: Dictionary = (
		outputs[selected_output_index] as Dictionary
		if selected_output_index < outputs.size()
		else {}
	)
	var lines: Array[String] = [
		"Selected output: " + str(
			selected.get("label", "Output " + str(selected_output_index + 1))
		).to_upper(),
		"Current activation: " + _entry_value_text(selected, 3),
		"",
		"Hidden -> output (activation x output weight = contribution):",
	]

	for hidden_index in range(mini(hidden.size(), 6)):
		var hidden_entry: Dictionary = hidden[hidden_index] as Dictionary
		var weight_index: int = hidden_index * 4 + selected_output_index
		var weight: Variant = (
			output_weights[weight_index]
			if weight_index < output_weights.size()
			else null
		)
		var activation: Variant = hidden_entry.get("value", null)
		if (
			not bool(hidden_entry.get("available", false))
			or not _is_finite_number(activation)
			or not _is_finite_number(weight)
		):
			lines.append(
				"  H%d: no observation" % (hidden_index + 1)
			)
			continue
		var contribution: float = float(activation) * float(weight)
		lines.append(
			"  H%d: %s x %s = %s%s" % [
				hidden_index + 1,
				NeuralLabSnapshotScript.format_number(activation, 3),
				NeuralLabSnapshotScript.format_number(weight, 3),
				NeuralLabSnapshotScript.format_number(contribution, 3),
				"  CONTRIBUTES" if absf(contribution) > 0.000001 else "",
			]
		)

	var output_bias: Variant = (
		output_biases[selected_output_index]
		if selected_output_index < output_biases.size()
		else null
	)
	lines.append("Output bias: " + NeuralLabSnapshotScript.format_number(
		output_bias,
		3
	))
	lines.append("")
	lines.append("Top input -> hidden (input x weight = contribution):")

	var input_edges: Array[Dictionary] = _build_input_edges()
	input_edges.sort_custom(_edge_contribution_before)
	var shown: int = 0
	for edge: Dictionary in input_edges:
		var hidden_index: int = int(edge.get("target", -1))
		if not _highlighted_hidden.has(hidden_index):
			continue
		if shown >= top_k_edges:
			break
		lines.append(
			"  %s %s x %s = %s -> H%d" % [
				_sensor_label(int(edge.get("source", 0))),
				NeuralLabSnapshotScript.format_number(
					edge.get("source_value", null),
					3
				),
				NeuralLabSnapshotScript.format_number(
					edge.get("weight", null),
					3
				),
				NeuralLabSnapshotScript.format_number(
					edge.get("contribution", null),
					3
				),
				hidden_index + 1,
			]
		)
		shown += 1
	if shown == 0:
		lines.append("  no observation or no non-zero contributing hidden node")

	lines.append("")
	lines.append(
		"Weight sign/magnitude and contribution magnitude are separate: "
		+ "color = sign, line width = |weight|, brightness = |contribution|."
	)
	lines.append("Bias and recurrent terms are not drawn as edges.")
	return "\n".join(lines)

func get_filter_description() -> String:
	if show_all_edges:
		return "All observed contribution edges shown."
	return (
		"Top %d input contribution edges plus observed links to the selected output; "
		+ "all nodes remain visible."
	) % top_k_edges

func _notification(p_what: int) -> void:
	if p_what == NOTIFICATION_RESIZED:
		queue_redraw()

func _draw() -> void:
	_draw_panel()
	_layout_nodes()
	_draw_edges()
	_draw_nodes()
	_draw_labels()

func _draw_panel() -> void:
	var panel: StyleBox = get_theme_stylebox(
		"panel",
		"NeuralLabNetworkView"
	)
	if panel == null:
		if _fallback_panel == null:
			_fallback_panel = StyleBoxFlat.new()
			_fallback_panel.bg_color = Color(0.010, 0.035, 0.045, 0.99)
			_fallback_panel.border_color = Color(0.20, 0.49, 0.48, 0.9)
			_fallback_panel.set_border_width_all(1)
			_fallback_panel.set_corner_radius_all(8)
		panel = _fallback_panel
	draw_style_box(panel, Rect2(Vector2.ZERO, size))

func _layout_nodes() -> void:
	var input_count: int = _sensors.size()
	var hidden: Array = _network.get("hidden", []) as Array
	var outputs: Array = _network.get("outputs", []) as Array
	var width: float = maxf(size.x, 1.0)
	var height: float = maxf(size.y, 1.0)
	var top: float = 38.0
	var bottom: float = maxf(height - 34.0, top + 20.0)
	var input_x: float = 54.0
	var hidden_x: float = width * 0.5
	var output_x: float = maxf(width - 62.0, hidden_x + 50.0)

	_input_positions.clear()
	for index in range(input_count):
		var ratio: float = (
			0.0 if input_count <= 1
			else float(index) / float(input_count - 1)
		)
		_input_positions.append(
			Vector2(input_x, lerpf(top, bottom, ratio))
		)

	_hidden_positions.clear()
	for index in range(hidden.size()):
		var ratio: float = (
			0.0 if hidden.size() <= 1
			else float(index) / float(hidden.size() - 1)
		)
		_hidden_positions.append(
			Vector2(hidden_x, lerpf(top + 8.0, bottom - 8.0, ratio))
		)

	_output_positions.clear()
	for index in range(outputs.size()):
		var ratio: float = (
			0.0 if outputs.size() <= 1
			else float(index) / float(outputs.size() - 1)
		)
		_output_positions.append(
			Vector2(output_x, lerpf(top + 24.0, bottom - 24.0, ratio))
		)

func _draw_edges() -> void:
	var maximum_weight: float = 0.0
	var maximum_contribution: float = 0.0
	for edge: Dictionary in _visible_edges:
		maximum_weight = maxf(
			maximum_weight,
			absf(float(edge.get("weight", 0.0)))
		)
		maximum_contribution = maxf(
			maximum_contribution,
			absf(float(edge.get("contribution", 0.0)))
		)
	maximum_weight = maxf(maximum_weight, 0.000001)
	maximum_contribution = maxf(maximum_contribution, 0.000001)

	for edge: Dictionary in _visible_edges:
		var start: Vector2
		var end: Vector2
		var source: int = int(edge.get("source", -1))
		var target: int = int(edge.get("target", -1))
		if str(edge.get("layer", "")) == "input":
			if source >= _input_positions.size() or target >= _hidden_positions.size():
				continue
			start = _input_positions[source]
			end = _hidden_positions[target]
		else:
			if source >= _hidden_positions.size() or target >= _output_positions.size():
				continue
			start = _hidden_positions[source]
			end = _output_positions[target]

		var weight: float = float(edge.get("weight", 0.0))
		var contribution: float = float(edge.get("contribution", 0.0))
		var color: Color = (
			Color(0.37, 0.94, 0.80, 1.0)
			if weight > 0.0
			else Color(1.0, 0.38, 0.48, 1.0)
		)
		var contribution_ratio: float = absf(contribution) / maximum_contribution
		var weight_ratio: float = absf(weight) / maximum_weight
		color.a = 0.12 + contribution_ratio * 0.68
		if target == selected_output_index and str(edge.get("layer", "")) == "output":
			color.a = minf(color.a + 0.18, 0.98)
		draw_line(
			start,
			end,
			color,
			0.75 + weight_ratio * 2.5,
			true
		)

func _draw_nodes() -> void:
	var hidden: Array = _network.get("hidden", []) as Array
	var outputs: Array = _network.get("outputs", []) as Array
	for index in range(_sensors.size()):
		var entry: Dictionary = _sensors[index] as Dictionary
		_draw_activation_node(
			_input_positions[index],
			entry,
			4.0,
			Color(0.50, 0.82, 0.82, 0.95)
		)
	for index in range(hidden.size()):
		var entry: Dictionary = hidden[index] as Dictionary
		var highlighted: bool = _highlighted_hidden.has(index)
		_draw_activation_node(
			_hidden_positions[index],
			entry,
			5.4 if highlighted else 4.8,
			Color(1.0, 0.80, 0.28, 1.0)
			if highlighted
			else Color(0.40, 0.93, 0.80, 0.94)
		)
	for index in range(outputs.size()):
		var entry: Dictionary = outputs[index] as Dictionary
		var selected: bool = index == selected_output_index
		_draw_activation_node(
			_output_positions[index],
			entry,
			6.0 if selected else 4.8,
			Color(1.0, 0.83, 0.30, 1.0)
			if selected
			else Color(0.84, 0.93, 0.90, 0.92)
		)

func _draw_activation_node(
	p_position: Vector2,
	p_entry: Dictionary,
	p_radius: float,
	p_color: Color
) -> void:
	var color: Color = p_color
	if not bool(p_entry.get("available", false)):
		color = Color(0.40, 0.49, 0.50, 0.82)
	else:
		var value: float = float(p_entry.get("value", 0.0))
		p_radius += clampf(absf(value), 0.0, 1.0) * 1.6
	draw_circle(p_position, p_radius, color)
	draw_arc(
		p_position,
		p_radius + 2.5,
		0.0,
		TAU,
		14,
		Color(color.r, color.g, color.b, 0.30),
		1.0,
		true
	)

func _draw_labels() -> void:
	var font: Font = ThemeDB.fallback_font
	var title_color := Color(0.60, 0.80, 0.79, 1.0)
	var node_color := Color(0.72, 0.83, 0.82, 0.95)
	draw_string(
		font,
		Vector2(12.0, 22.0),
		"16 SENSORS",
		HORIZONTAL_ALIGNMENT_LEFT,
		96.0,
		11,
		title_color
	)
	draw_string(
		font,
		Vector2(size.x * 0.5 - 40.0, 22.0),
		"6 HIDDEN",
		HORIZONTAL_ALIGNMENT_CENTER,
		80.0,
		11,
		title_color
	)
	draw_string(
		font,
		Vector2(size.x - 118.0, 22.0),
		"4 OUTPUTS",
		HORIZONTAL_ALIGNMENT_RIGHT,
		106.0,
		11,
		title_color
	)
	for index in range(_sensors.size()):
		draw_string(
			font,
			_input_positions[index] + Vector2(8.0, 3.0),
			"I%02d" % index,
			HORIZONTAL_ALIGNMENT_LEFT,
			34.0,
			9,
			node_color
		)
	for index in range(_hidden_positions.size()):
		draw_string(
			font,
			_hidden_positions[index] + Vector2(9.0, 3.0),
			"H%d" % (index + 1),
			HORIZONTAL_ALIGNMENT_LEFT,
			32.0,
			9,
			node_color
		)
	for index in range(_output_positions.size()):
		draw_string(
			font,
			_output_positions[index] + Vector2(9.0, 3.0),
			"O%d" % index,
			HORIZONTAL_ALIGNMENT_LEFT,
			32.0,
			9,
			node_color
		)
	draw_string(
		font,
		Vector2(12.0, size.y - 12.0),
		"COLOR = WEIGHT SIGN  |  WIDTH = |WEIGHT|  |  BRIGHTNESS = |CONTRIBUTION|",
		HORIZONTAL_ALIGNMENT_LEFT,
		maxf(size.x - 24.0, 1.0),
		9,
		Color(0.58, 0.72, 0.72, 0.96)
	)

func _rebuild_visible_edges() -> void:
	_visible_edges.clear()
	_highlighted_hidden.clear()
	var hidden_edges: Array[Dictionary] = _build_output_edges()
	for edge: Dictionary in hidden_edges:
		if absf(float(edge.get("contribution", 0.0))) > 0.000001:
			_highlighted_hidden.append(int(edge.get("source", -1)))
	if show_all_edges:
		_visible_edges = _build_all_observed_edges()
		return

	_visible_edges.append_array(hidden_edges)
	var input_edges: Array[Dictionary] = _build_input_edges()
	input_edges.sort_custom(_edge_contribution_before)
	var added: int = 0
	for edge: Dictionary in input_edges:
		if not _highlighted_hidden.is_empty() \
		and not _highlighted_hidden.has(int(edge.get("target", -1))):
			continue
		_visible_edges.append(edge)
		added += 1
		if added >= maxi(top_k_edges, 0):
			break

func _build_all_observed_edges() -> Array[Dictionary]:
	var result: Array[Dictionary] = _build_input_edges()
	result.append_array(_build_output_edges(true))
	return result

func _build_input_edges() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var input_weights: Array = _network.get(
		"input_weights",
		[]
	) as Array
	for input_index in range(_sensors.size()):
		var input_entry: Dictionary = _sensors[input_index] as Dictionary
		var input_value: Variant = input_entry.get("value", null)
		if (
			not bool(input_entry.get("available", false))
			or not _is_finite_number(input_value)
		):
			continue
		for hidden_index in range(6):
			var weight_index: int = input_index * 6 + hidden_index
			var weight: Variant = (
				input_weights[weight_index]
				if weight_index < input_weights.size()
				else null
			)
			if not _is_finite_number(weight):
				continue
			result.append({
				"layer": "input",
				"source": input_index,
				"target": hidden_index,
				"source_value": float(input_value),
				"weight": float(weight),
				"contribution": float(input_value) * float(weight),
			})
	return result

func _build_output_edges(p_all_outputs: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var hidden: Array = _network.get("hidden", []) as Array
	var output_weights: Array = _network.get(
		"output_weights",
		[]
	) as Array
	for hidden_index in range(mini(hidden.size(), 6)):
		var hidden_entry: Dictionary = hidden[hidden_index] as Dictionary
		var hidden_value: Variant = hidden_entry.get("value", null)
		if (
			not bool(hidden_entry.get("available", false))
			or not _is_finite_number(hidden_value)
		):
			continue
		var output_start: int = 0 if p_all_outputs else selected_output_index
		var output_end: int = 4 if p_all_outputs else selected_output_index + 1
		for output_index in range(output_start, output_end):
			var weight_index: int = hidden_index * 4 + output_index
			var weight: Variant = (
				output_weights[weight_index]
				if weight_index < output_weights.size()
				else null
			)
			if not _is_finite_number(weight):
				continue
			result.append({
				"layer": "output",
				"source": hidden_index,
				"target": output_index,
				"source_value": float(hidden_value),
				"weight": float(weight),
				"contribution": float(hidden_value) * float(weight),
			})
	return result

func _sensor_label(p_index: int) -> String:
	if p_index >= 0 and p_index < _sensors.size():
		return "I%02d %s" % [
			p_index,
			str((_sensors[p_index] as Dictionary).get(
				"label",
				"sensor " + str(p_index)
			)),
		]
	return "I%02d" % p_index

func _edge_contribution_before(
	p_left: Variant,
	p_right: Variant
) -> bool:
	var left: Dictionary = p_left as Dictionary
	var right: Dictionary = p_right as Dictionary
	var left_value: float = absf(float(left.get("contribution", 0.0)))
	var right_value: float = absf(float(right.get("contribution", 0.0)))
	if not is_equal_approx(left_value, right_value):
		return left_value > right_value
	if int(left.get("target", 0)) != int(right.get("target", 0)):
		return int(left.get("target", 0)) < int(right.get("target", 0))
	return int(left.get("source", 0)) < int(right.get("source", 0))

func _entry_value_text(
	p_entry: Dictionary,
	p_decimals: int
) -> String:
	if not bool(p_entry.get("available", false)):
		return NeuralLabSnapshotScript.NO_OBSERVATION
	return NeuralLabSnapshotScript.format_number(
		p_entry.get("value", null),
		p_decimals
	)

func _is_finite_number(p_value: Variant) -> bool:
	return (
		(p_value is int or p_value is float)
		and is_finite(float(p_value))
	)
