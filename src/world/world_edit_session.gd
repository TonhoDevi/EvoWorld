class_name WorldEditSession
extends RefCounted

const WorldSaveStateScript = preload("res://src/save/world_save_state.gd")
const WorldGridScript = preload("res://src/world/world_grid.gd")
const GodCommandExecutorScript = preload("res://src/godmode/god_command_executor.gd")
const GodCommandScript = preload("res://src/godmode/god_command.gd")
const GodCommandResultScript = preload("res://src/godmode/god_command_result.gd")

var working_world: WorldGridScript = null
var was_running: bool = false
var pending_commands: Array[GodCommandScript] = []
var last_error: String = ""

func begin(p_core: Variant) -> bool:
	last_error = ""
	pending_commands.clear()
	working_world = null
	if p_core == null or p_core.world == null:
		last_error = "missing_world"
		return false
	was_running = p_core.is_running()
	p_core.set_running(false)
	working_world = WorldGridScript.new(
		p_core.world.width,
		p_core.world.height,
		p_core.seed,
		str(p_core.world.preset_name)
	)
	var snapshot: Dictionary = WorldSaveStateScript.capture(p_core.world)
	if not WorldSaveStateScript.restore(working_world, snapshot):
		last_error = "failed_to_clone_world"
		working_world = null
		p_core.set_running(was_running)
		return false
	return true

func queue(p_command: GodCommandScript) -> bool:
	if working_world == null or p_command == null:
		last_error = "editor_not_active"
		return false
	pending_commands.append(p_command)
	return true

func apply(p_core: Variant) -> GodCommandResultScript:
	if (
		p_core == null
		or working_world == null
		or pending_commands.is_empty()
	):
		last_error = "no_pending_edits"
		return null
	var executor: GodCommandExecutorScript = GodCommandExecutorScript.new()
	var last_result: GodCommandResultScript = null
	for command: GodCommandScript in pending_commands:
		last_result = executor.apply(
			command,
			{
				"world": working_world,
				"creatures": p_core.creatures,
				"day_cycle": p_core.day_cycle,
			}
		)
		if last_result == null or not last_result.is_applied():
			last_error = "edit_command_rejected"
			return null
	working_world.recompute_biome_fields()
	p_core.world = working_world
	p_core.creatures.configure_for_world(p_core.world)
	p_core.creatures.invalidate_navigation_index()
	_relocate_blocked_creatures(p_core)
	pending_commands.clear()
	return last_result

func cancel(p_core: Variant) -> void:
	pending_commands.clear()
	working_world = null
	if p_core != null:
		p_core.set_running(was_running)

func finish(p_core: Variant) -> void:
	working_world = null
	if p_core != null:
		p_core.set_running(was_running)

func pending_count() -> int:
	return pending_commands.size()

func _relocate_blocked_creatures(p_core: Variant) -> void:
	if p_core == null or p_core.world == null or p_core.creatures == null:
		return
	for creature in p_core.creatures.creatures:
		if not creature.alive or p_core.world.is_walkable_at_position(creature.position):
			continue
		var center: Vector2i = Vector2i(
			floori(creature.position.x),
			floori(creature.position.y)
		)
		var replacement: Vector2i = Vector2i(-1, -1)
		var replacement_distance: float = INF
		for radius in range(1, 7):
			for y in range(center.y - radius, center.y + radius + 1):
				for x in range(center.x - radius, center.x + radius + 1):
					if not p_core.world.is_walkable_at(x, y):
						continue
					var cell: Vector2i = Vector2i(x, y)
					var distance: float = Vector2(cell).distance_to(Vector2(center))
					if distance < replacement_distance:
						replacement = cell
						replacement_distance = distance
			if replacement != Vector2i(-1, -1):
				break
		if replacement != Vector2i(-1, -1):
			p_core.creatures.relocate(p_core.world, creature.id, replacement)

