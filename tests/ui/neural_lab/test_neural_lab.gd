extends SceneTree

const NeuralLabScript = preload("res://src/ui/neural_lab/neural_lab.gd")
const NeuralLabNetworkViewScript = preload(
	"res://src/ui/neural_lab/neural_lab_network_view.gd"
)
const NeuralLabSnapshotScript = preload(
	"res://src/ui/neural_lab/neural_lab_snapshot.gd"
)
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const FixtureScript = preload(
	"res://tests/ui/neural_lab/neural_lab_fixture.gd"
)

const TEST_SIZES: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1920, 1080),
	Vector2i(2560, 1080),
]

var _passed: int = 0
var _failures: int = 0
var _opened_signals: int = 0
var _closed_signals: int = 0
var _step_signals: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	await process_frame
	await _test_snapshot_contract()
	await _test_unavailable_contract()
	await _test_read_only_and_truthful_text()
	await _test_pause_focus_and_close_semantics()
	await _test_network_inspection()
	for size: Vector2i in TEST_SIZES:
		await _test_layout_at(size)
	print("Neural Lab: %d passed, %d failures" % [_passed, _failures])
	quit(1 if _failures > 0 else 0)

func _test_snapshot_contract() -> void:
	var snapshot: Dictionary = FixtureScript.build_snapshot()
	var sensors: Array = snapshot.get("sensors", []) as Array
	var outputs: Array = (
		(snapshot.get("network", {}) as Dictionary).get("outputs", [])
	) as Array
	check(sensors.size() == 16, "snapshot contains exactly 16 sensors")
	var expected_labels: Array[String] = [
		"Energy",
		"Hunger",
		"Thirst",
		"Tiredness",
		"Mood",
		"Anxiety",
		"Disease",
		"Age fraction",
		"Food direction X",
		"Food direction Y",
		"Food proximity",
		"Water direction X",
		"Water direction Y",
		"Water proximity",
		"Shelter",
		"Partner",
	]
	for index in range(expected_labels.size()):
		var sensor: Dictionary = sensors[index] as Dictionary
		check(
			int(sensor.get("index", -1)) == index
				and str(sensor.get("label", "")) == expected_labels[index],
			"sensor order " + str(index) + " is " + expected_labels[index]
		)
		check(
			bool(sensor.get("available", false))
				and sensor.get("value", null) != null,
			"fixture sensor " + str(index) + " is observed"
		)
	check(outputs.size() == 4, "snapshot contains exactly 4 outputs")
	check(
		str((outputs[2] as Dictionary).get("mechanics_status", ""))
			== "computed / not yet active",
		"rest modulation is explicitly inactive"
	)
	check(
		str((outputs[3] as Dictionary).get("mechanics_status", ""))
			== "computed / not yet active",
		"social modulation is explicitly inactive"
	)
	var decision: Dictionary = snapshot.get("decision", {}) as Dictionary
	check(
		str(decision.get("chooser", "")) == "Utility AI",
		"Utility AI is recorded as chooser"
	)
	check(
		str(decision.get("network_role", "")).find(
			"not the top-level chooser"
		) >= 0,
		"snapshot separates network role from Utility chooser"
	)
	check(
		str(snapshot.get("summary", ""))
			== "Selected SEEK_WATER 0.82; path targets shore; "
			+ "neural vector -0.31,0.74 modulates travel; "
			+ "memory confidence 0.68.",
		"compact summary is deterministic and trace-derived"
	)

func _test_unavailable_contract() -> void:
	var viewport: SubViewport = _new_viewport(Vector2i(1280, 720))
	var lab: NeuralLabScript = NeuralLabScript.new()
	viewport.add_child(lab)
	await process_frame
	await process_frame

	var empty_snapshot: Dictionary = NeuralLabSnapshotScript.from_creature(
		null
	)
	var sensors: Array = empty_snapshot.get("sensors", []) as Array
	var first: Dictionary = sensors[0] as Dictionary
	check(
		not bool(first.get("available", false))
			and first.get("value", null) == null,
		"missing sensor uses null instead of a fabricated zero"
	)
	var hidden: Array = (
		empty_snapshot.get("network", {}) as Dictionary
	).get("hidden", []) as Array
	check(
		not bool((hidden[0] as Dictionary).get("available", false))
			and (hidden[0] as Dictionary).get("value", null) == null,
		"missing hidden activation is not fabricated"
	)
	lab.open_snapshot(empty_snapshot)
	await process_frame
	await process_frame
	var sensor_label: Label = lab.find_child(
		"Sensor00Label",
		true,
		false
	) as Label
	var contribution_label: Label = lab.find_child(
		"NetworkContributionDetails",
		true,
		false
	) as Label
	check(
		sensor_label.text.find("= no observation") >= 0,
		"unavailable sensor renders no observation"
	)
	check(
		contribution_label.text.find("no observation") >= 0,
		"unavailable network contributions render no observation"
	)
	check(
		lab.get_summary_text().find("no observation") >= 0,
		"unavailable summary explicitly marks missing data"
	)
	check(
		(lab.find_child(
			"EvolutionAvailability",
			true,
			false
		) as Label).text.find("not yet implemented") >= 0,
		"unimplemented personality and swim data is explicit"
	)
	lab.close_lab()
	_free_viewport(viewport)
	await process_frame

func _test_read_only_and_truthful_text() -> void:
	var viewport: SubViewport = _new_viewport(Vector2i(1280, 720))
	var creature: CreatureStateScript = FixtureScript.build_creature()
	creature.genome.phenotype = null
	var before_observations: PackedFloat32Array = creature.observations.duplicate()
	var before_decision: Vector4 = creature.neural_decision
	var before_weights: PackedFloat32Array = creature.genome.input_weights.duplicate()
	var snapshot: Dictionary = NeuralLabSnapshotScript.from_creature(
		creature,
		FixtureScript.build_trace()
	)
	var lab: NeuralLabScript = NeuralLabScript.new()
	viewport.add_child(lab)
	await process_frame
	lab.open_snapshot(snapshot)
	await process_frame
	await process_frame

	check(
		creature.observations == before_observations
			and creature.neural_decision == before_decision
			and creature.genome.input_weights == before_weights
			and creature.genome.phenotype == null,
		"snapshot and lab never mutate creature, neural state or genome"
	)

	var expected_sensor_terms: Array[String] = [
		"Energy",
		"Hunger",
		"Thirst",
		"Tiredness",
		"Mood",
		"Anxiety",
		"Disease",
		"Age fraction",
		"Food direction X",
		"Food direction Y",
		"Food proximity",
		"Water direction X",
		"Water direction Y",
		"Water proximity",
		"Shelter",
		"Partner",
	]
	for index in range(expected_sensor_terms.size()):
		var label: Label = lab.find_child(
			"Sensor%02dLabel" % index,
			true,
			false
		) as Label
		check(
			label != null and label.text.find(expected_sensor_terms[index]) >= 0,
			"sensor label " + str(index) + " is named and explained"
		)

	var choice_label: Label = lab.find_child(
		"UtilityChoiceLabel",
		true,
		false
	) as Label
	var network_role: Label = lab.find_child(
		"NeuralNetworkRole",
		true,
		false
	) as Label
	check(
		choice_label.text.find("Utility AI is the top-level") >= 0,
		"Utility panel identifies Utility AI as chooser"
	)
	check(
		network_role.text.find("not the Utility AI chooser") >= 0,
		"network panel explicitly denies top-level chooser role"
	)
	var output_text: Label = lab.find_child(
		"NeuralOutputSemantics",
		true,
		false
	) as Label
	check(
		output_text.text.find(
			"Rest modulation = 0.630 [0..1] — computed / not yet active"
		) >= 0,
		"rest output has computed/not-active label"
	)
	check(
		output_text.text.find(
			"Social modulation = 0.440 [0..1] — computed / not yet active"
		) >= 0,
		"social output has computed/not-active label"
	)
	var memory_separator: Label = lab.find_child(
		"MemoryEvolutionSeparation",
		true,
		false
	) as Label
	check(
		memory_separator.text.find("not the same as inherited neural evolution") >= 0,
		"lifetime memory and neural evolution are explicitly separated"
	)
	check(
		(lab.find_child(
			"TerritorySummary",
			true,
			false
		) as Label).text.find("western basin") >= 0,
		"familiar place trace is displayed from supplied fields"
	)
	check(
		(lab.find_child(
			"RecentHabits",
			true,
			false
		) as Label).text.find("returns to the western basin") >= 0,
		"recent habits are displayed only when supplied"
	)
	check(
		(lab.find_child(
			"ParentDifferences",
			true,
			false
		) as Label).text.find("Parent ID 24") >= 0,
		"supplied parent differences are displayed"
	)
	lab.close_lab()
	_free_viewport(viewport)
	await process_frame

func _test_pause_focus_and_close_semantics() -> void:
	var viewport: SubViewport = _new_viewport(Vector2i(1280, 720))
	var underneath := Button.new()
	underneath.name = "UnderlyingButton"
	underneath.text = "World control"
	underneath.focus_mode = Control.FOCUS_ALL
	underneath.position = Vector2(20.0, 20.0)
	underneath.custom_minimum_size = Vector2(180.0, 40.0)
	viewport.add_child(underneath)
	var lab: NeuralLabScript = NeuralLabScript.new()
	viewport.add_child(lab)
	_opened_signals = 0
	_closed_signals = 0
	_step_signals = 0
	lab.lab_opened.connect(_on_lab_opened)
	lab.lab_closed.connect(_on_lab_closed)
	lab.step_requested.connect(_on_step_requested)
	await process_frame
	await process_frame
	underneath.grab_focus()
	check(
		viewport.gui_get_focus_owner() == underneath,
		"underlying control starts with focus"
	)

	lab.open_snapshot(FixtureScript.build_snapshot())
	await process_frame
	await process_frame
	check(_opened_signals == 1, "lab_opened requests pause exactly once")
	check(_closed_signals == 0, "lab_closed is not emitted on open")
	check(not paused, "component requests pause but does not mutate SceneTree.paused")
	check(
		lab.is_pause_requested() and lab.is_lab_open(),
		"pause request remains visible while the lab is open"
	)
	check(lab.is_focus_inside_lab(), "lab receives focus on open")
	check(
		underneath.focus_behavior_recursive
			== Control.FOCUS_BEHAVIOR_DISABLED,
		"screen below loses keyboard focus while lab is topmost"
	)
	check(
		underneath.mouse_behavior_recursive
			== Control.MOUSE_BEHAVIOR_DISABLED,
		"screen below loses mouse input while lab is topmost"
	)
	check(
		(lab.find_child("NeuralLabBackdrop", true, false) as Control).mouse_filter
			== Control.MOUSE_FILTER_STOP,
		"full-screen backdrop owns mouse input"
	)

	var step_button: Button = lab.find_child(
		"StepButton",
		true,
		false
	) as Button
	check(step_button.disabled, "step control is opt-in and disabled initially")
	step_button.pressed.emit()
	check(_step_signals == 0, "disabled step emits no automatic request")
	lab.set_step_enabled(true)
	step_button.pressed.emit()
	check(_step_signals == 1, "enabled step emits one explicit request")

	for iteration in range(12):
		lab.cycle_focus(iteration >= 6)
		check(
			lab.is_focus_inside_lab(),
			"focus remains trapped during cycle " + str(iteration)
		)

	var cancel_event := InputEventAction.new()
	cancel_event.action = &"ui_cancel"
	cancel_event.pressed = true
	lab._input(cancel_event)
	await process_frame
	check(_closed_signals == 1, "Back/Escape emits lab_closed exactly once")
	check(not lab.is_lab_open(), "Back/Escape closes the lab")
	check(
		viewport.gui_get_focus_owner() == underneath,
		"close restores previous focus"
	)
	check(
		underneath.focus_behavior_recursive
			== Control.FOCUS_BEHAVIOR_INHERITED,
		"close restores keyboard input behavior"
	)
	check(
		underneath.mouse_behavior_recursive
			== Control.MOUSE_BEHAVIOR_INHERITED,
		"close restores mouse input behavior"
	)
	lab.close_lab()
	check(
		_closed_signals == 1,
		"second close is ignored and does not duplicate the signal"
	)
	_free_viewport(viewport)
	await process_frame

func _test_network_inspection() -> void:
	var viewport: SubViewport = _new_viewport(Vector2i(1920, 1080))
	var lab: NeuralLabScript = NeuralLabScript.new()
	viewport.add_child(lab)
	await process_frame
	lab.open_snapshot(FixtureScript.build_snapshot())
	await process_frame
	await process_frame
	var network: NeuralLabNetworkViewScript = lab.find_child(
		"NeuralLabNetworkView",
		true,
		false
	) as NeuralLabNetworkViewScript
	check(network != null, "network inspection view exists")
	check(
		network.get_visible_node_counts() == Vector3i(16, 6, 4),
		"all sensor, hidden and output nodes remain visible"
	)
	check(
		network.get_visible_edge_count() <= 18,
		"dense edges are filtered to selected output and top-K inputs by default"
	)
	check(
		network.get_highlighted_hidden_indices().size() > 0,
		"selected output highlights contributing hidden nodes"
	)
	var default_text: String = network.get_contribution_text()
	check(
		default_text.find("Hidden -> output") >= 0
			and default_text.find("activation x output weight = contribution") >= 0,
		"selected output shows hidden*output_weight arithmetic"
	)
	check(
		default_text.find("input x weight = contribution") >= 0,
		"selected output inspection shows actual input*weight arithmetic"
	)
	check(
		default_text.find("color = sign") >= 0
			and default_text.find("line width = |weight|") >= 0
			and default_text.find("brightness = |contribution|") >= 0,
		"weight sign, weight magnitude and contribution remain distinct"
	)
	lab.select_output(2)
	check(
		network.get_selected_output_index() == 2,
		"output selection is applied"
	)
	check(
		network.get_contribution_text().find("REST MODULATION") >= 0,
		"output selection updates detailed arithmetic"
	)
	network.set_show_all_edges(true)
	check(
		network.get_visible_edge_count() > 18,
		"all-edge display is an explicit opt-in"
	)
	network.set_show_all_edges(false)
	check(
		network.get_visible_edge_count() <= 18,
		"filtered edge display is restored"
	)
	lab.close_lab()
	_free_viewport(viewport)
	await process_frame

func _test_layout_at(p_size: Vector2i) -> void:
	var viewport: SubViewport = _new_viewport(p_size)
	var lab: NeuralLabScript = NeuralLabScript.new()
	viewport.add_child(lab)
	await process_frame
	await process_frame
	lab.open_snapshot(FixtureScript.build_snapshot())
	await process_frame
	await process_frame

	var screen: Rect2 = Rect2(Vector2.ZERO, Vector2(p_size))
	check(
		lab.get_global_rect().encloses(screen),
		"lab root is full-screen at " + str(p_size)
	)
	var backdrop: Control = lab.find_child(
		"NeuralLabBackdrop",
		true,
		false
	) as Control
	check(
		backdrop != null and backdrop.get_global_rect().encloses(screen),
		"modal backdrop is full-screen at " + str(p_size)
	)
	var shell: Control = lab.find_child(
		"NeuralLabShell",
		true,
		false
	) as Control
	check(
		shell != null
			and screen.encloses(shell.get_global_rect())
			and shell.get_global_rect().position.x >= 12.0
			and shell.get_global_rect().position.y >= 12.0,
		"modal shell stays inside safe bounds at " + str(p_size)
			+ " (shell min " + str(shell.get_combined_minimum_size())
			+ ", outer min " + str(
				(lab.find_child(
					"NeuralLabOuterMargin",
					true,
					false
				) as Control).get_combined_minimum_size()
			) + ")"
	)
	check(
		lab.mouse_filter == Control.MOUSE_FILTER_STOP
			and lab.find_child(
				"NeuralLabBackdrop",
				true,
				false
			).mouse_filter == Control.MOUSE_FILTER_STOP,
		"modal root and backdrop own top-screen input at " + str(p_size)
	)
	var tabs: TabContainer = lab.find_child(
		"NeuralLabTabs",
		true,
		false
	) as TabContainer
	for tab_index in range(3):
		tabs.current_tab = tab_index
		await process_frame
		await process_frame
		check(
			lab.is_focus_inside_lab(),
			"focus remains inside tab " + str(tab_index) + " at " + str(p_size)
		)
		_check_visible_bounds(lab, screen, str(p_size) + " tab " + str(tab_index))

	lab.close_lab()
	_free_viewport(viewport)
	await process_frame

func _check_visible_bounds(
	p_lab: NeuralLabScript,
	p_screen: Rect2,
	p_label: String
) -> void:
	for node in p_lab.find_children("*", "Control", true, false):
		var control: Control = node as Control
		if not control.is_visible_in_tree():
			continue
		if _has_scroll_container_ancestor(control, p_lab):
			continue
		var rect: Rect2 = control.get_global_rect()
		if rect.size.x <= 0.0 or rect.size.y <= 0.0:
			continue
		var outside: bool = (
			rect.position.x < -1.0
			or rect.position.y < -1.0
			or rect.end.x > p_screen.end.x + 1.0
			or rect.end.y > p_screen.end.y + 1.0
		)
		check(
			not outside,
			p_label + " keeps " + str(p_lab.get_path_to(control))
				+ " on-screen (rect " + str(rect) + ")"
		)

func _has_scroll_container_ancestor(
	p_control: Control,
	p_stop: Node
) -> bool:
	var parent: Node = p_control.get_parent()
	while parent != null and parent != p_stop:
		if parent is ScrollContainer:
			return true
		parent = parent.get_parent()
	return false

func _new_viewport(p_size: Vector2i) -> SubViewport:
	var viewport := SubViewport.new()
	viewport.name = "NeuralLabViewport" + str(p_size.x) + "x" + str(p_size.y)
	viewport.size = p_size
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	return viewport

func _free_viewport(p_viewport: SubViewport) -> void:
	if is_instance_valid(p_viewport):
		p_viewport.free()

func _on_lab_opened() -> void:
	_opened_signals += 1

func _on_lab_closed() -> void:
	_closed_signals += 1

func _on_step_requested() -> void:
	_step_signals += 1

func check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
	else:
		_failures += 1
		push_error("FAIL: " + p_label)
