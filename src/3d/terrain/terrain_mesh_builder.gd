extends RefCounted

# Constrói a malha contínua da ilha em chunks (8x8 células). Cada chunk é um MeshInstance3D
# indexado e só os chunks tocados por uma edição são reconstruídos.
# Atributos por vértice: COLOR = cor + fração de água (a); UV.x = altura crua da simulação;
# UV.y = peso de areia; UV2 = (umidade, temperatura); CUSTOM0 = pesos de material (r,g,b,a).

const WorldGridScript = preload("res://src/world/world_grid.gd")
const HeightFieldScript = preload("res://src/3d/terrain/height_field.gd")
const PaletteScript = preload("res://src/3d/terrain/terrain_palette.gd")
const TerrainShader = preload("res://src/shaders/water.gdshader")

const CHUNK_CELLS: int = 8
const OPEN_SEA_DISTANCE: float = 480.0
const DEEP_SEA_UV := Vector2(-10.0, 0.0)

var root: MeshInstance3D = null
var material: ShaderMaterial = null

var _world: WorldGridScript = null
var _field: HeightFieldScript = null
var _palette: PaletteScript = null
var _chunks: Dictionary[Vector2i, MeshInstance3D] = {}
var _chunk_triangles: Dictionary[Vector2i, int] = {}
var _ring_triangles: int = 0
var _cell_size: float = 2.0


func configure(p_world: WorldGridScript, p_field: HeightFieldScript, p_palette: PaletteScript) -> void:
	_world = p_world
	_field = p_field
	_palette = p_palette
	_cell_size = p_field.cell_size


func triangle_count() -> int:
	var total: int = _ring_triangles
	for count: int in _chunk_triangles.values():
		total += count
	return total


## Atualiza campo de altura, paleta e malha; devolve quantos chunks foram reconstruídos.
func rebuild(p_parent: Node3D) -> int:
	if _world == null:
		return 0
	var dirty: Rect2i = _field.refresh()
	_palette.refresh()
	if root == null or not is_instance_valid(root):
		_create_root(p_parent)
		dirty = Rect2i(0, 0, _world.width, _world.height)
	if dirty.size == Vector2i.ZERO:
		return 0
	var first: Vector2i = dirty.position / CHUNK_CELLS
	var last: Vector2i = (dirty.end - Vector2i.ONE) / CHUNK_CELLS
	var rebuilt: int = 0
	for chunk_y: int in range(first.y, last.y + 1):
		for chunk_x: int in range(first.x, last.x + 1):
			_build_chunk(Vector2i(chunk_x, chunk_y))
			rebuilt += 1
	_build_open_sea()
	return rebuilt


func apply_weather(p_rain: float, p_motion: float) -> void:
	if material == null:
		return
	material.set_shader_parameter("rain", p_rain)
	material.set_shader_parameter("motion", p_motion)


func dispose() -> void:
	_chunks.clear()
	_chunk_triangles.clear()
	_ring_triangles = 0
	root = null
	material = null


func _create_root(p_parent: Node3D) -> void:
	material = ShaderMaterial.new()
	material.shader = TerrainShader
	root = MeshInstance3D.new()
	root.name = "ContinuousEcologicalGrid"
	root.material_override = material
	root.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p_parent.add_child(root)
	_chunks.clear()
	_chunk_triangles.clear()


func _build_chunk(p_chunk: Vector2i) -> void:
	var subdivisions: int = _field.subdivisions
	var first_x: int = p_chunk.x * CHUNK_CELLS * subdivisions
	var first_y: int = p_chunk.y * CHUNK_CELLS * subdivisions
	var last_x: int = mini((p_chunk.x + 1) * CHUNK_CELLS * subdivisions, _field.columns() - 1)
	var last_y: int = mini((p_chunk.y + 1) * CHUNK_CELLS * subdivisions, _field.rows() - 1)
	var width: int = last_x - first_x + 1
	var depth: int = last_y - first_y + 1
	var count: int = width * depth
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var custom0 := PackedByteArray()
	vertices.resize(count)
	normals.resize(count)
	colors.resize(count)
	uvs.resize(count)
	uv2s.resize(count)
	custom0.resize(count * 4)
	var step: float = _cell_size / float(subdivisions)
	var index: int = 0
	for sample_y: int in range(first_y, last_y + 1):
		for sample_x: int in range(first_x, last_x + 1):
			var grid: Vector2 = _field.sample_grid_position(sample_x, sample_y)
			var height: float = _field.sample_height(sample_x, sample_y)
			vertices[index] = Vector3(grid.x * _cell_size, height, grid.y * _cell_size)
			normals[index] = _sample_normal(sample_x, sample_y, step)
			var wetness: float = _palette.sample(grid.x, grid.y)
			colors[index] = Color(_palette.color.r, _palette.color.g, _palette.color.b, wetness)
			uvs[index] = Vector2(_field.base_height(grid) / HeightFieldScript.VISUAL_HEIGHT_SCALE, _palette.sand)
			uv2s[index] = Vector2(_palette.moisture, _palette.temperature)
			var weights: Color = _palette.style
			custom0[index * 4] = roundi(clampf(weights.r, 0.0, 1.0) * 255.0)
			custom0[index * 4 + 1] = roundi(clampf(weights.g, 0.0, 1.0) * 255.0)
			custom0[index * 4 + 2] = roundi(clampf(weights.b, 0.0, 1.0) * 255.0)
			custom0[index * 4 + 3] = roundi(clampf(weights.a, 0.0, 1.0) * 255.0)
			index += 1

	var indices := PackedInt32Array()
	indices.resize((width - 1) * (depth - 1) * 6)
	var cursor: int = 0
	for y: int in range(depth - 1):
		for x: int in range(width - 1):
			var top_left: int = y * width + x
			var top_right: int = top_left + 1
			var bottom_left: int = top_left + width
			var bottom_right: int = bottom_left + 1
			# Mesma diagonal (superior esquerda -> inferior direita) usada por height_at().
			indices[cursor] = top_left
			indices[cursor + 1] = bottom_right
			indices[cursor + 2] = bottom_left
			indices[cursor + 3] = top_left
			indices[cursor + 4] = top_right
			indices[cursor + 5] = bottom_right
			cursor += 6

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	arrays[Mesh.ARRAY_CUSTOM0] = custom0
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES,
		arrays,
		[],
		{},
		Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	)

	var instance: MeshInstance3D = _chunks.get(p_chunk, null)
	if instance == null or not is_instance_valid(instance):
		instance = MeshInstance3D.new()
		instance.name = "TerrainChunk_%d_%d" % [p_chunk.x, p_chunk.y]
		instance.material_override = material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		root.add_child(instance)
		_chunks[p_chunk] = instance
	instance.mesh = mesh
	_chunk_triangles[p_chunk] = indices.size() / 3


func _sample_normal(p_x: int, p_y: int, p_step: float) -> Vector3:
	var left: int = maxi(p_x - 1, 0)
	var right: int = mini(p_x + 1, _field.columns() - 1)
	var top: int = maxi(p_y - 1, 0)
	var bottom: int = mini(p_y + 1, _field.rows() - 1)
	var dx: float = float(right - left) * p_step
	var dz: float = float(bottom - top) * p_step
	var dh_x: float = _field.sample_height(right, p_y) - _field.sample_height(left, p_y)
	var dh_z: float = _field.sample_height(p_x, bottom) - _field.sample_height(p_x, top)
	var normal := Vector3(-dz * dh_x, dx * dz, -dx * dh_z).normalized()
	return normal if normal.y >= 0.0 else -normal


## Anel de mar aberto ao redor da ilha (UV.x = -10 marca "oceano profundo").
func _build_open_sea() -> void:
	var step: int = _field.subdivisions
	var columns: int = _field.columns()
	var rows: int = _field.rows()
	var edge: Array[Vector2i] = []
	for x: int in range(0, columns - 1, step):
		edge.append(Vector2i(x, 0))
	for y: int in range(0, rows - 1, step):
		edge.append(Vector2i(columns - 1, y))
	for x: int in range(columns - 1, 0, -step):
		edge.append(Vector2i(x, rows - 1))
	for y: int in range(rows - 1, 0, -step):
		edge.append(Vector2i(0, y))
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	for i: int in range(edge.size()):
		var a_sample: Vector2i = edge[i]
		var b_sample: Vector2i = edge[(i + 1) % edge.size()]
		var a: Vector3 = _edge_position(a_sample)
		var b: Vector3 = _edge_position(b_sample)
		var outer_a: Vector3 = _open_sea(a)
		var outer_b: Vector3 = _open_sea(b)
		var uv_a := Vector2(_field.base_height(_field.sample_grid_position(a_sample.x, a_sample.y)) / HeightFieldScript.VISUAL_HEIGHT_SCALE, 0.0)
		var uv_b := Vector2(_field.base_height(_field.sample_grid_position(b_sample.x, b_sample.y)) / HeightFieldScript.VISUAL_HEIGHT_SCALE, 0.0)
		_append_ring_triangle(a, outer_b, outer_a, uv_a, DEEP_SEA_UV, DEEP_SEA_UV, vertices, normals, colors, uvs)
		_append_ring_triangle(a, b, outer_b, uv_a, uv_b, DEEP_SEA_UV, vertices, normals, colors, uvs)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	root.mesh = mesh
	_ring_triangles = vertices.size() / 3


func _edge_position(p_sample: Vector2i) -> Vector3:
	var grid: Vector2 = _field.sample_grid_position(p_sample.x, p_sample.y)
	return Vector3(grid.x * _cell_size, _field.sample_height(p_sample.x, p_sample.y), grid.y * _cell_size)


func _open_sea(p_edge: Vector3) -> Vector3:
	var center := Vector3(
		_world.width * _cell_size * 0.5,
		HeightFieldScript.SEA_LEVEL,
		_world.height * _cell_size * 0.5
	)
	var direction := Vector3(p_edge.x - center.x, 0.0, p_edge.z - center.z)
	return center + direction + direction.normalized() * OPEN_SEA_DISTANCE


func _append_ring_triangle(
	p_a: Vector3,
	p_b: Vector3,
	p_c: Vector3,
	p_uv_a: Vector2,
	p_uv_b: Vector2,
	p_uv_c: Vector2,
	p_vertices: PackedVector3Array,
	p_normals: PackedVector3Array,
	p_colors: PackedColorArray,
	p_uvs: PackedVector2Array
) -> void:
	p_vertices.append(p_a)
	p_vertices.append(p_c)
	p_vertices.append(p_b)
	for _i: int in range(3):
		p_normals.append(Vector3.UP)
		p_colors.append(Color.WHITE)
	p_uvs.append(p_uv_a)
	p_uvs.append(p_uv_c)
	p_uvs.append(p_uv_b)
