extends Node3D

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const IsometricWorldViewScript = preload("res://src/rendering/isometric_world_view.gd")

var _world: WorldGridScript = null
var _creatures: CreatureSystemScript = null
var _view: IsometricWorldViewScript = null

func _ready() -> void:
	_world = WorldGridScript.new(48, 48, 4242, "temperate")
	_creatures = CreatureSystemScript.new(4242, 45, 180)
	_creatures.spawn_initial_population(_world, 45)
	_view = IsometricWorldViewScript.new()
	add_child(_view)
	_view.set_world(_world, _creatures)
