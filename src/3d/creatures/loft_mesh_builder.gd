extends RefCounted

# Construtor de malhas "loft" (anéis afunilados) para o rig detalhado.
# Gera UMA superfície skinada: posição, normal suave, COLOR(barriga, oclusão,
# extremidade, pelagem), UV em células de padrão e CUSTOM0 (posição de repouso + papel).

const ROLE_BODY: float = 0.0
const ROLE_HEAD: float = 1.0
const ROLE_LIMB: float = 2.0
const ROLE_KERATIN: float = 3.0
const ROLE_EYE: float = 4.0
const ROLE_NOSE: float = 5.0
const ROLE_INNER: float = 6.0
const ROLE_FEATHER: float = 7.0
const ROLE_SPIKE: float = 8.0
const ROLE_TUFT: float = 9.0
const ROLE_TAIL: float = 10.0
const ROLE_EAR: float = 11.0

var cell_size: float = 0.07

var _positions: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _colors: PackedColorArray = PackedColorArray()
var _uvs: PackedVector2Array = PackedVector2Array()
var _custom: PackedFloat32Array = PackedFloat32Array()
var _bone_ids: PackedInt32Array = PackedInt32Array()
var _bone_weights: PackedFloat32Array = PackedFloat32Array()
var _indices: PackedInt32Array = PackedInt32Array()
var _part_triangles: Dictionary = {}
var _part_vertices: Dictionary = {}


# Estação de loft: centro, raios (lateral rx, perpendicular ry) e pesos de bone.
static func station(
	p_position: Vector3,
	p_rx: float,
	p_ry: float,
	p_bone: int,
	p_extra: Dictionary = {}
) -> Dictionary:
	var result: Dictionary = {
		"p": p_position,
		"rx": p_rx,
		"ry": p_ry,
		"b": p_bone,
	}
	result.merge(p_extra, true)
	return result


func get_triangle_count() -> int:
	return _indices.size() / 3


func get_vertex_count() -> int:
	return _positions.size()


func get_part_triangles() -> Dictionary:
	return _part_triangles.duplicate()


func get_part_vertices() -> Dictionary:
	return _part_vertices.duplicate()


func add_tube(p_part: StringName, p_stations: Array, p_options: Dictionary = {}) -> void:
	var count: int = p_stations.size()
	if count < 2:
		return
	var segments: int = int(p_options.get("segments", 10))
	var role: float = float(p_options.get("role", ROLE_BODY))
	var cap_start: bool = bool(p_options.get("cap_start", true))
	var cap_end: bool = bool(p_options.get("cap_end", true))
	var belly_enabled: bool = bool(p_options.get("belly", true))
	var dome: float = float(p_options.get("dome", 0.55))
	var phase: float = float(p_options.get("phase", PI / float(segments)))
	var side_hint: Vector3 = p_options.get("side", Vector3.RIGHT)
	var ring_width: int = segments + 1
	var base_vertex: int = _positions.size()
	var base_triangle: int = _indices.size() / 3

	var tangents: Array[Vector3] = []
	var sides: Array[Vector3] = []
	var ups: Array[Vector3] = []
	var previous_side: Vector3 = side_hint
	var previous_tangent: Vector3 = Vector3.FORWARD
	for index: int in range(count):
		var before: Vector3 = p_stations[maxi(index - 1, 0)]["p"]
		var after: Vector3 = p_stations[mini(index + 1, count - 1)]["p"]
		var tangent: Vector3 = after - before
		if tangent.length_squared() < 0.0000001:
			tangent = previous_tangent
		tangent = tangent.normalized()
		var side: Vector3 = previous_side - tangent * previous_side.dot(tangent)
		if side.length_squared() < 0.0001:
			side = Vector3.UP - tangent * Vector3.UP.dot(tangent)
		side = side.normalized()
		tangents.append(tangent)
		sides.append(side)
		ups.append(tangent.cross(side).normalized())
		previous_side = side
		previous_tangent = tangent

	var arc: float = 0.0
	var total_radius: float = 0.0
	for station_data: Dictionary in p_stations:
		total_radius += (float(station_data["rx"]) + float(station_data["ry"])) * 0.5
	var cells_around: float = maxf(
		3.0,
		roundf(TAU * total_radius / float(count) / cell_size)
	)
	for index: int in range(count):
		var data: Dictionary = p_stations[index]
		if index > 0:
			arc += (
				(data["p"] as Vector3) - (p_stations[index - 1]["p"] as Vector3)
			).length()
		var exponent: float = float(data.get("n", 2.0))
		var twist: float = float(data.get("twist", 0.0))
		var center: Vector3 = data["p"]
		var rx: float = float(data["rx"])
		var ry: float = float(data["ry"])
		var bones: Vector4i = _station_bones(data)
		var weights: Vector4 = _station_weights(data)
		var ao: float = float(data.get("ao", 1.0))
		var extremity: float = float(data.get("ext", 0.0))
		var fur: float = float(data.get("fur", 1.0))
		for j: int in range(ring_width):
			var angle_index: int = j % segments
			var angle: float = TAU * float(angle_index) / float(segments) + phase + twist
			var cosine: float = cos(angle)
			var sine: float = sin(angle)
			if not is_equal_approx(exponent, 2.0):
				cosine = signf(cosine) * pow(absf(cosine), 2.0 / exponent)
				sine = signf(sine) * pow(absf(sine), 2.0 / exponent)
			var position: Vector3 = (
				center
				+ sides[index] * (rx * cosine)
				+ ups[index] * (ry * sine)
			)
			var belly: float = 0.0
			if belly_enabled:
				belly = clampf(-sin(angle - twist) * 1.5 - 0.15, 0.0, 1.0)
			_push_vertex(
				position,
				Vector3.UP,
				Color(belly, ao, extremity, fur),
				Vector2(arc / cell_size, cells_around * float(j) / float(segments)),
				role,
				bones,
				weights
			)

	_smooth_ring_normals(base_vertex, count, segments, ring_width, p_stations)
	for index: int in range(count - 1):
		for j: int in range(segments):
			var a: int = base_vertex + index * ring_width + j
			var b: int = a + ring_width
			var c: int = a + 1
			var d: int = b + 1
			_indices.append_array(PackedInt32Array([a, b, c, c, b, d]))

	if cap_start:
		_add_cap(
			p_stations[0],
			tangents[0],
			-1.0,
			base_vertex,
			segments,
			float(p_options.get("dome_start", -1.0)),
			dome,
			role
		)
	if cap_end:
		_add_cap(
			p_stations[count - 1],
			tangents[count - 1],
			1.0,
			base_vertex + (count - 1) * ring_width,
			segments,
			float(p_options.get("dome_end", -1.0)),
			dome,
			role
		)
	_record_part(p_part, base_vertex, base_triangle)


# Folha estreita (pena, espinho, tufo): loft de seção em losango.
func add_blade(
	p_part: StringName,
	p_base: Vector3,
	p_tip: Vector3,
	p_width: float,
	p_thickness: float,
	p_bone: int,
	p_options: Dictionary = {}
) -> void:
	var bend: Vector3 = p_options.get("bend", Vector3.ZERO)
	var width_side: Vector3 = p_options.get("side", Vector3.RIGHT)
	var tip_width: float = float(p_options.get("tip_width", 0.12))
	var mid: Vector3 = p_base.lerp(p_tip, 0.5) + bend
	var stations: Array = [
		station(p_base, p_width * 0.55, p_thickness, p_bone, {"ext": 0.0, "ao": 0.9}),
		station(p_base.lerp(p_tip, 0.3) + bend * 0.5, p_width, p_thickness * 0.9, p_bone, {"ext": 0.3}),
		station(mid, p_width * 0.92, p_thickness * 0.7, p_bone, {"ext": 0.5}),
		station(p_tip, p_width * tip_width, p_thickness * 0.2, p_bone, {"ext": 1.0}),
	]
	if p_options.has("bone_tip"):
		stations[2]["b2"] = p_options["bone_tip"]
		stations[2]["w2"] = 0.5
		stations[3]["b"] = p_options["bone_tip"]
	var options: Dictionary = {
		"segments": 4,
		"role": float(p_options.get("role", ROLE_FEATHER)),
		"belly": false,
		"side": width_side,
		"cap_start": true,
		"cap_end": true,
		"dome": 0.4,
		"phase": 0.0,
	}
	add_tube(p_part, stations, options)


func add_ellipsoid(
	p_part: StringName,
	p_center: Vector3,
	p_radii: Vector3,
	p_bone: int,
	p_options: Dictionary = {}
) -> void:
	var rings: int = int(p_options.get("rings", 5))
	var axis: Vector3 = p_options.get("axis", Vector3.FORWARD * -1.0)
	var axis_direction: Vector3 = axis.normalized()
	var stations: Array = []
	var extent: float = p_radii.z
	for k: int in range(rings):
		var t: float = (float(k) + 0.5) / float(rings)
		var along: float = (t - 0.5) * 2.0
		var profile: float = sqrt(maxf(1.0 - along * along, 0.0))
		stations.append(
			station(
				p_center + axis_direction * (along * extent),
				p_radii.x * profile,
				p_radii.y * profile,
				p_bone,
				{
					"ext": float(p_options.get("ext", 0.0)),
					"ao": float(p_options.get("ao", 1.0)),
					"fur": float(p_options.get("fur", 1.0)),
					"n": float(p_options.get("n", 2.0)),
				}
			)
		)
	var options: Dictionary = p_options.duplicate()
	options["dome_start"] = extent / float(rings)
	options["dome_end"] = extent / float(rings)
	if not options.has("segments"):
		options["segments"] = 8
	add_tube(p_part, stations, options)


# Esfera ocular: UV = coordenadas locais do disco (x, y) para pupila/íris no shader.
func add_eye(
	p_part: StringName,
	p_center: Vector3,
	p_radius: float,
	p_direction: Vector3,
	p_bone: int,
	p_segments: int = 8,
	p_rings: int = 5
) -> void:
	var base_vertex: int = _positions.size()
	var base_triangle: int = _indices.size() / 3
	var pole: Vector3 = p_direction.normalized()
	var side: Vector3 = Vector3.UP.cross(pole)
	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT
	side = side.normalized()
	var up: Vector3 = pole.cross(side).normalized()
	var bones: Vector4i = Vector4i(p_bone, 0, 0, 0)
	var weights: Vector4 = Vector4(1.0, 0.0, 0.0, 0.0)
	var ring_width: int = p_segments + 1
	for k: int in range(p_rings + 1):
		var polar: float = PI * float(k) / float(p_rings)
		var ring_radius: float = sin(polar)
		var depth: float = cos(polar)
		for j: int in range(ring_width):
			var azimuth: float = TAU * float(j % p_segments) / float(p_segments)
			var local: Vector3 = (
				side * (cos(azimuth) * ring_radius)
				+ up * (sin(azimuth) * ring_radius)
				+ pole * depth
			)
			var rest: Vector3 = p_center + local * p_radius
			_positions.append(rest)
			_normals.append(local.normalized())
			_colors.append(Color(0.0, 1.0, 0.0, 0.0))
			_uvs.append(Vector2(cos(azimuth) * ring_radius, sin(azimuth) * ring_radius))
			_custom.append_array(PackedFloat32Array([rest.x, rest.y, rest.z, ROLE_EYE]))
			_push_weights(bones, weights)
	for k: int in range(p_rings):
		for j: int in range(p_segments):
			var a: int = base_vertex + k * ring_width + j
			var b: int = a + ring_width
			var c: int = a + 1
			var d: int = b + 1
			if k > 0:
				_indices.append_array(PackedInt32Array([a, c, b]))
			if k < p_rings - 1:
				_indices.append_array(PackedInt32Array([c, d, b]))
	_record_part(p_part, base_vertex, base_triangle)


func build_mesh(p_bounds_margin: float = 0.6) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _positions
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	arrays[Mesh.ARRAY_TEX_UV] = _uvs
	arrays[Mesh.ARRAY_CUSTOM0] = _custom
	arrays[Mesh.ARRAY_BONES] = _bone_ids
	arrays[Mesh.ARRAY_WEIGHTS] = _bone_weights
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(
		Mesh.PRIMITIVE_TRIANGLES,
		arrays,
		[],
		{},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	)
	mesh.custom_aabb = mesh.get_aabb().grow(p_bounds_margin)
	return mesh


func _station_bones(p_data: Dictionary) -> Vector4i:
	return Vector4i(
		int(p_data["b"]),
		int(p_data.get("b2", 0)),
		int(p_data.get("b3", 0)),
		int(p_data.get("b4", 0))
	)


func _station_weights(p_data: Dictionary) -> Vector4:
	var second: float = float(p_data.get("w2", 0.0))
	var third: float = float(p_data.get("w3", 0.0))
	var fourth: float = float(p_data.get("w4", 0.0))
	return Vector4(maxf(1.0 - second - third - fourth, 0.0), second, third, fourth)


func _push_vertex(
	p_position: Vector3,
	p_normal: Vector3,
	p_color: Color,
	p_uv: Vector2,
	p_role: float,
	p_bones: Vector4i,
	p_weights: Vector4
) -> void:
	_positions.append(p_position)
	_normals.append(p_normal)
	_colors.append(p_color)
	_uvs.append(p_uv)
	_custom.append_array(
		PackedFloat32Array([p_position.x, p_position.y, p_position.z, p_role])
	)
	_push_weights(p_bones, p_weights)


func _push_weights(p_bones: Vector4i, p_weights: Vector4) -> void:
	_bone_ids.append_array(
		PackedInt32Array([p_bones.x, p_bones.y, p_bones.z, p_bones.w])
	)
	_bone_weights.append_array(
		PackedFloat32Array([p_weights.x, p_weights.y, p_weights.z, p_weights.w])
	)


func _smooth_ring_normals(
	p_base: int,
	p_count: int,
	p_segments: int,
	p_ring_width: int,
	p_stations: Array
) -> void:
	for index: int in range(p_count):
		var previous_ring: int = maxi(index - 1, 0)
		var next_ring: int = mini(index + 1, p_count - 1)
		var center: Vector3 = p_stations[index]["p"]
		for j: int in range(p_segments):
			var around_before: int = (j - 1 + p_segments) % p_segments
			var around_after: int = (j + 1) % p_segments
			var along: Vector3 = (
				_positions[p_base + next_ring * p_ring_width + j]
				- _positions[p_base + previous_ring * p_ring_width + j]
			)
			var around: Vector3 = (
				_positions[p_base + index * p_ring_width + around_after]
				- _positions[p_base + index * p_ring_width + around_before]
			)
			var normal: Vector3 = around.cross(along)
			if normal.length_squared() < 0.00000001:
				normal = _positions[p_base + index * p_ring_width + j] - center
			if normal.length_squared() < 0.00000001:
				normal = Vector3.UP
			normal = normal.normalized()
			_normals[p_base + index * p_ring_width + j] = normal
			if j == 0:
				_normals[p_base + index * p_ring_width + p_segments] = normal


func _add_cap(
	p_station: Dictionary,
	p_tangent: Vector3,
	p_direction: float,
	p_ring_start: int,
	p_segments: int,
	p_dome_length: float,
	p_dome: float,
	p_role: float
) -> void:
	var radius: float = minf(float(p_station["rx"]), float(p_station["ry"]))
	var offset: float = p_dome_length if p_dome_length >= 0.0 else radius * p_dome
	var apex: Vector3 = (p_station["p"] as Vector3) + p_tangent * (p_direction * offset)
	var apex_index: int = _positions.size()
	_push_vertex(
		apex,
		p_tangent * p_direction,
		Color(0.0, float(p_station.get("ao", 1.0)), float(p_station.get("ext", 0.0)), float(p_station.get("fur", 1.0))),
		Vector2.ZERO,
		p_role,
		_station_bones(p_station),
		_station_weights(p_station)
	)
	for j: int in range(p_segments):
		var a: int = p_ring_start + j
		var b: int = a + 1
		if p_direction < 0.0:
			_indices.append_array(PackedInt32Array([apex_index, a, b]))
		else:
			_indices.append_array(PackedInt32Array([apex_index, b, a]))


func _record_part(p_part: StringName, p_base_vertex: int, p_base_triangle: int) -> void:
	_part_triangles[p_part] = (
		int(_part_triangles.get(p_part, 0))
		+ _indices.size() / 3
		- p_base_triangle
	)
	_part_vertices[p_part] = (
		int(_part_vertices.get(p_part, 0))
		+ _positions.size()
		- p_base_vertex
	)
