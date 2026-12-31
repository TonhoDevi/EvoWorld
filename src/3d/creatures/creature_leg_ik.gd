extends RefCounted

# IK analítico de duas articulações e marcha procedural, em espaço do esqueleto.
# O rig só lê pose/velocidade: nada aqui altera estado de simulação.

const STANCE_DUTY: Dictionary = {&"trot": 0.52, &"crawl": 0.68, &"biped": 0.58}


# Compensa o balanço do ombro/quadril: fase 0..1 -> deslocamento do tornozelo.
# Retorna Vector3(x lateral, y elevação, z avanço) relativo ao tornozelo de repouso.
static func foot_offset(
	p_phase: float,
	p_gait: StringName,
	p_stride: float,
	p_lift: float,
	p_blend: float
) -> Vector3:
	var duty: float = float(STANCE_DUTY.get(p_gait, 0.55))
	var phase: float = fposmod(p_phase, 1.0)
	var z_offset: float = 0.0
	var lift: float = 0.0
	if phase < duty:
		z_offset = p_stride * (0.5 - phase / duty)
	else:
		var swing: float = (phase - duty) / (1.0 - duty)
		var eased: float = swing * swing * (3.0 - 2.0 * swing)
		z_offset = p_stride * (-0.5 + eased)
		lift = sin(swing * PI) * p_lift
	return Vector3(0.0, lift * p_blend, z_offset * p_blend)


static func stance_fraction(p_gait: StringName) -> float:
	return float(STANCE_DUTY.get(p_gait, 0.55))


# Resolve o par ombro/cotovelo (ou quadril/joelho) para que o tornozelo alcance p_ankle.
# p_foot_pitch: giro global do pé (positivo aponta os dedos para baixo).
static func solve_leg(
	p_skeleton: Skeleton3D,
	p_leg: Dictionary,
	p_ankle: Vector3,
	p_foot_pitch: float,
	p_toe_curl: float
) -> float:
	var parent: int = int(p_leg["parent"])
	var parent_global: Transform3D = p_skeleton.get_bone_global_pose(parent)
	var parent_rotation: Quaternion = parent_global.basis.get_rotation_quaternion()
	var hip: Vector3 = parent_global * ((p_leg["H"] as Vector3) - (p_leg["parent_rest"] as Vector3))
	var length_upper: float = float(p_leg["len_upper"])
	var length_lower: float = float(p_leg["len_lower"])
	var to_target: Vector3 = p_ankle - hip
	var distance: float = clampf(
		to_target.length(),
		absf(length_upper - length_lower) + 0.002,
		length_upper + length_lower - 0.002
	)
	var direction: Vector3 = (
		to_target.normalized() if to_target.length_squared() > 0.000001 else Vector3.DOWN
	)
	var cosine: float = clampf(
		(length_upper * length_upper + distance * distance - length_lower * length_lower)
		/ (2.0 * length_upper * distance),
		-1.0,
		1.0
	)
	var sine: float = sqrt(maxf(1.0 - cosine * cosine, 0.0))
	var pole: Vector3 = parent_rotation * (p_leg["pole"] as Vector3)
	pole -= direction * pole.dot(direction)
	if pole.length_squared() < 0.000001:
		pole = Vector3.FORWARD * -1.0
	pole = pole.normalized()
	var knee: Vector3 = hip + direction * (length_upper * cosine) + pole * (length_upper * sine)
	var ankle: Vector3 = hip + direction * distance
	var upper_rotation: Quaternion = Quaternion(
		p_leg["dir_upper"] as Vector3, (knee - hip).normalized()
	)
	var lower_rotation: Quaternion = Quaternion(
		p_leg["dir_lower"] as Vector3, (ankle - knee).normalized()
	)
	var foot_rotation: Quaternion = Quaternion(Vector3.RIGHT, p_foot_pitch)
	p_skeleton.set_bone_pose_rotation(
		int(p_leg["upper"]), parent_rotation.inverse() * upper_rotation
	)
	p_skeleton.set_bone_pose_rotation(
		int(p_leg["lower"]), upper_rotation.inverse() * lower_rotation
	)
	p_skeleton.set_bone_pose_rotation(
		int(p_leg["foot"]), lower_rotation.inverse() * foot_rotation
	)
	p_skeleton.set_bone_pose_rotation(
		int(p_leg["toe"]), Quaternion(Vector3.RIGHT, p_toe_curl)
	)
	return distance
