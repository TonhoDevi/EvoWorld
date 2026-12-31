extends RefCounted

# Perna articulada reutilizada pelas três formas: ombro/quadril, cotovelo/joelho,
# tornozelo, pé e dedos. Cria os 4 ossos da cadeia e a malha contínua da perna.

const LoftScript = preload("res://src/3d/creatures/loft_mesh_builder.gd")


# p_joints: H (quadril/ombro), K (joelho/cotovelo), A (tornozelo/pulso), F (base dos dedos).
# p_style: thickness, depth, paw_width, paw_height, toes, toe_length, toe_spread,
#          claw (0..1), segments, taper, role.
static func add_leg(
	p_builder: RefCounted,
	p_spec: RefCounted,
	p_prefix: String,
	p_parent: int,
	p_joints: Dictionary,
	p_style: Dictionary
) -> Dictionary:
	var hip: Vector3 = p_joints["H"]
	var knee: Vector3 = p_joints["K"]
	var ankle: Vector3 = p_joints["A"]
	var front: Vector3 = p_joints["F"]
	var upper: int = p_spec.add_bone("%s_upper" % p_prefix, p_parent, hip)
	var lower: int = p_spec.add_bone("%s_lower" % p_prefix, upper, knee)
	var foot: int = p_spec.add_bone("%s_foot" % p_prefix, lower, ankle)
	var toe: int = p_spec.add_bone("%s_toe" % p_prefix, foot, front)

	var thickness: float = float(p_style.get("thickness", 0.08))
	var depth: float = float(p_style.get("depth", 1.15))
	var paw_width: float = float(p_style.get("paw_width", 0.06))
	var paw_height: float = float(p_style.get("paw_height", 0.04))
	var segments: int = int(p_style.get("segments", 8))
	var role: float = float(p_style.get("role", LoftScript.ROLE_LIMB))
	var thigh: float = float(p_style.get("thigh", 1.0))
	var shin: float = float(p_style.get("shin", 0.5))
	var tag: StringName = StringName(p_prefix)

	var stations: Array = [
		LoftScript.station(
			hip + (knee - hip) * -0.14,
			thickness * thigh,
			thickness * thigh * depth,
			upper,
			{"fur": 1.0, "ao": 0.8}
		),
		LoftScript.station(
			hip + (knee - hip) * 0.26,
			thickness * thigh,
			thickness * thigh * depth * 1.04,
			upper,
			{"fur": 1.0}
		),
		LoftScript.station(
			hip + (knee - hip) * 0.66,
			thickness * lerpf(thigh, 0.8, 0.6),
			thickness * lerpf(thigh * depth, 0.9, 0.6),
			upper,
			{"b2": lower, "w2": 0.12}
		),
		LoftScript.station(
			knee,
			thickness * 0.78,
			thickness * 0.78 * lerpf(depth, 1.0, 0.5),
			upper,
			{"b2": lower, "w2": 0.5, "ext": 0.15}
		),
		LoftScript.station(
			knee + (ankle - knee) * 0.40,
			thickness * lerpf(0.78, shin, 0.6),
			thickness * lerpf(0.78, shin, 0.6),
			lower,
			{"ext": 0.3}
		),
		LoftScript.station(
			knee + (ankle - knee) * 0.86,
			thickness * shin,
			thickness * shin,
			lower,
			{"ext": 0.5}
		),
		LoftScript.station(
			ankle,
			thickness * (shin + 0.04),
			thickness * (shin + 0.02),
			lower,
			{"b2": foot, "w2": 0.5, "ext": 0.6}
		),
		LoftScript.station(
			ankle + (front - ankle) * 0.5,
			paw_width * 0.92,
			paw_height * 1.1,
			foot,
			{"ext": 0.9}
		),
		LoftScript.station(
			front,
			paw_width,
			paw_height,
			foot,
			{"b2": toe, "w2": 0.25, "ext": 1.0, "ao": 0.85}
		),
	]
	p_builder.add_tube(
		tag,
		stations,
		{
			"segments": segments,
			"role": role,
			"belly": false,
			"side": Vector3.RIGHT,
			"dome_start": thickness * 0.5,
			"dome_end": paw_height * 0.55,
		}
	)

	var toe_count: int = int(p_style.get("toes", 3))
	var toe_length: float = float(p_style.get("toe_length", 0.05))
	var toe_spread: float = float(p_style.get("toe_spread", 0.05))
	var claw: float = float(p_style.get("claw", 0.0))
	var toe_radius: float = float(p_style.get("toe_radius", paw_width * 0.42))
	var forward: Vector3 = (front - ankle)
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD * -1.0
	var toe_tag: StringName = StringName("%s_toes" % p_prefix)
	for index: int in range(toe_count):
		var lateral: float = (float(index) - float(toe_count - 1) * 0.5)
		var base: Vector3 = (
			front
			+ Vector3(lateral * toe_spread * 0.8, -paw_height * 0.15, -toe_length * 0.2)
		)
		var tip: Vector3 = (
			front
			+ Vector3(lateral * toe_spread * 1.25, -paw_height * 0.55, toe_length)
		)
		var toe_stations: Array = [
			LoftScript.station(base, toe_radius, toe_radius * 0.82, toe, {"ext": 0.9}),
			LoftScript.station(
				base.lerp(tip, 0.6),
				toe_radius * 0.92,
				toe_radius * 0.76,
				toe,
				{"ext": 1.0}
			),
			LoftScript.station(tip, toe_radius * 0.7, toe_radius * 0.6, toe, {"ext": 1.0}),
		]
		p_builder.add_tube(
			toe_tag,
			toe_stations,
			{
				"segments": 5,
				"role": role,
				"belly": false,
				"cap_start": false,
				"dome_end": toe_radius * 0.5,
			}
		)
		if claw > 0.01:
			var claw_tip: Vector3 = tip + Vector3(lateral * 0.01, -paw_height * 0.25, toe_length * 0.75 * claw)
			p_builder.add_tube(
				StringName("%s_claws" % p_prefix),
				[
					LoftScript.station(tip, toe_radius * 0.52, toe_radius * 0.46, toe, {"ext": 1.0}),
					LoftScript.station(claw_tip, toe_radius * 0.14, toe_radius * 0.12, toe, {"ext": 1.0}),
				],
				{
					"segments": 4,
					"role": LoftScript.ROLE_KERATIN,
					"belly": false,
					"cap_start": false,
					"dome_end": toe_radius * 0.15,
				}
			)
	var rest_axis: Vector3 = (ankle - hip).normalized()
	var bend: Vector3 = (knee - hip) - rest_axis * (knee - hip).dot(rest_axis)
	if bend.length_squared() < 0.000001:
		bend = Vector3(0.0, 0.0, 1.0)
	return {
		"prefix": p_prefix,
		"upper": upper,
		"lower": lower,
		"foot": foot,
		"toe": toe,
		"H": hip,
		"K": knee,
		"A": ankle,
		"F": front,
		"parent": p_parent,
		"parent_rest": p_spec.rest_positions[p_parent],
		"len_upper": hip.distance_to(knee),
		"len_lower": knee.distance_to(ankle),
		"dir_upper": (knee - hip).normalized(),
		"dir_lower": (ankle - knee).normalized(),
		"pole": bend.normalized(),
		"phase": 0.0,
	}
