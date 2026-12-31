extends RefCounted

# Anel de mar aberto ao redor da ilha: dá a sensação de oceano infinito sem custo de simulação.
# UV.x = -10 marca "oceano profundo" para o shader de água.

const WorldGridScript = preload("res://src/world/world_grid.gd")
const HeightFieldScript = preload("res://src/3d/terrain/height_field.gd")

const OPEN_SEA_DISTANCE: float = 480.0
const DEEP_SEA_UV := Vector2(-10.0, 0.0)


static func build(p_world: WorldGridScript, p_field: HeightFieldScript) -> ArrayMesh:
	var columns: int = p_field.columns()
	var rows: int = p_field.rows()
	var edge: Array[Vector2i] = []
	for x: int in range(0, columns - 1):
		edge.append(Vector2i(x, 0))
	for y: int in range(0, rows - 1):
		edge.append(Vector2i(columns - 1, y))
	for x: int in range(columns - 1, 0, -1):
		edge.append(Vector2i(x, rows - 1))
	for y: int in range(rows - 1, 0, -1):
		edge.append(Vector2i(0, y))

	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i: int in range(edge.size()):
		var a_sample: Vector2i = edge[i]
		var b_sample: Vector2i = edge[(i + 1) % edge.size()]
		var a: Vector3 = _edge_position(p_field, a_sample)
		var b: Vector3 = _edge_position(p_field, b_sample)
		var outer_a: Vector3 = _open_sea(p_world, p_field.cell_size, a)
		var outer_b: Vector3 = _open_sea(p_world, p_field.cell_size, b)
		var uv_a := _edge_uv(p_field, a_sample)
		var uv_b := _edge_uv(p_field, b_sample)
		vertices.append_array(PackedVector3Array([a, outer_a, outer_b, a, outer_b, b]))
		uvs.append_array(PackedVector2Array([uv_a, DEEP_SEA_UV, DEEP_SEA_UV, uv_a, DEEP_SEA_UV, uv_b]))

	var count: int = vertices.size()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uv2s := PackedVector2Array()
	var custom0 := PackedByteArray()
	normals.resize(count)
	normals.fill(Vector3.UP)
	colors.resize(count)
	colors.fill(Color.WHITE)
	uv2s.resize(count)
	custom0.resize(count * 4)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = custom0
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES,
		arrays,
		[],
		{},
		Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	)
	return mesh


static func _edge_position(p_field: HeightFieldScript, p_sample: Vector2i) -> Vector3:
	var grid: Vector2 = p_field.sample_grid_position(p_sample.x, p_sample.y)
	return Vector3(
		grid.x * p_field.cell_size,
		p_field.sample_height(p_sample.x, p_sample.y),
		grid.y * p_field.cell_size
	)


static func _edge_uv(p_field: HeightFieldScript, p_sample: Vector2i) -> Vector2:
	var grid: Vector2 = p_field.sample_grid_position(p_sample.x, p_sample.y)
	return Vector2(p_field.base_height(grid) / HeightFieldScript.VISUAL_HEIGHT_SCALE, 0.0)


static func _open_sea(p_world: WorldGridScript, p_cell_size: float, p_edge: Vector3) -> Vector3:
	var center := Vector3(
		p_world.width * p_cell_size * 0.5,
		HeightFieldScript.SEA_LEVEL,
		p_world.height * p_cell_size * 0.5
	)
	var direction := Vector3(p_edge.x - center.x, 0.0, p_edge.z - center.z)
	return center + direction + direction.normalized() * OPEN_SEA_DISTANCE
