extends RefCounted

# Plano corporal do mamífero: tronco+pescoço+cabeça em um loft contínuo,
# mandíbula, orelhas, chifres, cauda em cadeia e quatro patas com dedos.

const LoftScript = preload("res://src/3d/creatures/loft_mesh_builder.gd")
const SkeletonSpecScript = preload("res://src/3d/creatures/creature_skeleton_spec.gd")
const LimbScript = preload("res://src/3d/creatures/limb_builder.gd")
const PartsScript = preload("res://src/3d/creatures/body_plan_parts.gd")

const TRUNK_SEGMENTS: int = 12
const NECK_BONES: int = 3


static func build(a: Dictionary) -> Dictionary:
	var g: float = float(a["girth"])
	var tl: float = float(a["trunk_len"])
	var leg: float = float(a["leg_len"])
	var lt: float = float(a["leg_thick"])
	var arch: float = float(a["back_arch"])
	var hw: float = float(a["head_w"])
	var hh: float = float(a["head_h"])
	var hl: float = float(a["head_len"])
	var fat: float = float(a["fat"])

	var hip_y: float = 0.50 * leg + 0.08
	var yc: float = hip_y + 0.03
	var rx_body: float = 0.215 * g
	var ry_body: float = 0.235 * lerpf(g, 1.0, 0.45)
	var z_hip: float = -0.52 * tl
	var z_shoulder: float = 0.16 * tl
	var z_rump: float = z_hip - 0.28 * tl
	var z_chest: float = z_shoulder + 0.12 * tl
	var sag: float = 0.035 * fat

	var spec: RefCounted = SkeletonSpecScript.new()
	var builder: RefCounted = LoftScript.new()
	builder.cell_size = 0.075

	var root: int = spec.add_bone("root", -1, Vector3(0.0, yc, (z_hip + z_shoulder) * 0.5))
	var pelvis: int = spec.add_bone("pelvis", root, Vector3(0.0, yc, z_hip))
	var ribs: int = spec.add_bone("ribs", root, Vector3(0.0, yc, (z_hip + z_shoulder) * 0.5))
	var chest: int = spec.add_bone("chest", root, Vector3(0.0, yc, z_shoulder))

	var neck_angle: float = lerpf(0.30, 0.85, float(a["neck_rise"]))
	var neck_length: float = 0.34 * float(a["neck_len"])
	var neck_base: Vector3 = Vector3(0.0, yc + 0.04, z_chest - 0.04)
	var head_base: Vector3 = neck_base + Vector3(
		0.0,
		sin(neck_angle) * neck_length,
		cos(neck_angle) * neck_length
	)
	var neck: Array = []
	var neck_parent: int = chest
	for k: int in range(NECK_BONES):
		var point: Vector3 = neck_base.lerp(head_base, float(k) / float(NECK_BONES))
		neck_parent = spec.add_bone("neck%d" % (k + 1), neck_parent, point)
		neck.append(neck_parent)
	var head: int = spec.add_bone("head", neck_parent, head_base)
	var neck_chain: Array = neck.duplicate()
	neck_chain.append(head)

	var pitch: float = -0.22
	var forward: Vector3 = Vector3(0.0, sin(pitch), cos(pitch))
	var upward: Vector3 = Vector3(0.0, cos(pitch), -sin(pitch))
	var jaw_pivot: Vector3 = head_base + forward * (0.06 * hl) + upward * (-0.085 * hh)
	var jaw: int = spec.add_bone("jaw", head, jaw_pivot)

	var stations: Array = []
	var trunk_profile: Array = [
		[0.00, 0.50, 0.50, 0.0],
		[0.07, 0.80, 0.80, 0.0],
		[0.18, 0.98, 0.98, 0.0],
		[0.34, 0.92, 0.91, 0.18],
		[0.52, 0.97, 0.96, 0.45],
		[0.70, 1.04, 1.04, 0.75],
		[0.86, 1.06, 1.05, 0.95],
		[1.00, 0.92, 0.95, 1.0],
	]
	for entry: Array in trunk_profile:
		var t: float = float(entry[0])
		var z: float = lerpf(z_rump, z_chest, t)
		var span: float = (z - z_hip) / (z_shoulder - z_hip)
		var arch_lift: float = arch * 0.075 * (1.0 - pow(2.0 * t - 1.0, 2.0))
		var y: float = yc + arch_lift - sag * float(entry[3]) * 0.6
		var ry: float = ry_body * float(entry[2]) * (1.0 + 0.10 * fat * float(entry[3]))
		stations.append(
			LoftScript.station(
				Vector3(0.0, y, z),
				rx_body * float(entry[1]),
				ry,
				pelvis,
				PartsScript.merge_extra(
					{"ao": 1.0, "n": 2.3},
					PartsScript.trunk_weights(pelvis, ribs, chest, span)
				)
			)
		)

	var neck_stations: Array = [
		[0.36, 0.76, 0.78],
		[0.62, 0.68, 0.70],
	]
	for entry: Array in neck_stations:
		var t: float = float(entry[0])
		var point: Vector3 = neck_base.lerp(head_base, t)
		var weights: Dictionary = PartsScript.chain_weights(neck_chain, t)
		stations.append(
			LoftScript.station(
				point,
				rx_body * float(entry[1]) * 0.80,
				ry_body * float(entry[2]) * 0.80,
				int(weights["b"]),
				PartsScript.merge_extra({"ao": 0.95, "n": 2.2}, weights)
			)
		)

	var head_stations: Array = [
		[-0.04, 0.17, 0.17, 0.0, 0.0],
		[0.02, 0.200, 0.190, 0.020, 0.0],
		[0.13, 0.225, 0.208, 0.030, 0.0],
		[0.25, 0.200, 0.186, 0.020, 0.05],
		[0.34, 0.140, 0.128, -0.010, 0.2],
		[0.46, 0.102, 0.096, -0.030, 0.4],
		[0.56, 0.078, 0.074, -0.036, 0.7],
		[0.63, 0.052, 0.052, -0.036, 1.0],
	]
	for entry: Array in head_stations:
		var s: float = float(entry[0]) * hl
		var point: Vector3 = head_base + forward * s + upward * (float(entry[3]) * hh)
		var weights: Dictionary = {"b": head}
		if float(entry[0]) < 0.02:
			weights = {"b": neck[NECK_BONES - 1], "b2": head, "w2": 0.6}
		var width_scale: float = hw if float(entry[0]) < 0.3 else lerpf(hw, 1.0, 0.5)
		stations.append(
			LoftScript.station(
				point,
				float(entry[1]) * width_scale,
				float(entry[2]) * hh,
				int(weights["b"]),
				PartsScript.merge_extra({"ext": float(entry[4]) * 0.5, "ao": 1.0, "n": 2.15}, weights)
			)
		)
	builder.add_tube(
		&"torso_head",
		stations,
		{
			"segments": TRUNK_SEGMENTS,
			"role": LoftScript.ROLE_BODY,
			"dome_start": 0.12,
			"dome_end": 0.03,
		}
	)

	var jaw_stations: Array = []
	for k: int in range(5):
		var t: float = float(k) / 4.0
		var s: float = lerpf(0.04, 0.50, t) * hl
		var radius: float = lerpf(0.058, 0.026, pow(t, 0.8)) * hw
		var point: Vector3 = head_base + forward * s + upward * (lerpf(-0.092, -0.058, t) * hh)
		jaw_stations.append(
			LoftScript.station(
				point,
				radius,
				radius * 0.78,
				jaw,
				{"ext": t * 0.5, "ao": 0.85, "fur": 0.5}
			)
		)
	builder.add_tube(
		&"jaw",
		jaw_stations,
		{"segments": 8, "role": LoftScript.ROLE_HEAD, "dome_start": 0.03, "dome_end": 0.02}
	)

	var nose_center: Vector3 = head_base + forward * (0.625 * hl) + upward * (-0.034 * hh)
	builder.add_ellipsoid(
		&"nose",
		nose_center,
		Vector3(0.036, 0.028, 0.030),
		head,
		{"rings": 4, "segments": 7, "role": LoftScript.ROLE_NOSE, "axis": forward}
	)

	var eye_radius: float = 0.047 * float(a["eye_size"])
	var eye_forward: float = 0.215 * hl
	var eye_height: float = 0.046 * hh
	var eye_half_width: float = 0.168 * hw
	var eye_centers: Array[Vector3] = [
		head_base + forward * eye_forward + upward * eye_height + Vector3(eye_half_width, 0.0, 0.0),
		head_base + forward * eye_forward + upward * eye_height + Vector3(-eye_half_width, 0.0, 0.0),
	]
	var eye_directions: Array[Vector3] = [
		(forward * 0.8 + Vector3(0.62, 0.05, 0.0)).normalized(),
		(forward * 0.8 + Vector3(-0.62, 0.05, 0.0)).normalized(),
	]
	var eyes: Array = PartsScript.add_eyes(
		builder, spec, head, eye_centers, eye_radius, eye_directions
	)

	var ears: Array = []
	var ear_scale: float = float(a["ear_scale"])
	var ear_tilt: float = float(a["ear_tilt"])
	for index: int in range(2):
		var side: float = 1.0 if index == 0 else -1.0
		var ear_base: Vector3 = (
			head_base + forward * (0.085 * hl) + upward * (0.150 * hh) + Vector3(side * 0.105 * hw, 0.0, 0.0)
		)
		var ear_height: float = 0.27 * ear_scale
		var ear_tip: Vector3 = (
			ear_base
			+ Vector3(side * lerpf(0.04, 0.12, ear_tilt) * ear_scale, ear_height, -0.035 * ear_scale)
		)
		ears.append(
			PartsScript.add_ear(
				builder,
				spec,
				head,
				"ear_l" if index == 0 else "ear_r",
				ear_base,
				ear_tip,
				0.075 * ear_scale,
				0.017,
				0.02 * ear_scale
			)
		)

	var horn_scale: float = float(a["horn_scale"])
	if horn_scale > 0.2:
		for index: int in range(2):
			var side: float = 1.0 if index == 0 else -1.0
			var base: Vector3 = (
				head_base + forward * (0.10 * hl) + upward * (0.185 * hh) + Vector3(side * 0.08 * hw, 0.0, 0.0)
			)
			var curl: float = float(a["horn_curl"])
			var horn_stations: Array = []
			for k: int in range(6):
				var t: float = float(k) / 5.0
				var reach: float = 0.30 * horn_scale
				var point: Vector3 = base + Vector3(
					side * (0.05 + 0.10 * t) * horn_scale,
					reach * sin(t * lerpf(1.3, 1.8, curl)),
					-reach * 0.55 * t * t * lerpf(0.6, 1.2, curl)
				)
				var radius: float = lerpf(0.036, 0.008, pow(t, 0.85)) * lerpf(0.9, 1.15, horn_scale)
				horn_stations.append(
					LoftScript.station(point, radius, radius, head, {"ext": t, "fur": 0.0, "ao": 0.9})
				)
			builder.add_tube(
				StringName("horn_%d" % index),
				horn_stations,
				{"segments": 6, "role": LoftScript.ROLE_KERATIN, "belly": false, "dome_end": 0.008}
			)

	var tail_length: float = 0.60 * float(a["tail_len"])
	var tail_thick: float = float(a["tail_thick"])
	var tail_bones: Array = PartsScript.add_tail(
		builder,
		spec,
		pelvis,
		Vector3(0.0, yc + 0.035 + arch * 0.05, z_rump + 0.05),
		tail_length,
		0.058 * tail_thick,
		0.06 * tail_thick * (0.6 + float(a["coat_length"])),
		0.026 * tail_thick,
		lerpf(0.05, 0.32, float(a["tail_curl"])),
		8
	)

	var legs: Array = []
	var leg_x: float = rx_body * 0.78
	var ankle_front: float = 0.095
	var ankle_hind: float = 0.15 + 0.03 * (leg - 1.0)
	for index: int in range(4):
		var side: float = 1.0 if index % 2 == 0 else -1.0
		var is_front: bool = index < 2
		var z_joint: float = z_shoulder if is_front else z_hip
		var joints: Dictionary = {}
		var style: Dictionary = {}
		if is_front:
			joints = {
				"H": Vector3(side * leg_x, yc - 0.03, z_joint + 0.01),
				"K": Vector3(side * leg_x * 0.96, hip_y * 0.52, z_joint - 0.05),
				"A": Vector3(side * leg_x * 0.94, ankle_front, z_joint + 0.01),
				"F": Vector3(side * leg_x * 0.94, 0.036, z_joint + 0.075),
			}
			style = {
				"thickness": 0.060 * lt,
				"depth": 1.12,
				"thigh": 1.05,
				"shin": 0.62,
				"paw_width": 0.052 * lt * float(a["foot_size"]),
				"paw_height": 0.036,
				"toes": 3,
				"toe_length": 0.052,
				"toe_spread": 0.040,
			}
		else:
			joints = {
				"H": Vector3(side * leg_x, yc - 0.02, z_joint),
				"K": Vector3(side * leg_x * 0.98, hip_y * 0.44, z_joint + 0.15),
				"A": Vector3(side * leg_x * 0.94, ankle_hind, z_joint - 0.07),
				"F": Vector3(side * leg_x * 0.94, 0.036, z_joint + 0.01),
			}
			style = {
				"thickness": 0.072 * lt,
				"depth": 1.30,
				"thigh": 1.14,
				"shin": 0.52,
				"paw_width": 0.052 * lt * float(a["foot_size"]),
				"paw_height": 0.036,
				"toes": 3,
				"toe_length": 0.052,
				"toe_spread": 0.040,
			}
		style["segments"] = 8
		var descriptor: Dictionary = LimbScript.add_leg(
			builder,
			spec,
			"leg_%s%s" % ["f" if is_front else "h", "l" if side > 0.0 else "r"],
			chest if is_front else pelvis,
			joints,
			style
		)
		descriptor["front"] = is_front
		descriptor["side"] = side
		descriptor["phase"] = [0.0, 0.5, 0.5, 0.0][index]
		legs.append(descriptor)

	return {
		"form": 0,
		"spec": spec,
		"mesh": builder.build_mesh(),
		"builder": builder,
		"refs": {
			"root": root,
			"pelvis": pelvis,
			"ribs": ribs,
			"chest": chest,
			"neck": neck,
			"head": head,
			"jaw": jaw,
			"eyes": eyes,
			"ears": ears,
			"tail": tail_bones,
		},
		"legs": legs,
		"gait": &"trot",
		"stand_height": yc,
		"trunk_center_z": (z_hip + z_shoulder) * 0.5,
		"footprint": Vector2(rx_body + 0.16, (z_chest - z_rump) * 0.5 + 0.25),
		"head_base": head_base,
		"head_forward": forward,
		"head_up": upward,
		"lateral_pole": 0.0,
	}
