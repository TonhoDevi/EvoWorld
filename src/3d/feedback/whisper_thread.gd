extends MeshInstance3D

const ThreadShader = preload("res://src/shaders/feedback_thread.gdshader")

# Fio de luz quente entre a criatura e o alvo de um Sussurro. O no fica na
# origem e sem rotacao: a curva e calculada no vertex shader a partir de dois
# pontos do mundo, entao nao ha malha para reconstruir a cada frame.

enum State { GROWING, ACTIVE, FADING, DONE }

const SEGMENTS: int = 28
const GROW_SECONDS: float = 0.8
const FADE_COMPLETED: float = 1.0
const FADE_INTERRUPTED: float = 0.45
# Sem movimento, o fio aparece com um fade curto e nao tem fluxo nem balanco.
const REDUCED_FADE_IN: float = 0.25

static var _shared_mesh: ArrayMesh = null

var command_id: int = -1
var state: State = State.DONE

var _material: ShaderMaterial = null
var _age: float = 0.0
var _fade_age: float = 0.0
var _fade_length: float = FADE_INTERRUPTED
var _flash: float = 0.0

func _init() -> void:
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh = _thread_mesh()
	custom_aabb = AABB(Vector3(-400.0, -60.0, -400.0), Vector3(800.0, 160.0, 800.0))
	_material = ShaderMaterial.new()
	_material.shader = ThreadShader
	_material.render_priority = 5
	material_override = _material
	visible = false

# `p_animated=false` (sessao restaurada ou movimento reduzido) mostra o fio ja formado.
func begin(p_command_id: int, p_start: Vector3, p_end: Vector3, p_animated: bool) -> void:
	command_id = p_command_id
	state = State.GROWING if p_animated else State.ACTIVE
	_age = 0.0 if p_animated else GROW_SECONDS
	_fade_age = 0.0
	_flash = 0.0
	visible = true
	set_endpoints(p_start, p_end)
	_apply(false)

func set_endpoints(p_start: Vector3, p_end: Vector3) -> void:
	_material.set_shader_parameter("start_point", p_start)
	_material.set_shader_parameter("end_point", p_end)
	_material.set_shader_parameter("arc_height", clampf(p_start.distance_to(p_end) * 0.12, 0.5, 2.2))

# `p_completed`: o fio termina com um brilho breve; interrompido, apaga rapido.
func finish(p_completed: bool) -> void:
	if state == State.FADING or state == State.DONE:
		return
	state = State.FADING
	_fade_age = 0.0
	_fade_length = FADE_COMPLETED if p_completed else FADE_INTERRUPTED
	_flash = 0.35 if p_completed else 0.0

func is_finished() -> bool:
	return state == State.DONE

func current_alpha() -> float:
	return float(_material.get_shader_parameter("alpha"))

func tick(p_delta: float, p_reduced: bool) -> void:
	if state == State.DONE:
		return
	_age += p_delta
	if state == State.GROWING and _age >= GROW_SECONDS:
		state = State.ACTIVE
	if state == State.FADING:
		_fade_age += p_delta
		if _fade_age >= _fade_length:
			state = State.DONE
			visible = false
			return
	_apply(p_reduced)

func _apply(p_reduced: bool) -> void:
	var grow: float = 1.0
	var alpha: float = 0.8
	if state == State.GROWING:
		grow = smoothstep(0.0, 1.0, _age / GROW_SECONDS) * 1.1
	if p_reduced:
		grow = 1.0
		alpha *= smoothstep(0.0, REDUCED_FADE_IN, _age)
	if state == State.FADING:
		var remaining: float = 1.0 - _fade_age / _fade_length
		alpha = (alpha + _flash * (1.0 - _fade_age / _fade_length)) * remaining * remaining
	_material.set_shader_parameter("grow", grow)
	_material.set_shader_parameter("alpha", alpha)
	_material.set_shader_parameter("flow_speed", 0.0 if p_reduced else 0.9)
	_material.set_shader_parameter("sway", 0.0 if p_reduced else 0.1)

static func _thread_mesh() -> ArrayMesh:
	if _shared_mesh != null:
		return _shared_mesh
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for index: int in range(SEGMENTS + 1):
		var u: float = float(index) / float(SEGMENTS)
		vertices.append(Vector3(u, 0.0, 0.0))
		uvs.append(Vector2(u, -1.0))
		vertices.append(Vector3(u, 0.0, 0.0))
		uvs.append(Vector2(u, 1.0))
	for index: int in range(SEGMENTS):
		var base: int = index * 2
		indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_shared_mesh = ArrayMesh.new()
	_shared_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _shared_mesh
