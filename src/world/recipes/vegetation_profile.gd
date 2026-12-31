extends RefCounted

# Mistura de vegetação por receita: troca o tipo de árvore, afina ou adensa a cobertura.
# Com o perfil neutro (temperate) devolve o tipo recebido sem alteração.

const WorldRecipeScript = preload("res://src/world/world_recipe.gd")
const BiomeClassifierScript = preload("res://src/world/biomes/biome_classifier.gd")

const THIN_SALT: int = 0x2F1C6A97
const CANOPY_SALT: int = 0x6B43A9B5
const BEACH_SALT: int = 0x1D8E4E27

static func apply(p_kind: int, p_world: Variant, p_x: int, p_y: int) -> int:
	var vegetation: Dictionary = WorldRecipeScript.resolve(String(p_world.preset_name))["vegetation"]
	if p_kind == HabitatLayout.HABITAT_TREE or p_kind == HabitatLayout.HABITAT_PINE:
		var density: float = float(vegetation["tree_density"])
		if density < 1.0 and _unit(p_x, p_y, THIN_SALT) >= density:
			return _kind_id(String(vegetation["thinned_kind"]))
		var tree_name: String = String(
			vegetation["tree_kind"] if p_kind == HabitatLayout.HABITAT_TREE else vegetation["pine_kind"]
		)
		return _kind_id(tree_name)
	if p_kind != HabitatLayout.HABITAT_NONE and p_kind != HabitatLayout.HABITAT_GRASS:
		return p_kind

	var canopy_bonus: float = float(vegetation["canopy_bonus"])
	var beach_bush: float = float(vegetation["beach_bush"])
	if canopy_bonus <= 0.0 and beach_bush <= 0.0:
		return p_kind
	var terrain_type: int = int(p_world.get_terrain_at(p_x, p_y))
	if terrain_type == int(p_world.TerrainType.BEACH):
		if p_kind == HabitatLayout.HABITAT_NONE and _unit(p_x, p_y, BEACH_SALT) < beach_bush:
			return HabitatLayout.HABITAT_BUSH
		return p_kind
	if terrain_type == int(p_world.TerrainType.OCEAN) or terrain_type == int(p_world.TerrainType.FRESH_WATER):
		return p_kind
	if canopy_bonus > 0.0 and _unit(p_x, p_y, CANOPY_SALT) < canopy_bonus:
		var biome: int = int(p_world.biome_ids[int(p_world.index_at(p_x, p_y))])
		if _is_canopy_biome(biome):
			return _kind_id(String(vegetation["tree_kind"]))
	return p_kind

static func _is_canopy_biome(p_biome: int) -> bool:
	return p_biome in [
		BiomeClassifierScript.BiomeType.TEMPERATE_FOREST,
		BiomeClassifierScript.BiomeType.TAIGA,
		BiomeClassifierScript.BiomeType.TROPICAL_COAST,
		BiomeClassifierScript.BiomeType.GRASSLAND,
	]

static func _kind_id(p_name: String) -> int:
	match p_name:
		"tree":
			return HabitatLayout.HABITAT_TREE
		"pine":
			return HabitatLayout.HABITAT_PINE
		"acacia":
			return HabitatLayout.HABITAT_ACACIA
		"cactus":
			return HabitatLayout.HABITAT_CACTUS
		"dry":
			return HabitatLayout.HABITAT_DRY
		"bush":
			return HabitatLayout.HABITAT_BUSH
		"grass":
			return HabitatLayout.HABITAT_GRASS
		"rock":
			return HabitatLayout.HABITAT_ROCK
	return HabitatLayout.HABITAT_NONE

static func _unit(p_x: int, p_y: int, p_salt: int) -> float:
	var value: int = ((p_x & 0xFFFF) * 0x45D9F3B) ^ ((p_y & 0xFFFF) * 0x119DE1F3) ^ p_salt
	value = (value ^ (value >> 16)) & 0x7FFFFFFF
	value = (value * 0x27D4EB2D) & 0x7FFFFFFF
	value = value ^ (value >> 15)
	return float(value & 0xFFFFFF) / float(0x1000000)
