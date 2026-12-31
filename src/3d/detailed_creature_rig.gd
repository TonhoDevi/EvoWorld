class_name DetailedCreatureRig
extends Node3D

const CreatureStateScript = preload("res://src/creatures/creature_state.gd")
const CreaturePresentationScript = preload("res://src/creatures/presentation/creature_presentation.gd")
const LifeFormScript = preload("res://src/creatures/life_form.gd")

const LEG_COUNT: int = 4

var creature_id: int = -1
var life_form: int = LifeFormScript.Kind.MAMMAL
var _body_root: Node3D = null
var _neck_root: Node3D = null
var _head_root: Node3D = null
var _tail_root: Node3D = null
var _leg_roots: Array[Node3D] = []
var _fur_material: StandardMaterial3D = null
var _accent_material: StandardMaterial3D = null

func _ready() -> void:
	_build()

func sync_pose(
	p_creature: CreatureStateScript,
	p_transform: Transform3D,
	p_presentation: Dictionary,
	p_time: float,
	p_attention_position: Variant = null
) -> void:
	creature_id = p_creature.id if p_creature != null else -1
	if _body_root == null:
		_build()
	visible = p_creature != null and p_creature.alive
	if not visible:
		return
	global_transform = p_transform

	var intent: StringName = p_presentation.get("intent", &"idle")
	var pace: float = float(p_presentation.get("pace", 0.0))
	var moving: bool = bool(p_presentation.get("moving", false))
	var body_height: float = float(p_presentation.get("body_height", 1.0))
	var head_pitch: float = float(p_presentation.get("head_pitch", 0.0))
	var head_turn: float = float(p_presentation.get("head_turn", 0.0))
	var tail_energy: float = float(p_presentation.get("tail_energy", 0.0))
	var individual_phase: float = float(p_creature.id) * 1.731
	var breathe: float = sin(p_time * 1.45 + individual_phase) * 0.018
	if moving:
		breathe += absf(sin(p_time * (4.1 + pace * 2.5) + individual_phase)) * 0.025

	_body_root.position.y = (body_height - 1.0) * 0.28 + breathe
	_body_root.rotation.z = sin(p_time * 2.0 + individual_phase) * (
		0.008 if intent == &"walk" else 0.003
	)
	_neck_root.rotation.x = head_pitch
	_neck_root.rotation.y = sin(
		p_time * (0.42 if intent == &"idle" else 0.9) + individual_phase
	) * 0.14 * head_turn
	_tail_root.rotation.x = sin(p_time * (2.0 + pace) + individual_phase) * 0.13 * tail_energy
	_tail_root.rotation.y = sin(p_time * 1.1 + individual_phase) * 0.34 * tail_energy

	if p_attention_position != null and p_attention_position is Vector3:
		var local_attention: Vector3 = to_local(p_attention_position as Vector3)
		var horizontal: Vector2 = Vector2(local_attention.x, local_attention.z)
		if horizontal.length_squared() > 0.0001:
			_neck_root.rotation.y = clampf(
				atan2(horizontal.x, horizontal.y),
				-0.72,
				0.72
			)

	for leg_index in range(_leg_roots.size()):
		var leg: Node3D = _leg_roots[leg_index]
		var phase: float = p_time * (5.2 + pace * 2.6) + individual_phase
		phase += PI if leg_index == 1 or leg_index == 2 else 0.0
		var stride: float = sin(phase) * (0.48 if moving else 0.0)
		leg.rotation.x = stride
		leg.position.y = 0.48 + (
			maxf(sin(phase), 0.0) * 0.055 if moving else 0.0
		)

func set_tint(p_color: Color) -> void:
	if _fur_material == null:
		_build()
	_fur_material.albedo_color = Color(
		p_color.r * 0.94,
		p_color.g * 0.94,
		p_color.b * 0.94,
		1.0
	)
	_accent_material.albedo_color = p_color.lightened(0.16)

func get_animation_debug_state() -> Dictionary:
	return {
		"body_y": _body_root.position.y if _body_root != null else INF,
		"neck_yaw": _neck_root.rotation.y if _neck_root != null else INF,
		"neck_pitch": _neck_root.rotation.x if _neck_root != null else INF,
		"legs": _leg_roots.map(func(leg: Node3D) -> float: return leg.rotation.x),
		"tail_yaw": _tail_root.rotation.y if _tail_root != null else INF,
		"mesh_count": _mesh_instances().size(),
		"visible": visible,
	}

func _build() -> void:
	if _body_root != null:
		return
	_fur_material = StandardMaterial3D.new()
	_fur_material.roughness = 0.88
	_fur_material.albedo_color = Color(0.48, 0.32, 0.18)
	_accent_material = _fur_material.duplicate() as StandardMaterial3D
	_accent_material.albedo_color = Color(0.72, 0.48, 0.28)
	var dark_material := StandardMaterial3D.new()
	dark_material.albedo_color = Color(0.035, 0.045, 0.05)
	dark_material.roughness = 0.62

	_body_root = Node3D.new()
	_body_root.name = "Body"
	add_child(_body_root)
	var body_y: float = 0.65
	var body_scale: Vector3 = Vector3(0.55, 0.42, 0.92)
	var shoulder: float = 0.82
	var hip: float = 0.54
	var neck_position: Vector3 = Vector3(0.0, 0.73, 0.72)
	var head_scale: Vector3 = Vector3(0.36, 0.34, 0.44)
	var tail_scale: Vector3 = Vector3(0.12, 0.12, 0.62)
	match life_form:
		LifeFormScript.Kind.REPTILE:
			body_y = 0.46
			body_scale = Vector3(0.48, 0.28, 1.08)
			shoulder = 0.90
			hip = 0.72
			neck_position = Vector3(0.0, 0.48, 0.88)
			head_scale = Vector3(0.31, 0.25, 0.50)
			tail_scale = Vector3(0.14, 0.12, 0.92)
		LifeFormScript.Kind.BIRD:
			body_y = 0.76
			body_scale = Vector3(0.48, 0.54, 0.64)
			neck_position = Vector3(0.0, 0.98, 0.50)
			head_scale = Vector3(0.29, 0.31, 0.35)
			tail_scale = Vector3(0.26, 0.08, 0.36)
	_add_ellipsoid(
		_body_root,
		Vector3(0.0, body_y, 0.0),
		body_scale,
		_fur_material
	)
	_add_ellipsoid(
		_body_root,
		Vector3(0.0, body_y + 0.13, 0.22),
		body_scale * Vector3(1.08, 1.08, 0.76),
		_accent_material
	)

	for side in [-1, 1]:
		var front: Node3D = _create_leg(
			Vector3(
				side * (0.31 if life_form == LifeFormScript.Kind.BIRD else 0.34),
				0.48,
				shoulder * 0.62 if life_form != LifeFormScript.Kind.BIRD else 0.12
			),
			0.88 if life_form != LifeFormScript.Kind.REPTILE else 0.56,
			_fur_material
		)
		_leg_roots.append(front)
		if life_form != LifeFormScript.Kind.BIRD:
			var rear: Node3D = _create_leg(
				Vector3(side * 0.34, 0.48, -hip * 0.68),
				0.78 if life_form != LifeFormScript.Kind.REPTILE else 0.52,
				_fur_material
			)
			_leg_roots.append(rear)

	_neck_root = Node3D.new()
	_neck_root.name = "Neck"
	_neck_root.position = neck_position
	_body_root.add_child(_neck_root)
	_head_root = Node3D.new()
	_head_root.name = "Head"
	_neck_root.add_child(_head_root)
	_add_ellipsoid(
		_head_root,
		Vector3(0.0, 0.16, 0.23),
		head_scale,
		_accent_material
	)
	_add_ellipsoid(
		_head_root,
		Vector3(0.0, 0.10, 0.58),
		(
			Vector3(0.18, 0.10, 0.52)
			if life_form == LifeFormScript.Kind.BIRD
			else Vector3(0.28, 0.23, 0.34)
		),
		_accent_material
	)
	_add_ellipsoid(
		_head_root,
		Vector3(0.0, 0.08, 0.84),
		Vector3(0.12, 0.09, 0.08),
		dark_material
	)
	if life_form == LifeFormScript.Kind.MAMMAL:
		for side in [-1, 1]:
			_add_ellipsoid(
				_head_root,
				Vector3(side * 0.25, 0.46, 0.16),
				Vector3(0.14, 0.25, 0.11),
				_accent_material
			).rotation.z = side * -0.28
	for side in [-1, 1]:
		_add_ellipsoid(
			_head_root,
			Vector3(side * 0.235, 0.23, 0.48),
			Vector3(0.05, 0.05, 0.06),
			dark_material
		)

	_tail_root = Node3D.new()
	_tail_root.name = "Tail"
	_tail_root.position = Vector3(
		0.0,
		0.72 if life_form != LifeFormScript.Kind.REPTILE else 0.45,
		-0.77
	)
	_body_root.add_child(_tail_root)
	_add_ellipsoid(
		_tail_root,
		Vector3(0.0, 0.0, -0.43),
		tail_scale,
		_accent_material
	)
	if life_form == LifeFormScript.Kind.BIRD:
		for side in [-1, 1]:
			_add_ellipsoid(
				_body_root,
				Vector3(side * 0.42, 0.72, -0.02),
				Vector3(0.15, 0.38, 0.52),
				_accent_material
			).rotation.z = side * 0.32

func _create_leg(
	p_position: Vector3,
	p_length_scale: float,
	p_material: Material
) -> Node3D:
	var root := Node3D.new()
	root.name = "LegPivot"
	root.position = p_position
	add_child(root)
	_add_ellipsoid(
		root,
		Vector3(0.0, -0.23 * p_length_scale, 0.0),
		Vector3(0.17, 0.38 * p_length_scale, 0.17),
		p_material
	)
	_add_ellipsoid(
		root,
		Vector3(0.0, -0.52 * p_length_scale, 0.05),
		Vector3(0.20, 0.12, 0.25),
		p_material
	)
	return root

func _add_ellipsoid(
	p_parent: Node3D,
	p_position: Vector3,
	p_scale: Vector3,
	p_material: Material
) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 8
	mesh.rings = 4
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = p_material
	instance.position = p_position
	instance.scale = p_scale
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	p_parent.add_child(instance)
	return instance

func _mesh_instances() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	_collect_meshes(self, result)
	return result

func _collect_meshes(p_node: Node, p_result: Array[MeshInstance3D]) -> void:
	for child in p_node.get_children():
		if child is MeshInstance3D:
			p_result.append(child)
		_collect_meshes(child, p_result)

