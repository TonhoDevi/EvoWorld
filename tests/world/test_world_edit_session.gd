extends SceneTree

const SimulationCoreScript = preload("res://src/core/simulation_core.gd")
const WorldEditSessionScript = preload("res://src/world/world_edit_session.gd")
const TerraformCommandScript = preload("res://src/godmode/terraform_command.gd")
const WaterCommandScript = preload("res://src/godmode/water_command.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	_test_transaction()
	_test_cancel_restores_running_state()
	_test_apply_relocates_blocked_body()
	print(
		"World edit transaction: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		return
	_failures += 1
	push_error("FAIL: " + p_label)

func _core() -> SimulationCoreScript:
	return SimulationCoreScript.new(4242, 24, 24, 4, 20, "temperate", 180.0)

func _land_cell(p_core: SimulationCoreScript) -> Vector2i:
	for y in range(2, p_core.world.height - 2):
		for x in range(2, p_core.world.width - 2):
			if p_core.world.is_walkable_at(x, y):
				return Vector2i(x, y)
	return Vector2i(-1, -1)

func _test_transaction() -> void:
	var core: SimulationCoreScript = _core()
	var cell: Vector2i = _land_cell(core)
	var index: int = core.world.index_at(cell.x, cell.y)
	var original_height: float = core.world.height_field[index]
	var session: WorldEditSessionScript = WorldEditSessionScript.new()
	core.set_running(true)
	_check(session.begin(core), "edit session clones the world")
	_check(not core.is_running(), "entering edit mode pauses simulation")
	_check(
		session.queue(
			TerraformCommandScript.raise_area(
				Rect2i(cell, Vector2i.ONE),
				0.1,
				1
			)
		),
		"edit accepts a terrain command"
	)
	_check(
		is_equal_approx(core.world.height_field[index], original_height),
		"pending edit does not mutate the running world"
	)
	_check(session.apply(core) != null, "Apply executes the queued transaction once")
	_check(
		core.world.height_field[index] > original_height,
		"Apply installs the edited terrain"
	)
	session.finish(core)
	_check(core.is_running(), "Apply restores the previous running state")

func _test_cancel_restores_running_state() -> void:
	var core: SimulationCoreScript = _core()
	var cell: Vector2i = _land_cell(core)
	var index: int = core.world.index_at(cell.x, cell.y)
	var original_height: float = core.world.height_field[index]
	var session: WorldEditSessionScript = WorldEditSessionScript.new()
	core.set_running(false)
	_check(session.begin(core), "paused world enters an edit transaction")
	session.queue(
		TerraformCommandScript.lower_area(
			Rect2i(cell, Vector2i.ONE),
			0.1,
			2
		)
	)
	session.cancel(core)
	_check(
		is_equal_approx(core.world.height_field[index], original_height),
		"Cancel preserves the original terrain"
	)
	_check(not core.is_running(), "Cancel preserves an originally paused clock")

func _test_apply_relocates_blocked_body() -> void:
	var core: SimulationCoreScript = _core()
	var creature = core.creatures.creatures[0]
	var cell: Vector2i = Vector2i(
		floori(creature.position.x),
		floori(creature.position.y)
	)
	var session: WorldEditSessionScript = WorldEditSessionScript.new()
	_check(session.begin(core), "blocking edit starts from the live world")
	session.queue(WaterCommandScript.add_at(cell, 100.0, 3))
	_check(session.apply(core) != null, "water edit applies to the working world")
	_check(
		core.world.is_walkable_at_position(creature.position),
		"blocked creature is moved to valid neighboring land once"
	)
	session.finish(core)

