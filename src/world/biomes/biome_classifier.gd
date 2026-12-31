class_name BiomeClassifier
extends RefCounted

const BiomeDefinitionScript = preload("res://src/world/biomes/biome_definition.gd")

enum BiomeType {
	TEMPERATE_FOREST,
	GRASSLAND,
	WETLAND,
	ROCKY_HIGHLANDS,
	SEMIARID,
	COLD,
	SAVANNA,
	ALPINE,
	MARSH,
	TUNDRA,
	TAIGA,
	SWAMP,
	STONY_DESERT,
	TROPICAL_COAST,
}

# Altitude and slope use the world field's relative height units. Moisture,
# soil and water are normalized inputs; water values above 1.0 still indicate presence.
const COLD_TEMPERATURE_MAX: float = 5.0
const WETLAND_WATER_MIN: float = 0.25
const WETLAND_ALTITUDE_MAX: float = 0.08
const WETLAND_SLOPE_MAX: float = 0.20
const ROCKY_ALTITUDE_MIN: float = 0.28
const ROCKY_SLOPE_MIN: float = 0.18
const SEMIARID_MOISTURE_MAX: float = 0.34
const SEMIARID_SOIL_MAX: float = 0.35
const FOREST_MOISTURE_MIN: float = 0.58
const FOREST_SOIL_MIN: float = 0.55
const SAVANNA_MOISTURE_MAX: float = 0.44
const SAVANNA_TEMPERATURE_MIN: float = 19.0
const ALPINE_ALTITUDE_MIN: float = 0.54
const MARSH_ALTITUDE_MAX: float = 0.10
const MARSH_MOISTURE_MIN: float = 0.66
const MARSH_SLOPE_MAX: float = 0.09
const TUNDRA_TEMPERATURE_MAX: float = 5.0
const TUNDRA_MOISTURE_MAX: float = 0.46
const TAIGA_TEMPERATURE_MAX: float = 12.0
const TAIGA_MOISTURE_MIN: float = 0.44
const SWAMP_MOISTURE_MIN: float = 0.68
const SWAMP_SOIL_MIN: float = 0.62
const SWAMP_SLOPE_MAX: float = 0.07
const STONY_DESERT_TEMPERATURE_MIN: float = 26.0
const STONY_DESERT_SOIL_MAX: float = 0.22
const TROPICAL_COAST_TEMPERATURE_MIN: float = 24.0
const TROPICAL_COAST_ALTITUDE_MAX: float = 0.04
const TROPICAL_COAST_MOISTURE_MIN: float = 0.52

static func classify(
	p_altitude: float,
	p_slope: float,
	p_moisture: float,
	p_temperature: float,
	p_soil: float,
	p_water: float
) -> int:
	var altitude: float = _finite_or(p_altitude, 0.0)
	var slope: float = maxf(_finite_or(p_slope, 0.0), 0.0)
	var moisture: float = clampf(_finite_or(p_moisture, 0.5), 0.0, 1.0)
	var temperature: float = _finite_or(p_temperature, 20.0)
	var soil: float = clampf(_finite_or(p_soil, 0.5), 0.0, 1.0)
	var water: float = maxf(_finite_or(p_water, 0.0), 0.0)

	# Precedence is climatic, hydrological, relief-driven, then vegetation-driven.
	if (
		temperature <= TUNDRA_TEMPERATURE_MAX
		and moisture <= TUNDRA_MOISTURE_MAX
	):
		return BiomeType.TUNDRA
	if temperature <= COLD_TEMPERATURE_MAX:
		return BiomeType.COLD
	if (
		water >= WETLAND_WATER_MIN
		and altitude <= WETLAND_ALTITUDE_MAX
		and slope <= SWAMP_SLOPE_MAX
		and moisture >= SWAMP_MOISTURE_MIN
		and soil >= SWAMP_SOIL_MIN
	):
		return BiomeType.SWAMP
	if (
		water >= WETLAND_WATER_MIN
		and altitude <= WETLAND_ALTITUDE_MAX
		and slope <= WETLAND_SLOPE_MAX
	):
		return BiomeType.WETLAND
	if (
		temperature <= TAIGA_TEMPERATURE_MAX
		and moisture >= TAIGA_MOISTURE_MIN
		and altitude < ALPINE_ALTITUDE_MIN
	):
		return BiomeType.TAIGA
	if altitude >= ALPINE_ALTITUDE_MIN:
		return BiomeType.ALPINE
	if altitude >= ROCKY_ALTITUDE_MIN or slope >= ROCKY_SLOPE_MIN:
		return BiomeType.ROCKY_HIGHLANDS
	if moisture <= SEMIARID_MOISTURE_MAX and soil <= SEMIARID_SOIL_MAX:
		if (
			temperature >= STONY_DESERT_TEMPERATURE_MIN
			and soil <= STONY_DESERT_SOIL_MAX
		):
			return BiomeType.STONY_DESERT
		return BiomeType.SEMIARID
	if (
		water == 0.0
		and altitude <= MARSH_ALTITUDE_MAX
		and slope <= MARSH_SLOPE_MAX
		and moisture >= MARSH_MOISTURE_MIN
		and soil >= FOREST_SOIL_MIN
	):
		return BiomeType.MARSH
	if (
		temperature >= TROPICAL_COAST_TEMPERATURE_MIN
		and altitude <= TROPICAL_COAST_ALTITUDE_MAX
		and slope <= MARSH_SLOPE_MAX
		and moisture >= TROPICAL_COAST_MOISTURE_MIN
		and soil >= 0.35
	):
		return BiomeType.TROPICAL_COAST
	if (
		temperature >= SAVANNA_TEMPERATURE_MIN
		and moisture <= SAVANNA_MOISTURE_MAX
		and soil >= FOREST_SOIL_MIN
	):
		return BiomeType.SAVANNA
	if moisture >= FOREST_MOISTURE_MIN and soil >= FOREST_SOIL_MIN:
		return BiomeType.TEMPERATE_FOREST
	return BiomeType.GRASSLAND

static func classify_definition(
	p_altitude: float,
	p_slope: float,
	p_moisture: float,
	p_temperature: float,
	p_soil: float,
	p_water: float
) -> BiomeDefinitionScript:
	return get_definition(
		classify(p_altitude, p_slope, p_moisture, p_temperature, p_soil, p_water)
	)

static func get_definition(p_biome_type: int) -> BiomeDefinitionScript:
	match p_biome_type:
		BiomeType.TEMPERATE_FOREST:
			return BiomeDefinitionScript.new(
				BiomeType.TEMPERATE_FOREST,
				&"temperate_forest",
				"Temperate Forest",
				1.35,
				1.50,
				1.25
			)
		BiomeType.WETLAND:
			return BiomeDefinitionScript.new(
				BiomeType.WETLAND,
				&"wetland",
				"Wetland",
				1.10,
				1.35,
				0.55
			)
		BiomeType.ROCKY_HIGHLANDS:
			return BiomeDefinitionScript.new(
				BiomeType.ROCKY_HIGHLANDS,
				&"rocky_highlands",
				"Rocky Highlands",
				0.45,
				0.30,
				1.10
			)
		BiomeType.SEMIARID:
			return BiomeDefinitionScript.new(
				BiomeType.SEMIARID,
				&"semiarid",
				"Semiarid",
				0.50,
				0.40,
				0.35
			)
		BiomeType.COLD:
			return BiomeDefinitionScript.new(
				BiomeType.COLD,
				&"cold",
				"Cold",
				0.55,
				0.35,
				0.75
			)
		BiomeType.SAVANNA:
			return BiomeDefinitionScript.new(
				BiomeType.SAVANNA,
				&"savanna",
				"Savanna",
				0.85,
				0.80,
				0.45
			)
		BiomeType.ALPINE:
			return BiomeDefinitionScript.new(
				BiomeType.ALPINE,
				&"alpine",
				"Alpine",
				0.40,
				0.35,
				0.85
			)
		BiomeType.MARSH:
			return BiomeDefinitionScript.new(
				BiomeType.MARSH,
				&"marsh",
				"Marsh",
				1.15,
				1.40,
				0.75
			)
		BiomeType.TUNDRA:
			return BiomeDefinitionScript.new(
				BiomeType.TUNDRA,
				&"tundra",
				"Tundra",
				0.28,
				0.22,
				0.90
			)
		BiomeType.TAIGA:
			return BiomeDefinitionScript.new(
				BiomeType.TAIGA,
				&"taiga",
				"Taiga",
				0.72,
				1.10,
				1.20
			)
		BiomeType.SWAMP:
			return BiomeDefinitionScript.new(
				BiomeType.SWAMP,
				&"swamp",
				"Swamp",
				1.22,
				1.48,
				0.62
			)
		BiomeType.STONY_DESERT:
			return BiomeDefinitionScript.new(
				BiomeType.STONY_DESERT,
				&"stony_desert",
				"Stony Desert",
				0.30,
				0.18,
				0.25
			)
		BiomeType.TROPICAL_COAST:
			return BiomeDefinitionScript.new(
				BiomeType.TROPICAL_COAST,
				&"tropical_coast",
				"Tropical Coast",
				1.08,
				1.22,
				0.72
			)
		_:
			return BiomeDefinitionScript.new(
				BiomeType.GRASSLAND,
				&"grassland",
				"Grassland",
				1.00,
				1.00,
				0.65
			)

static func get_all_definitions() -> Array[BiomeDefinitionScript]:
	return [
		get_definition(BiomeType.TEMPERATE_FOREST),
		get_definition(BiomeType.GRASSLAND),
		get_definition(BiomeType.WETLAND),
		get_definition(BiomeType.ROCKY_HIGHLANDS),
		get_definition(BiomeType.SEMIARID),
		get_definition(BiomeType.COLD),
		get_definition(BiomeType.SAVANNA),
		get_definition(BiomeType.ALPINE),
		get_definition(BiomeType.MARSH),
		get_definition(BiomeType.TUNDRA),
		get_definition(BiomeType.TAIGA),
		get_definition(BiomeType.SWAMP),
		get_definition(BiomeType.STONY_DESERT),
		get_definition(BiomeType.TROPICAL_COAST),
	]

static func get_type_name(p_biome_type: int) -> StringName:
	return get_definition(p_biome_type).key

static func _finite_or(p_value: float, p_fallback: float) -> float:
	return p_value if is_finite(p_value) else p_fallback
