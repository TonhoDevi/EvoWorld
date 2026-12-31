class_name HabitatLayout
extends RefCounted

const VegetationProfile = preload("res://src/world/recipes/vegetation_profile.gd")

const HABITAT_NONE: int = -1
const HABITAT_GRASS: int = 0
const HABITAT_BUSH: int = 1
const HABITAT_TREE: int = 2
const HABITAT_FOOD: int = 3
const HABITAT_DRY: int = 4
const HABITAT_PINE: int = 5
const HABITAT_ACACIA: int = 6
const HABITAT_REEDS: int = 7
const HABITAT_ROCK: int = 8
const HABITAT_CACTUS: int = 9
const DEFAULT_MAX_INSTANCES: int = 560

var placements: Array[Dictionary] = []
var blocked_cells: PackedByteArray = PackedByteArray()
var revision: int = 0

func clear_blocks() -> void:
	blocked_cells.fill(0)
	revision += 1

func rebuild(p_world: Variant, p_max_instances: int = DEFAULT_MAX_INSTANCES) -> bool:
	if p_world == null:
		placements.clear()
		blocked_cells.clear()
		return false
	var candidates: Array[Dictionary] = []
	for y in range(int(p_world.height)):
		for x in range(int(p_world.width)):
			var kind: int = kind_at(p_world, x, y)
			if kind >= 0:
				candidates.append({
					"x": x,
					"y": y,
					"kind": kind,
				})

	placements.clear()
	blocked_cells.resize(int(p_world.width) * int(p_world.height))
	blocked_cells.fill(0)
	var ratio: float = minf(
		1.0,
		float(maxi(p_max_instances, 0)) / maxf(float(candidates.size()), 1.0)
	)
	for candidate: Dictionary in candidates:
		var x: int = int(candidate.x)
		var y: int = int(candidate.y)
		if _hash_unit(x, y, 0x42F58D7B) >= ratio:
			continue
		if placements.size() >= maxi(p_max_instances, 0):
			break
		var kind: int = int(candidate.kind)
		var jitter: Vector2 = Vector2(
			_hash_unit(x, y, 0x18B73D4F),
			_hash_unit(x, y, 0x62A95B31)
		)
		placements.append({
			"x": x,
			"y": y,
			"kind": kind,
			"position": Vector2(x, y) + Vector2.ONE * 0.17 + jitter * 0.66,
			"scale": scale_for(kind, x, y),
			"yaw": _hash_unit(x, y, 0x3C6EF372) * TAU,
		})
		if is_solid_kind(kind):
			blocked_cells[y * int(p_world.width) + x] = 1
	revision += 1
	return true

func is_blocked_at(p_x: int, p_y: int, p_width: int) -> bool:
	var index: int = p_y * p_width + p_x
	return index >= 0 and index < blocked_cells.size() and blocked_cells[index] != 0

static func is_solid_kind(p_kind: int) -> bool:
	return p_kind in [
		HABITAT_TREE,
		HABITAT_PINE,
		HABITAT_ACACIA,
		HABITAT_ROCK,
	]

static func kind_at(p_world: Variant, p_x: int, p_y: int) -> int:
	return VegetationProfile.apply(_base_kind_at(p_world, p_x, p_y), p_world, p_x, p_y)

static func _base_kind_at(p_world: Variant, p_x: int, p_y: int) -> int:
	var terrain_type: int = int(p_world.get_terrain_at(p_x, p_y))
	if (
		terrain_type == int(p_world.TerrainType.OCEAN)
		or terrain_type == int(p_world.TerrainType.FRESH_WATER)
	):
		return HABITAT_NONE

	var roll: float = _hash_unit(p_x, p_y, 0x57D4A3B9)
	var index: int = int(p_world.index_at(p_x, p_y))
	var food_ratio: float = clampf(
		float(p_world.get_food(index)) / maxf(float(p_world.get_capacity(index)), 0.001),
		0.0,
		1.0
	)
	var biome = int(p_world.biome_ids[index])

	if terrain_type == int(p_world.TerrainType.BEACH):
		return HABITAT_ROCK if roll < 0.08 else HABITAT_NONE
	if roll < 0.065 and biome != int(p_world.BiomeClassifierScript.BiomeType.ALPINE):
		return HABITAT_FOOD if food_ratio > 0.16 else HABITAT_BUSH
	match biome:
		p_world.BiomeClassifierScript.BiomeType.TEMPERATE_FOREST:
			return HABITAT_TREE if roll < 0.63 else (
				HABITAT_BUSH if roll < 0.85 else HABITAT_NONE
			)
		p_world.BiomeClassifierScript.BiomeType.ALPINE, \
		p_world.BiomeClassifierScript.BiomeType.COLD:
			return HABITAT_ROCK if roll < 0.23 else HABITAT_NONE
		p_world.BiomeClassifierScript.BiomeType.ROCKY_HIGHLANDS:
			if roll < 0.24:
				return HABITAT_ROCK
			return HABITAT_PINE if roll < 0.55 else HABITAT_NONE
		p_world.BiomeClassifierScript.BiomeType.SAVANNA:
			if roll < 0.20:
				return HABITAT_ACACIA
			return HABITAT_DRY if roll < 0.62 else HABITAT_NONE
		p_world.BiomeClassifierScript.BiomeType.SEMIARID:
			if roll < 0.23:
				return HABITAT_CACTUS
			return HABITAT_ROCK if roll < 0.35 else HABITAT_NONE
		p_world.BiomeClassifierScript.BiomeType.MARSH, \
		p_world.BiomeClassifierScript.BiomeType.WETLAND:
			return HABITAT_REEDS if roll < 0.74 else HABITAT_NONE
		p_world.BiomeClassifierScript.BiomeType.TUNDRA:
			return HABITAT_ROCK if roll < 0.12 else (
				HABITAT_DRY if roll < 0.36 else HABITAT_NONE
			)
		p_world.BiomeClassifierScript.BiomeType.TAIGA:
			return HABITAT_PINE if roll < 0.62 else (
				HABITAT_GRASS if roll < 0.75 else HABITAT_NONE
			)
		p_world.BiomeClassifierScript.BiomeType.SWAMP:
			return HABITAT_REEDS if roll < 0.82 else HABITAT_BUSH
		p_world.BiomeClassifierScript.BiomeType.STONY_DESERT:
			return HABITAT_ROCK if roll < 0.42 else (
				HABITAT_CACTUS if roll < 0.50 else HABITAT_NONE
			)
		p_world.BiomeClassifierScript.BiomeType.TROPICAL_COAST:
			return HABITAT_TREE if roll < 0.36 else (
				HABITAT_GRASS if roll < 0.82 else HABITAT_NONE
			)
	return HABITAT_TREE if roll < 0.17 else (
		HABITAT_GRASS if roll < 0.50 else HABITAT_NONE
	)

static func scale_for(p_kind: int, p_x: int, p_y: int) -> Vector3:
	var variation: float = 0.77 + _hash_unit(p_x, p_y, 0x13EA5D71) * 0.54
	match p_kind:
		HABITAT_GRASS:
			return Vector3(1.36, 0.95, 1.36) * variation
		HABITAT_BUSH, HABITAT_FOOD:
			return Vector3(1.05, 0.78, 1.05) * variation
		HABITAT_TREE, HABITAT_PINE, HABITAT_ACACIA:
			return Vector3(1.22, 1.30, 1.22) * variation
		HABITAT_REEDS:
			return Vector3(1.1, 1.62, 1.1) * variation
		HABITAT_CACTUS, HABITAT_ROCK:
			return Vector3.ONE * variation
		_:
			return Vector3(0.88, 0.52, 0.88) * variation

static func _hash_unit(p_x: int, p_y: int, p_salt: int) -> float:
	var value: int = (
		(p_x & 0xFFFF) * 0x45D9F3B
		^ (p_y & 0xFFFF) * 0x119DE1F3
		^ p_salt
	)
	value = (value ^ (value >> 16)) & 0x7FFFFFFF
	value = (value * 0x27D4EB2D) & 0x7FFFFFFF
	value = value ^ (value >> 15)
	return float(value & 0xFFFFFF) / float(0xFFFFFF)

