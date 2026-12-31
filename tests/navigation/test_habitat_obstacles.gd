extends SceneTree

const WorldGridScript = preload("res://src/world/world_grid.gd")
const HabitatLayoutScript = preload("res://src/world/habitat_layout.gd")
const NavigationGridScript = preload("res://src/navigation/navigation_grid.gd")
const WaterTraversalProfileScript = preload("res://src/navigation/water_traversal_profile.gd")

var _passed: int = 0
var _failures: int = 0

func _initialize() -> void:
	var world: WorldGridScript = WorldGridScript.new(48, 48, 4242, "temperate")
	var solid: Dictionary = {}
	var non_solid: Dictionary = {}
	for placement: Dictionary in world.habitat_layout.placements:
		if HabitatLayoutScript.is_solid_kind(int(placement.kind)):
			solid[Vector2i(int(placement.x), int(placement.y))] = placement
		else:
			non_solid[Vector2i(int(placement.x), int(placement.y))] = placement

	_check(not solid.is_empty(), "the shared habitat layout contains solid trees or rocks")
	_check(not non_solid.is_empty(), "the shared habitat layout retains passable plants")
	var navigation := NavigationGridScript.new(world)
	for cell: Vector2i in solid:
		_check(
			world.is_habitat_blocked(world.index_at(cell.x, cell.y)),
			"solid habitat marks its ecological cell"
		)
		_check(
			navigation.get_blocked_reason(cell.x, cell.y, 0.0)
			== NavigationGridScript.BlockedReason.HABITAT_BLOCKED,
			"navigation exposes habitat as an explicit blocked reason"
		)
		_check(
			not navigation.is_traversable(cell.x, cell.y, 0.0),
			"creature traversal cannot enter a solid tree or rock"
		)
		break
	for cell: Vector2i in non_solid:
		if world.get_terrain_at(cell.x, cell.y) == WorldGridScript.TerrainType.FRESH_WATER:
			continue
		_check(
			not world.is_habitat_blocked(world.index_at(cell.x, cell.y)),
			"grass, flowers and reeds do not create invisible walls"
		)
		break

	_check(
		world.habitat_layout.kind_at(world, 0, 0)
		== HabitatLayoutScript.kind_at(world, 0, 0),
		"visual and navigation habitat use the same deterministic classifier"
	)
	print(
		"Habitat obstacle contract: %d passed, %d failures"
		% [_passed, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		_passed += 1
		return
	_failures += 1
	push_error("FAIL: " + p_label)

