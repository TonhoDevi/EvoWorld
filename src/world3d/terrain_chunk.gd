class_name TerrainChunkData
extends RefCounted

const WorldGridScript = preload("res://src/world/world_grid.gd")

var x0: int = 0
var y0: int = 0
var x1: int = 0
var y1: int = 0
var vertices: PackedVector3Array = PackedVector3Array()
var normals: PackedVector3Array = PackedVector3Array()
var colors: PackedColorArray = PackedColorArray()
var indices: PackedInt32Array = PackedInt32Array()

func build(p_world: WorldGridScript, p_x0: int, p_y0: int, p_x1: int, p_y1: int, p_cell_size: float = 1.0, p_height_scale: float = 1.0) -> void:
	x0 = clampi(p_x0, 0, p_world.width)
	y0 = clampi(p_y0, 0, p_world.height)
	x1 = clampi(p_x1, x0, p_world.width)
	y1 = clampi(p_y1, y0, p_world.height)

	vertices.clear()
	normals.clear()
	colors.clear()
	indices.clear()

	for y in range(y0, y1):
		for x in range(x0, x1):
			var p00: Vector3 = _get_vertex(p_world, x, y, p_cell_size, p_height_scale)
			var p10: Vector3 = _get_vertex(p_world, x + 1, y, p_cell_size, p_height_scale)
			var p11: Vector3 = _get_vertex(p_world, x + 1, y + 1, p_cell_size, p_height_scale)
			var p01: Vector3 = _get_vertex(p_world, x, y + 1, p_cell_size, p_height_scale)

			var c00: Color = _get_terrain_color(p_world, x, y)
			var c10: Color = _get_terrain_color(p_world, x + 1, y)
			var c11: Color = _get_terrain_color(p_world, x + 1, y + 1)
			var c01: Color = _get_terrain_color(p_world, x, y + 1)

			if (x + y) % 2 == 0:
				_add_triangle(p00, p10, p11, c00, c10, c11)
				_add_triangle(p00, p11, p01, c00, c11, c01)
			else:
				_add_triangle(p00, p10, p01, c00, c10, c01)
				_add_triangle(p10, p11, p01, c10, c11, c01)

func build_mesh() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func get_vertex_count() -> int:
	return vertices.size()

func get_triangle_count() -> int:
	return indices.size() / 3

func is_valid(p_world: WorldGridScript) -> bool:
	if vertices.is_empty() or indices.is_empty():
		return false
	for i in range(0, indices.size(), 3):
		var a: Vector3 = vertices[indices[i]]
		var b: Vector3 = vertices[indices[i + 1]]
		var c: Vector3 = vertices[indices[i + 2]]
		var area: float = (b - a).cross(c - a).length()
		if area < 0.000001:
			return false
	return true

func _get_vertex(p_world: WorldGridScript, p_x: int, p_y: int, p_cell_size: float, p_height_scale: float) -> Vector3:
	var x: int = clampi(p_x, 0, p_world.width)
	var y: int = clampi(p_y, 0, p_world.height)
	var sample_height: float = -0.52
	if x < p_world.width and y < p_world.height:
		sample_height = p_world.height_field[p_world.index_at(x, y)]
	elif x == p_world.width and y < p_world.height:
		sample_height = p_world.height_field[p_world.index_at(p_world.width - 1, y)]
	elif y == p_world.height and x < p_world.width:
		sample_height = p_world.height_field[p_world.index_at(x, p_world.height - 1)]
	elif x == p_world.width and y == p_world.height:
		sample_height = p_world.height_field[p_world.index_at(p_world.width - 1, p_world.height - 1)]

	var quantized_height: float = snappedf(sample_height * p_height_scale, 0.05)
	return Vector3(float(p_x) * p_cell_size, quantized_height, float(p_y) * p_cell_size)

func _get_terrain_color(p_world: WorldGridScript, p_x: int, p_y: int) -> Color:
	var x: int = clampi(p_x, 0, p_world.width - 1)
	var y: int = clampi(p_y, 0, p_world.height - 1)
	var terrain_value: int = p_world.get_terrain(p_world.index_at(x, y))
	match terrain_value:
		WorldGridScript.TerrainType.OCEAN:
			return Color(0.035, 0.20, 0.38)
		WorldGridScript.TerrainType.BEACH:
			return Color(0.72, 0.64, 0.42)
		WorldGridScript.TerrainType.GRASS:
			return Color(0.32, 0.52, 0.24)
		WorldGridScript.TerrainType.FOREST:
			return Color(0.10, 0.34, 0.16)
		WorldGridScript.TerrainType.DRYLAND:
			return Color(0.56, 0.46, 0.28)
		WorldGridScript.TerrainType.FRESH_WATER:
			return Color(0.08, 0.38, 0.52)
		_:
			return Color.MAGENTA

func _add_triangle(p_a: Vector3, p_b: Vector3, p_c: Vector3, p_color_a: Color, p_color_b: Color, p_color_c: Color) -> void:
	var normal: Vector3 = (p_c - p_a).cross(p_b - p_a).normalized()
	var base_index: int = vertices.size()

	vertices.append(p_a)
	vertices.append(p_b)
	vertices.append(p_c)
	normals.append(normal)
	normals.append(normal)
	normals.append(normal)
	colors.append(p_color_a)
	colors.append(p_color_b)
	colors.append(p_color_c)
	indices.append(base_index)
	indices.append(base_index + 1)
	indices.append(base_index + 2)
