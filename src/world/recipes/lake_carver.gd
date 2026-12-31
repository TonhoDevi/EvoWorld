extends RefCounted

# Lagos de água doce: número, tamanho, dispersão e halo úmido vêm da receita.

const FieldUtils = preload("res://src/world/recipes/terrain_field_utils.gd")

const MIN_FALLBACK_BUFFER: float = 2.0

# Marca FRESH_WATER em p_terrain/p_water e umedece o entorno em p_moisture.
static func carve(
	p_width: int,
	p_grid_height: int,
	p_seed: int,
	p_terrain: PackedByteArray,
	p_water: PackedFloat32Array,
	p_height_field: PackedFloat32Array,
	p_moisture: PackedFloat32Array,
	p_inland: PackedFloat32Array,
	p_recipe: Dictionary
) -> void:
	var rng := SeededRandom.new(p_seed ^ 0xD1B54A32)
	var lake_count: int = int(p_recipe["lake_count"])
	var lake_radius_min: float = float(p_recipe["lake_radius_min"])
	var lake_radius_max: float = float(p_recipe["lake_radius_max"])
	var lake_spread: float = float(p_recipe["lake_spread"])
	var lake_halo: float = float(p_recipe["lake_halo"])

	var span: float = float(mini(p_width, p_grid_height))
	var coast_buffer: float = minf(3.0, span * 0.15)
	var shore := FieldUtils.noise(p_seed ^ 0x35B96791, 0.18)
	var island_center := Vector2(p_width - 1, p_grid_height - 1) * 0.5
	var centers: Array[Vector2] = []
	var peak: int = 0
	for i in range(p_height_field.size()):
		if p_height_field[i] > p_height_field[peak]:
			peak = i
	var summit := Vector2(peak % p_width, peak / p_width)
	for lake in range(lake_count):
		var radius: float = maxf(0.70, span * rng.randf_range(lake_radius_min, lake_radius_max))
		var target: Vector2 = island_center + Vector2.from_angle(rng.randf() * TAU) * span * lake_spread
		var center := Vector2.ZERO
		var best_score: float = INF
		for attempt in range(2):
			for i in range(p_terrain.size()):
				if p_terrain[i] != TerrainGenerator.TerrainType.GRASS or p_inland[i] < coast_buffer:
					continue
				var point := Vector2(i % p_width, i / p_width)
				# Prefer low catchments, leaving space for a bank and the summit's slopes.
				var score: float = 0.6 * p_height_field[i] + point.distance_to(target) / span
				score += 0.15 * maxf(0.0, radius + 2.5 - p_inland[i])
				score += 0.20 * maxf(0.0, radius + 5.0 - point.distance_to(summit))
				for other: Vector2 in centers:
					if point.distance_to(other) < span * 0.22:
						score = INF
						break
				if score < best_score:
					best_score = score
					center = point
			# Every recipe must keep at least one drinkable lake on small islands.
			if is_finite(best_score) or not centers.is_empty() or coast_buffer <= MIN_FALLBACK_BUFFER:
				break
			coast_buffer = MIN_FALLBACK_BUFFER
		if not is_finite(best_score):
			break
		centers.append(center)
		var angle: float = rng.randf() * TAU
		for i in range(p_terrain.size()):
			if p_terrain[i] != TerrainGenerator.TerrainType.GRASS:
				continue
			var point := Vector2(i % p_width, i / p_width)
			var delta: Vector2 = (point - center).rotated(angle)
			delta.y *= 1.32
			var distance: float = delta.length() / radius + 0.42 * shore.get_noise_2dv(point)
			if distance >= lake_halo:
				continue
			var wetness: float = 1.0 - smoothstep(1.0, lake_halo, distance)
			p_height_field[i] = lerpf(p_height_field[i], TerrainGenerator.LAKE_HEIGHT, wetness)
			p_moisture[i] = lerpf(p_moisture[i], 1.0, wetness)
			if distance <= 1.0 and p_inland[i] >= coast_buffer:
				p_terrain[i] = TerrainGenerator.TerrainType.FRESH_WATER
				p_water[i] = 100.0
