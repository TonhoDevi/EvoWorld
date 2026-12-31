extends MultiMeshInstance3D

const EffectPool = preload("res://src/3d/feedback/effect_pool.gd")
const RingShader = preload("res://src/shaders/feedback_ring.gdshader")

# Aneis e discos suaves deitados no chao, todos numa unica MultiMesh (uma draw
# call, sem No por efeito). O numero de slots e fixo: ver EffectPool.
# Preset = {color, peak, radius, from, to, fill, life, fade_in}; veja ring_presets.gd.

const HIDDEN: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)
# Sem expansao, o efeito vira uma mudanca estatica e curta.
const REDUCED_MOTION_LIFE: float = 1.1

var pool: EffectPool = null

var _positions: PackedVector3Array = PackedVector3Array()
var _presets: Array[Dictionary] = []
var _intensity: PackedFloat32Array = PackedFloat32Array()
var _scale: PackedFloat32Array = PackedFloat32Array()
var _reduced: bool = false

func _init(p_capacity: int = 16) -> void:
	pool = EffectPool.new(p_capacity)
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var material := ShaderMaterial.new()
	material.shader = RingShader
	material.render_priority = 4
	quad.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = pool.capacity
	multimesh.custom_aabb = AABB(Vector3(-400.0, -60.0, -400.0), Vector3(800.0, 120.0, 800.0))
	_positions.resize(pool.capacity)
	_intensity.resize(pool.capacity)
	_scale.resize(pool.capacity)
	_presets.resize(pool.capacity)
	for slot: int in range(pool.capacity):
		_presets[slot] = {}
		multimesh.set_instance_transform(slot, HIDDEN)

# Efeito de uma vez so: nasce, anima e some sozinho.
func spawn(p_position: Vector3, p_preset: Dictionary, p_reduced: bool) -> int:
	var life: float = float(p_preset.get("life", 1.4))
	if p_reduced:
		life = minf(life, REDUCED_MOTION_LIFE)
	return _begin(p_position, p_preset, life)

# Efeito persistente (selecao, necessidade, alvo de sussurro): dura ate `release`.
func spawn_persistent(p_position: Vector3, p_preset: Dictionary) -> int:
	return _begin(p_position, p_preset, 0.0)

func place(p_slot: int, p_position: Vector3, p_intensity: float = 1.0, p_scale: float = 1.0) -> void:
	if not pool.is_active(p_slot):
		return
	_positions[p_slot] = p_position
	_intensity[p_slot] = p_intensity
	_scale[p_slot] = p_scale

func release(p_slot: int) -> void:
	if pool.is_active(p_slot):
		pool.release(p_slot)
		multimesh.set_instance_transform(p_slot, HIDDEN)

func slot_position(p_slot: int) -> Vector3:
	return _positions[p_slot] if pool.is_active(p_slot) else Vector3.ZERO

func active_count() -> int:
	return pool.active_count()

func clear() -> void:
	for slot: int in pool.active_slots():
		release(slot)

func tick(p_delta: float, p_reduced: bool) -> void:
	_reduced = p_reduced
	for slot: int in pool.advance(p_delta):
		multimesh.set_instance_transform(slot, HIDDEN)
	for slot: int in pool.active_slots():
		_draw_slot(slot)

func _begin(p_position: Vector3, p_preset: Dictionary, p_life: float) -> int:
	var slot: int = pool.acquire(p_life)
	_positions[slot] = p_position
	_presets[slot] = p_preset
	_intensity[slot] = 1.0
	_scale[slot] = 1.0
	_draw_slot(slot)
	return slot

func _draw_slot(p_slot: int) -> void:
	var preset: Dictionary = _presets[p_slot]
	var progress: float = pool.progress_of(p_slot)
	var persistent: bool = pool.is_persistent(p_slot)
	var fade_in: float = maxf(float(preset.get("fade_in", 0.18)), 0.01)
	var envelope: float = 1.0
	if not persistent:
		envelope = smoothstep(0.0, fade_in, progress) * pow(1.0 - progress, 1.4)
	var radius_from: float = float(preset.get("from", 0.2))
	var radius_to: float = float(preset.get("to", 1.0))
	var shown_progress: float = progress
	if _reduced:
		radius_from = radius_to
		shown_progress = 0.0
	elif persistent:
		shown_progress = 1.0
	var radius: float = float(preset.get("radius", 1.5)) * _scale[p_slot]
	var base: Color = preset.get("color", Color.WHITE)
	var alpha: float = float(preset.get("peak", 0.5)) * envelope * _intensity[p_slot]
	multimesh.set_instance_transform(
		p_slot,
		Transform3D(Basis.from_scale(Vector3(radius, 1.0, radius)), _positions[p_slot])
	)
	multimesh.set_instance_color(p_slot, Color(base.r, base.g, base.b, alpha))
	multimesh.set_instance_custom_data(
		p_slot,
		Color(shown_progress, radius_from, radius_to, float(preset.get("fill", 0.0)))
	)
