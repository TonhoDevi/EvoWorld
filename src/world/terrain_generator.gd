class_name TerrainGenerator
extends RefCounted

const WorldRecipeScript = preload("res://src/world/world_recipe.gd")
const FieldUtils = preload("res://src/world/recipes/terrain_field_utils.gd")
const IslandShaper = preload("res://src/world/recipes/island_shaper.gd")
const ReliefShaper = preload("res://src/world/recipes/relief_shaper.gd")
const LakeCarver = preload("res://src/world/recipes/lake_carver.gd")
const ClimateFields = preload("res://src/world/recipes/climate_fields.gd")
const ResourceSeeder = preload("res://src/world/recipes/resource_seeder.gd")

enum TerrainType {
	OCEAN,
	BEACH,
	GRASS,
	FOREST,
	DRYLAND,
	FRESH_WATER,
	WATER = FRESH_WATER,
}

const SOIL_OCEAN: float = 0.50
const SOIL_BEACH: float = 0.25
const SOIL_GRASS: float = 0.70
const SOIL_FOREST: float = 0.85
const SOIL_DRYLAND: float = 0.20
const SOIL_FRESH_WATER: float = 0.60

const MIN_HEIGHT: float = -1.0
const MAX_HEIGHT: float = 1.0
const SEA_LEVEL: float = 0.0
const DEFAULT_RELIEF_SCALE: float = 1.0
const LOW_RELIEF_SCALE: float = 0.65
const HIGH_RELIEF_SCALE: float = 1.35
const MIN_RELIEF_SCALE: float = 0.35
const MAX_RELIEF_SCALE: float = 1.75
const OCEAN_SURFACE_HEIGHT: float = -0.025
const OCEAN_DEPTH_HEIGHT: float = 0.42
const BEACH_HEIGHT: float = 0.015
const LAND_BASE_HEIGHT: float = 0.04
const LAKE_HEIGHT: float = 0.035
# Keep a margin below the mechanical step limit (0.28), even at high relief.
const MAX_GENERATED_STEP: float = 0.19
const MAX_RESOURCE_CAPACITY: float = 9.0

var width: int = 48
var height: int = 48

static func derive_soil(p_terrain_type: int) -> float:
	match p_terrain_type:
		TerrainType.BEACH:
			return SOIL_BEACH
		TerrainType.GRASS:
			return SOIL_GRASS
		TerrainType.FOREST:
			return SOIL_FOREST
		TerrainType.DRYLAND:
			return SOIL_DRYLAND
		TerrainType.FRESH_WATER:
			return SOIL_FRESH_WATER
		_:
			return SOIL_OCEAN

static func derive_slope(
	p_height_field: PackedFloat32Array,
	p_width: int,
	p_height: int,
	p_x: int,
	p_y: int
) -> float:
	if (
		p_width <= 0
		or p_height <= 0
		or p_x < 0
		or p_x >= p_width
		or p_y < 0
		or p_y >= p_height
		or p_height_field.size() != p_width * p_height
	):
		return 0.0

	var index: int = p_y * p_width + p_x
	var center_height: float = p_height_field[index]
	if not is_finite(center_height):
		return 0.0

	var maximum_delta: float = 0.0
	if p_x > 0:
		var left_height: float = p_height_field[index - 1]
		if is_finite(left_height):
			maximum_delta = maxf(
				maximum_delta,
				absf(left_height - center_height)
			)
	if p_x + 1 < p_width:
		var right_height: float = p_height_field[index + 1]
		if is_finite(right_height):
			maximum_delta = maxf(
				maximum_delta,
				absf(right_height - center_height)
			)
	if p_y > 0:
		var top_height: float = p_height_field[index - p_width]
		if is_finite(top_height):
			maximum_delta = maxf(
				maximum_delta,
				absf(top_height - center_height)
			)
	if p_y + 1 < p_height:
		var bottom_height: float = p_height_field[index + p_width]
		if is_finite(bottom_height):
			maximum_delta = maxf(
				maximum_delta,
				absf(bottom_height - center_height)
			)
	return maximum_delta

func generate(
	p_width: int,
	p_height: int,
	p_seed: int,
	p_preset: String,
	p_relief_scale: float = DEFAULT_RELIEF_SCALE
) -> Dictionary:
	width = maxi(p_width, 1)
	height = maxi(p_height, 1)

	var relief_scale: float = (
		clampf(p_relief_scale, MIN_RELIEF_SCALE, MAX_RELIEF_SCALE)
		if is_finite(p_relief_scale)
		else DEFAULT_RELIEF_SCALE
	)
	var size: int = width * height
	var terrain: PackedByteArray = PackedByteArray()
	var water: PackedFloat32Array = PackedFloat32Array()
	var food: PackedFloat32Array = PackedFloat32Array()
	var capacity: PackedFloat32Array = PackedFloat32Array()
	var height_field: PackedFloat32Array = PackedFloat32Array()
	var moisture_field: PackedFloat32Array = PackedFloat32Array()
	var temperature_field: PackedFloat32Array = PackedFloat32Array()

	terrain.resize(size)
	water.resize(size)
	food.resize(size)
	capacity.resize(size)
	height_field.resize(size)
	moisture_field.resize(size)
	temperature_field.resize(size)

	var recipe: Dictionary = WorldRecipeScript.resolve(p_preset)
	var ocean_margin: int = clampi(mini(width, height) / 10, 2, 4)
	var inland := IslandShaper.distances(width, height, height_field, p_seed, ocean_margin, recipe)
	ReliefShaper.seed_relief(
		width,
		height,
		terrain,
		height_field,
		inland,
		p_seed,
		relief_scale * float(recipe["relief_multiplier"]),
		recipe
	)
	ClimateFields.fill(width, height, p_seed, inland, moisture_field, temperature_field, recipe)
	LakeCarver.carve(
		width, height, p_seed, terrain, water, height_field, moisture_field, inland, recipe
	)
	FieldUtils.limit_steps(height_field, width, MAX_GENERATED_STEP)
	ClimateFields.settle_land(terrain, moisture_field, temperature_field, height_field, recipe)
	ResourceSeeder.seed_resources(terrain, capacity, food, p_seed, recipe)

	return {
		"terrain": terrain,
		"water": water,
		"food": food,
		"capacity": capacity,
		"height": height_field,
		"moisture": moisture_field,
		"temperature": temperature_field,
		"ocean_margin": ocean_margin,
		"relief_scale": relief_scale,
	}
