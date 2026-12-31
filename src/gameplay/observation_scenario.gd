class_name ObservationScenario
extends RefCounted

const WorldGridScript = preload("res://src/world/world_grid.gd")
const CreatureSystemScript = preload("res://src/creatures/creature_system.gd")
const CreatureStateScript = preload("res://src/creatures/creature_state.gd")

const PAIR_COUNT: int = 4
const POPULATION: int = PAIR_COUNT * 2
const NEIGHBORS: Array[Vector2i] = [
	Vector2i.RIGHT,
	Vector2i.DOWN,
	Vector2i.LEFT,
	Vector2i.UP,
]

static func arrange_four_pairs(
	p_world: WorldGridScript,
	p_creatures: CreatureSystemScript
) -> Dictionary:
	return arrange_pairs(p_world, p_creatures, PAIR_COUNT)

# Generaliza o arranjo: 1 par (Fundação) ou 4 pares (Quatro Pares).
static func arrange_pairs(
	p_world: WorldGridScript,
	p_creatures: CreatureSystemScript,
	p_pair_count: int
) -> Dictionary:
	var result: Dictionary = {
		"ok": false,
		"pairs": [],
		"pair_distance": 0.0,
	}
	if p_pair_count != 1 and p_pair_count != PAIR_COUNT:
		return result
	var population: int = p_pair_count * 2
	if (
		p_world == null
		or p_creatures == null
		or p_creatures.creatures.size() < population
	):
		return result

	var members: Array[CreatureStateScript] = []
	for creature: CreatureStateScript in p_creatures.creatures:
		if creature.alive:
			members.append(creature)
		if members.size() == population:
			break
	if members.size() < population:
		return result

	var anchors: Array[Vector2i] = [
		Vector2i(p_world.width * 0.34, p_world.height * 0.38),
		Vector2i(p_world.width * 0.66, p_world.height * 0.38),
		Vector2i(p_world.width * 0.36, p_world.height * 0.64),
		Vector2i(p_world.width * 0.64, p_world.height * 0.64),
	]
	if p_pair_count == 1:
		anchors = [Vector2i(p_world.width * 0.5, p_world.height * 0.5)]
	var occupied: Dictionary = {}
	var pairs: Array[Dictionary] = []
	var distance_sum: float = 0.0
	for pair_index in range(p_pair_count):
		var pair_cells: Array[Vector2i] = _find_pair_cells(
			p_world,
			anchors[pair_index],
			occupied
		)
		if pair_cells.size() != 2:
			return result
		var first_index: int = pair_index * 2
		var second_index: int = first_index + 1
		var first: CreatureStateScript = members[first_index]
		var second: CreatureStateScript = members[second_index]
		if (
			not p_creatures.relocate(p_world, first.id, pair_cells[0])
			or not p_creatures.relocate(p_world, second.id, pair_cells[1])
		):
			return result
		first.genome.sex = 0.0
		second.genome.sex = 1.0
		_prepare_member(first, pair_index, false)
		_prepare_member(second, pair_index, true)
		occupied[pair_cells[0]] = true
		occupied[pair_cells[1]] = true
		_supply_pair(p_world, pair_cells)
		var distance: float = first.position.distance_to(second.position)
		distance_sum += distance
		pairs.append({
			"a": first.id,
			"b": second.id,
			"cells": pair_cells.duplicate(),
			"distance": distance,
		})

	result.ok = true
	result.pairs = pairs
	result.pair_distance = distance_sum / float(p_pair_count)
	return result

static func _prepare_member(
	p_creature: CreatureStateScript,
	p_pair_index: int,
	p_second: bool
) -> void:
	p_creature.age = 14.0 + float(p_pair_index) * 0.35
	p_creature.energy = 88.0 - float(p_pair_index) * 2.0
	p_creature.hunger = 6.0 + (2.0 if p_second else 0.0)
	p_creature.thirst = 6.0 + float(p_pair_index)
	p_creature.tiredness = 5.0 + float(p_pair_index)
	p_creature.anxiety = 0.12 + float(p_pair_index) * 0.025
	p_creature.reproduction_cooldown = 8.0
	p_creature.current_goal = 0
	p_creature.current_action = 0
	p_creature.behavior_reevaluation_remaining = 0.0
	p_creature.behavior_target_available = false
	p_creature.behavior_target_creature_id = -1
	p_creature.last_movement = Vector2.ZERO

static func _supply_pair(
	p_world: WorldGridScript,
	p_cells: Array[Vector2i]
) -> void:
	for cell: Vector2i in p_cells:
		p_world.add_food_at(cell.x, cell.y, 0.8)
	var origin: Vector2i = p_cells[0]
	for radius in range(1, 4):
		for y in range(origin.y - radius, origin.y + radius + 1):
			for x in range(origin.x - radius, origin.x + radius + 1):
				var water_cell: Vector2i = Vector2i(x, y)
				if water_cell in p_cells or not p_world.is_walkable_at(x, y):
					continue
				p_world.set_water_at(x, y, 55.0)
				return

static func _find_pair_cells(
	p_world: WorldGridScript,
	p_anchor: Vector2i,
	p_occupied: Dictionary
) -> Array[Vector2i]:
	var best: Array[Vector2i] = []
	var best_score: float = -INF
	for radius in range(0, maxi(p_world.width, p_world.height)):
		for y in range(p_anchor.y - radius, p_anchor.y + radius + 1):
			for x in range(p_anchor.x - radius, p_anchor.x + radius + 1):
				var first: Vector2i = Vector2i(x, y)
				if not _candidate_cell(p_world, first, p_occupied):
					continue
				for offset: Vector2i in NEIGHBORS:
					var second: Vector2i = first + offset
					if not _candidate_cell(p_world, second, p_occupied):
						continue
					var distance_to_anchor: float = (
						Vector2(first).distance_to(Vector2(p_anchor))
					)
					var score: float = (
						minf(
							p_world.get_capacity_at(first.x, first.y),
							p_world.get_capacity_at(second.x, second.y)
						)
						- distance_to_anchor * 0.015
					)
					if score > best_score:
						best_score = score
						best = [first, second]
		if not best.is_empty():
			return best
	return best

static func _candidate_cell(
	p_world: WorldGridScript,
	p_cell: Vector2i,
	p_occupied: Dictionary
) -> bool:
	return (
		p_world.is_walkable_at(p_cell.x, p_cell.y)
		and p_world.get_terrain_at(p_cell.x, p_cell.y) != WorldGridScript.TerrainType.BEACH
		and not p_occupied.has(p_cell)
		and p_world.get_slope_at_position(Vector2(p_cell) + Vector2(0.5, 0.5)) <= 0.17
		and p_world.get_capacity_at(p_cell.x, p_cell.y) >= 0.2
	)

