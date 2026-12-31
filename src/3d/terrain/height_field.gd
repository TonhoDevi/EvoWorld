extends RefCounted

# Campo de altura visual da ilha: altura base da simulação (somente leitura) + relevo estético
# determinístico, amostrado numa malha de `subdivisions` pontos por célula. É a ÚNICA fonte
# de altura para malha, criaturas, vegetação e picking, então tudo permanece coerente.

const WorldGridScript = preload("res://src/world/world_grid.gd")
const NoiseScript = preload("res://src/3d/terrain/terrain_noise.gd")

const VISUAL_HEIGHT_SCALE: float = 14.0
const SEA_LEVEL: float = -0.35
const DEFAULT_SUBDIVISIONS: int = 4
## Ondulação de grande escala (colinas suaves) e microrrelevo, em unidades de mundo.
const ROLLING_AMPLITUDE: float = 0.14
const MICRO_AMPLITUDE: float = 0.05
const MAX_RELIEF: float = ROLLING_AMPLITUDE + MICRO_AMPLITUDE
const DIRTY_MARGIN_CELLS: int = 2

var subdivisions: int = DEFAULT_SUBDIVISIONS
var cell_size: float = 2.0
var relief_enabled: bool = true

var _world: WorldGridScript = null
var _seed: int = 4242
var _samples: PackedFloat32Array = PackedFloat32Array()
var _columns: int = 0
var _rows: int = 0
var _signatures: PackedInt32Array = PackedInt32Array()
var _water_cells: PackedByteArray = PackedByteArray()


func configure(
	p_world: WorldGridScript,
	p_seed: int,
	p_cell_size: float,
	p_subdivisions: int = DEFAULT_SUBDIVISIONS,
	p_relief_enabled: bool = true
) -> void:
	_world = p_world
	_seed = p_seed
	cell_size = p_cell_size
	subdivisions = maxi(p_subdivisions, 1)
	relief_enabled = p_relief_enabled
	clear()


func clear() -> void:
	_samples = PackedFloat32Array()
	_signatures = PackedInt32Array()
	_water_cells = PackedByteArray()
	_columns = 0
	_rows = 0


func is_ready() -> bool:
	return _world != null and not _samples.is_empty()


func columns() -> int:
	return _columns


func rows() -> int:
	return _rows


func sample_height(p_x: int, p_y: int) -> float:
	return _samples[p_y * _columns + p_x]


func sample_grid_position(p_x: int, p_y: int) -> Vector2:
	return Vector2(float(p_x), float(p_y)) / float(subdivisions)


## Altura base da simulação, sem relevo visual.
func base_height(p_grid_position: Vector2) -> float:
	if _world == null:
		return 0.0
	return _world.get_height_at_position(p_grid_position) * VISUAL_HEIGHT_SCALE


## Recalcula as amostras que mudaram e devolve o retângulo de células afetadas.
func refresh() -> Rect2i:
	if _world == null:
		return Rect2i()
	var width: int = _world.width
	var height: int = _world.height
	var expected_columns: int = width * subdivisions + 1
	var expected_rows: int = height * subdivisions + 1
	var full: bool = (
		_signatures.size() != width * height
		or _columns != expected_columns
		or _rows != expected_rows
	)
	var dirty_min := Vector2i(width, height)
	var dirty_max := Vector2i(-1, -1)
	if full:
		_columns = expected_columns
		_rows = expected_rows
		_samples.resize(_columns * _rows)
		_signatures.resize(width * height)
		_water_cells.resize(width * height)
		dirty_min = Vector2i.ZERO
		dirty_max = Vector2i(width - 1, height - 1)
	for y: int in range(height):
		for x: int in range(width):
			var index: int = y * width + x
			var signature: int = _cell_signature(index)
			var water_cell: int = 1 if _is_water_type(_world.terrain[index]) else 0
			_water_cells[index] = water_cell
			if not full and _signatures[index] == signature:
				continue
			_signatures[index] = signature
			dirty_min = Vector2i(mini(dirty_min.x, x), mini(dirty_min.y, y))
			dirty_max = Vector2i(maxi(dirty_max.x, x), maxi(dirty_max.y, y))
	if dirty_max.x < 0:
		return Rect2i()
	var first: Vector2i = Vector2i(
		maxi(dirty_min.x - DIRTY_MARGIN_CELLS, 0), maxi(dirty_min.y - DIRTY_MARGIN_CELLS, 0)
	)
	var last: Vector2i = Vector2i(
		mini(dirty_max.x + DIRTY_MARGIN_CELLS, width - 1),
		mini(dirty_max.y + DIRTY_MARGIN_CELLS, height - 1)
	)
	_recompute_samples(first, last)
	return Rect2i(first, last - first + Vector2i.ONE)


## Altura visual interpolada na mesma diagonal dos triângulos da malha.
func height_at(p_grid_position: Vector2) -> float:
	if _world == null or _samples.is_empty():
		return base_height(p_grid_position)
	var sample_x: float = clampf(p_grid_position.x, 0.0, float(_world.width)) * float(subdivisions)
	var sample_y: float = clampf(p_grid_position.y, 0.0, float(_world.height)) * float(subdivisions)
	var x0: int = clampi(floori(sample_x), 0, _columns - 1)
	var y0: int = clampi(floori(sample_y), 0, _rows - 1)
	var x1: int = mini(x0 + 1, _columns - 1)
	var y1: int = mini(y0 + 1, _rows - 1)
	var tx: float = sample_x - float(x0)
	var ty: float = sample_y - float(y0)
	var a: float = _samples[y0 * _columns + x0]
	var c: float = _samples[y1 * _columns + x1]
	if tx > ty:
		var b: float = _samples[y0 * _columns + x1]
		return a * (1.0 - tx) + b * (tx - ty) + c * ty
	var d: float = _samples[y1 * _columns + x0]
	return a * (1.0 - ty) + d * (ty - tx) + c * tx


## Fração de água (0..1) interpolada entre os centros das células vizinhas.
func wetness_at(p_grid_x: float, p_grid_y: float) -> float:
	if _world == null or _water_cells.is_empty():
		return 0.0
	var fx: float = p_grid_x - 0.5
	var fy: float = p_grid_y - 0.5
	var x0: int = floori(fx)
	var y0: int = floori(fy)
	var tx: float = fx - float(x0)
	var ty: float = fy - float(y0)
	var top: float = lerpf(_water_at(x0, y0), _water_at(x0 + 1, y0), tx)
	var bottom: float = lerpf(_water_at(x0, y0 + 1), _water_at(x0 + 1, y0 + 1), tx)
	return lerpf(top, bottom, ty)


func ray_to_grid(p_origin: Vector3, p_direction: Vector3, p_far: float) -> Vector2i:
	var direction: Vector3 = p_direction.normalized()
	if _world == null or direction.y >= -0.0001 or p_far <= 0.0:
		return Vector2i(-1, -1)
	var ceiling: float = VISUAL_HEIGHT_SCALE + MAX_RELIEF
	# Um raio pode cruzar as duas faces de uma crista antes de chegar ao vale atrás dela.
	var low_distance: float = maxf(0.0, (ceiling - p_origin.y) / direction.y)
	var limit: float = minf(p_far, (-ceiling - p_origin.y) / direction.y)
	var high_distance: float = low_distance
	while high_distance < limit and _ray_height_error(p_origin, direction, high_distance) > 0.0:
		low_distance = high_distance
		high_distance = minf(limit, high_distance + cell_size * 0.125)
	if high_distance <= low_distance or _ray_height_error(p_origin, direction, high_distance) > 0.0:
		return Vector2i(-1, -1)

	var distance: float = high_distance
	for i in range(18):
		var middle: float = (low_distance + high_distance) * 0.5
		if _ray_height_error(p_origin, direction, middle) > 0.0:
			low_distance = middle
		else:
			high_distance = middle
		distance = (low_distance + high_distance) * 0.5

	var hit: Vector3 = p_origin + direction * distance
	var grid: Vector2i = Vector2i(floori(hit.x / cell_size), floori(hit.z / cell_size))
	if not _world.in_bounds(grid.x, grid.y):
		return Vector2i(-1, -1)
	return grid


func _ray_height_error(p_origin: Vector3, p_direction: Vector3, p_distance: float) -> float:
	var hit: Vector3 = p_origin + p_direction * p_distance
	var grid_position: Vector2 = Vector2(hit.x / cell_size, hit.z / cell_size)
	if (
		grid_position.x < 0.0
		or grid_position.y < 0.0
		or grid_position.x > _world.width
		or grid_position.y > _world.height
	):
		return hit.y - SEA_LEVEL
	return hit.y - height_at(grid_position)


func _recompute_samples(p_first_cell: Vector2i, p_last_cell: Vector2i) -> void:
	var first_x: int = maxi((p_first_cell.x - 1) * subdivisions, 0)
	var first_y: int = maxi((p_first_cell.y - 1) * subdivisions, 0)
	var last_x: int = mini((p_last_cell.x + 2) * subdivisions, _columns - 1)
	var last_y: int = mini((p_last_cell.y + 2) * subdivisions, _rows - 1)
	for sample_y: int in range(first_y, last_y + 1):
		for sample_x: int in range(first_x, last_x + 1):
			var point := Vector2(float(sample_x), float(sample_y)) / float(subdivisions)
			_samples[sample_y * _columns + sample_x] = _visual_height(point)


func _visual_height(p_point: Vector2) -> float:
	var height: float = base_height(p_point)
	# Triângulos costeiros interpolariam o fundo do mar mesmo no lado da praia.
	if height < SEA_LEVEL and _touches_ocean(p_point):
		return SEA_LEVEL
	if not relief_enabled:
		return height
	return height + _relief(p_point, height)


func _relief(p_point: Vector2, p_height: float) -> float:
	var land: float = smoothstep(0.08, 0.7, p_height - SEA_LEVEL)
	land *= 1.0 - smoothstep(0.0, 0.5, wetness_at(p_point.x, p_point.y))
	if land <= 0.0:
		return 0.0
	var rolling: float = NoiseScript.fbm2d(
		_seed, p_point.x * 0.16, p_point.y * 0.16, 0x51E3A7, 2
	) - 0.5
	var micro: float = NoiseScript.fbm2d(
		_seed, p_point.x * 1.3, p_point.y * 1.3, 0x2B9C41, 2
	) - 0.5
	return land * (rolling * 2.0 * ROLLING_AMPLITUDE + micro * 2.0 * MICRO_AMPLITUDE)


func _touches_ocean(p_point: Vector2) -> bool:
	for y: int in range(floori(p_point.y), mini(ceili(p_point.y) + 1, _world.height)):
		for x: int in range(floori(p_point.x), mini(ceili(p_point.x) + 1, _world.width)):
			if _world.get_terrain_at(x, y) == WorldGridScript.TerrainType.OCEAN:
				return true
	return p_point.x >= _world.width or p_point.y >= _world.height


func _water_at(p_x: int, p_y: int) -> float:
	var x: int = clampi(p_x, 0, _world.width - 1)
	var y: int = clampi(p_y, 0, _world.height - 1)
	return float(_water_cells[y * _world.width + x])


func _cell_signature(p_index: int) -> int:
	var quantized_height: int = int(roundf(_world.height_field[p_index] * 10000.0))
	var quantized_moisture: int = int(_world.moisture[p_index] * 256.0)
	var signature: int = quantized_height * 73856093
	signature ^= int(_world.terrain[p_index]) * 19349663
	signature ^= int(_world.biome_ids[p_index]) * 83492791
	signature ^= quantized_moisture * 2654435
	return signature & 0x7FFFFFFF


static func _is_water_type(p_terrain: int) -> bool:
	return (
		p_terrain == WorldGridScript.TerrainType.OCEAN
		or p_terrain == WorldGridScript.TerrainType.FRESH_WATER
	)
