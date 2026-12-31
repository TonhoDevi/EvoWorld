extends RefCounted

# Peças compartilhadas pelos planos corporais: pesos de cadeia, cauda, olhos e orelhas.

const LoftScript = preload("res://src/3d/creatures/loft_mesh_builder.gd")


# Cadeia de ossos igualmente espaçados: t em 0..1 vira {b, b2, w2}.
static func chain_weights(p_chain: Array, p_t: float) -> Dictionary:
	var last: int = p_chain.size() - 1
	var scaled: float = clampf(p_t, 0.0, 1.0) * float(last)
	var index: int = mini(int(floor(scaled)), last - 1)
	var fraction: float = scaled - float(index)
	return {
		"b": int(p_chain[index]),
		"b2": int(p_chain[index + 1]),
		"w2": fraction,
	}


# Tronco: pelve -> costelas -> peito; z_t em 0..1 do quadril ao ombro.
static func trunk_weights(p_pelvis: int, p_ribs: int, p_chest: int, p_t: float) -> Dictionary:
	var t: float = clampf(p_t, 0.0, 1.0)
	var middle: float = sin(t * PI) * 0.5
	return {
		"b": p_pelvis,
		"b2": p_chest,
		"w2": t * (1.0 - middle),
		"b3": p_ribs,
		"w3": middle,
	}


static func merge_extra(p_extra: Dictionary, p_weights: Dictionary) -> Dictionary:
	var result: Dictionary = p_weights.duplicate()
	result.merge(p_extra, true)
	return result


# Cauda em cadeia de 4 ossos; p_curve levanta a ponta; p_sway_side dá curva lateral.
static func add_tail(
	p_builder: RefCounted,
	p_spec: RefCounted,
	p_parent: int,
	p_base: Vector3,
	p_length: float,
	p_base_radius: float,
	p_bulge: float,
	p_tip_radius: float,
	p_curve: float,
	p_segments: int,
	p_role: float = LoftScript.ROLE_TAIL
) -> Array:
	var bones: Array = []
	var points: Array[Vector3] = []
	var parent: int = p_parent
	for k: int in range(5):
		var t: float = float(k) / 4.0
		var point: Vector3 = p_base + Vector3(
			0.0,
			p_length * p_curve * pow(t, 1.7),
			-p_length * t
		)
		points.append(point)
	for k: int in range(4):
		parent = p_spec.add_bone("tail%d" % (k + 1), parent, points[k])
		bones.append(parent)
	var stations: Array = []
	var samples: int = 9
	for s: int in range(samples):
		var t: float = float(s) / float(samples - 1)
		var scaled: float = t * 4.0
		var segment: int = mini(int(floor(scaled)), 3)
		var fraction: float = scaled - float(segment)
		var position: Vector3 = points[segment].lerp(points[segment + 1], fraction)
		var envelope: float = lerpf(p_base_radius, p_tip_radius, pow(t, 0.9))
		envelope += p_bulge * sin(clampf(t * 1.25, 0.0, 1.0) * PI) * 0.5
		var weights: Dictionary = {"b2": bones[mini(segment + 1, 3)], "w2": fraction}
		if segment >= 3:
			weights = {}
		stations.append(
			LoftScript.station(
				position,
				envelope,
				envelope * 0.96,
				bones[mini(segment, 3)],
				merge_extra({"ext": clampf((t - 0.7) / 0.3, 0.0, 1.0)}, weights)
			)
		)
	p_builder.add_tube(
		&"tail",
		stations,
		{
			"segments": p_segments,
			"role": p_role,
			"belly": true,
			"side": Vector3.LEFT,
			"dome_start": p_base_radius * 0.3,
			"dome_end": p_tip_radius * 0.9,
		}
	)
	return bones


static func add_eyes(
	p_builder: RefCounted,
	p_spec: RefCounted,
	p_head: int,
	p_centers: Array[Vector3],
	p_radius: float,
	p_directions: Array[Vector3]
) -> Array:
	var bones: Array = []
	for index: int in range(2):
		var bone: int = p_spec.add_bone(
			"eye_l" if index == 0 else "eye_r",
			p_head,
			p_centers[index]
		)
		bones.append(bone)
		p_builder.add_eye(&"eyes", p_centers[index], p_radius, p_directions[index], bone)
	return bones


# Orelha achatada (largura lateral) com ponta em osso próprio para balançar.
static func add_ear(
	p_builder: RefCounted,
	p_spec: RefCounted,
	p_head: int,
	p_name: String,
	p_base: Vector3,
	p_tip: Vector3,
	p_width: float,
	p_thickness: float,
	p_cup: float = 0.0
) -> int:
	var base_bone: int = p_spec.add_bone(p_name, p_head, p_base)
	var tip_bone: int = p_spec.add_bone("%s_tip" % p_name, base_bone, p_base.lerp(p_tip, 0.55))
	var stations: Array = []
	var count: int = 6
	for k: int in range(count):
		var t: float = float(k) / float(count - 1)
		var width: float = p_width * (1.0 - pow(t, 1.5) * 0.92) * (0.78 + 0.22 * sin(t * PI * 0.9 + 0.5))
		var curved: Vector3 = p_base.lerp(p_tip, t) + Vector3(0.0, 0.0, -p_cup * sin(t * PI))
		var weights: Dictionary = {"b2": tip_bone, "w2": clampf(t * 1.4 - 0.2, 0.0, 1.0)}
		stations.append(
			LoftScript.station(
				curved,
				maxf(width, 0.004),
				p_thickness * (1.0 - t * 0.5),
				base_bone,
				merge_extra({"ext": t, "fur": 0.8}, weights)
			)
		)
	p_builder.add_tube(
		StringName(p_name),
		stations,
		{
			"segments": 6,
			"role": LoftScript.ROLE_EAR,
			"belly": true,
			"side": Vector3.RIGHT,
			"dome_start": p_thickness,
			"dome_end": 0.006,
		}
	)
	return base_bone
