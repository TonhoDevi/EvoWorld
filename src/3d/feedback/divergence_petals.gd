extends MultiMeshInstance3D

const EffectPool = preload("res://src/3d/feedback/effect_pool.gd")
const PetalShader = preload("res://src/shaders/feedback_petals.gdshader")

# Petalas e motes suaves do feedback: divergencia confirmada (petalas subindo e
# caindo devagar), nascimento (motes que sobem), morte (cinzas palidas que
# descem) e a fagulha de Influencia. Uma MultiMesh de billboards com
# capacidade fixa; a simulacao das particulas e puramente visual e usa um RNG
# proprio, nunca o da simulacao do mundo.

const SHAPE_MOTE: float = 0.0
const SHAPE_PETAL: float = 1.0
const HIDDEN: Transform3D = Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

const PETAL_COLORS: Array[Color] = [
	Color(1.0, 0.70, 0.86), Color(1.0, 0.86, 0.58), Color(1.0, 0.94, 0.90), Color(0.80, 0.94, 1.0),
]

var pool: EffectPool = null

var _positions: PackedVector3Array = PackedVector3Array()
var _velocities: PackedVector3Array = PackedVector3Array()
var _sizes: PackedFloat32Array = PackedFloat32Array()
var _spins: PackedFloat32Array = PackedFloat32Array()
var _spin_rates: PackedFloat32Array = PackedFloat32Array()
var _drag: PackedFloat32Array = PackedFloat32Array()
var _gravity: PackedFloat32Array = PackedFloat32Array()
var _peaks: PackedFloat32Array = PackedFloat32Array()
var _colors: PackedColorArray = PackedColorArray()
var _shapes: PackedFloat32Array = PackedFloat32Array()
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

func _init(p_capacity: int = 96) -> void:
	pool = EffectPool.new(p_capacity)
	_rng.seed = 20260503
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var material := ShaderMaterial.new()
	material.shader = PetalShader
	material.render_priority = 6
	quad.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = pool.capacity
	multimesh.custom_aabb = AABB(Vector3(-400.0, -60.0, -400.0), Vector3(800.0, 160.0, 800.0))
	_positions.resize(pool.capacity)
	_velocities.resize(pool.capacity)
	_sizes.resize(pool.capacity)
	_spins.resize(pool.capacity)
	_spin_rates.resize(pool.capacity)
	_drag.resize(pool.capacity)
	_gravity.resize(pool.capacity)
	_peaks.resize(pool.capacity)
	_shapes.resize(pool.capacity)
	_colors.resize(pool.capacity)
	for slot: int in range(pool.capacity):
		multimesh.set_instance_transform(slot, HIDDEN)

func active_count() -> int:
	return pool.active_count()

func clear() -> void:
	for slot: int in pool.active_slots():
		multimesh.set_instance_transform(slot, HIDDEN)
	pool.clear()

# Divergencia confirmada: o grande momento. Petalas sobem em leque e descem girando.
func burst_petals(p_center: Vector3, p_count: int = 26) -> void:
	for index: int in range(p_count):
		var angle: float = _rng.randf() * TAU
		var outward: float = _rng.randf_range(0.7, 2.1)
		var color: Color = PETAL_COLORS[index % PETAL_COLORS.size()]
		_emit(
			p_center + Vector3(cos(angle), 0.4, sin(angle)) * _rng.randf_range(0.1, 0.7),
			Vector3(cos(angle) * outward, _rng.randf_range(1.8, 3.4), sin(angle) * outward),
			_rng.randf_range(2.8, 4.4), _rng.randf_range(0.55, 0.95), color, 0.85,
			SHAPE_PETAL, 0.55, 1.25, _rng.randf_range(-2.2, 2.2)
		)

# Nascimento: poucos motes quentes que sobem e se dissolvem.
func burst_motes(p_center: Vector3, p_count: int = 7) -> void:
	for index: int in range(p_count):
		var angle: float = _rng.randf() * TAU
		_emit(
			p_center + Vector3(cos(angle), 0.2, sin(angle)) * _rng.randf_range(0.2, 1.1),
			Vector3(cos(angle) * 0.18, _rng.randf_range(0.7, 1.3), sin(angle) * 0.18),
			_rng.randf_range(1.5, 2.3), _rng.randf_range(0.28, 0.46), Color(1.0, 0.93, 0.70),
			0.7, SHAPE_MOTE, 0.4, -0.05, 0.0
		)

# Morte: poucos pontos palidos que descem devagar. Sem drama grafico.
func burst_ash(p_center: Vector3, p_count: int = 5) -> void:
	for index: int in range(p_count):
		var angle: float = _rng.randf() * TAU
		_emit(
			p_center + Vector3(cos(angle) * _rng.randf_range(0.1, 0.8), 1.1, sin(angle) * _rng.randf_range(0.1, 0.8)),
			Vector3(cos(angle) * 0.1, -0.22, sin(angle) * 0.1),
			_rng.randf_range(2.4, 3.3), _rng.randf_range(0.22, 0.34), Color(0.78, 0.85, 0.98),
			0.38, SHAPE_MOTE, 0.5, 0.0, 0.0
		)

# Influencia ganha: fagulha curta e discreta.
func burst_spark(p_center: Vector3, p_count: int = 5) -> void:
	for index: int in range(p_count):
		var angle: float = _rng.randf() * TAU
		_emit(
			p_center + Vector3(0.0, 0.5, 0.0),
			Vector3(cos(angle) * 0.7, _rng.randf_range(1.1, 1.9), sin(angle) * 0.7),
			_rng.randf_range(0.8, 1.2), _rng.randf_range(0.2, 0.32), Color(0.66, 1.0, 0.84),
			0.8, SHAPE_MOTE, 1.1, 0.0, 0.0
		)

func tick(p_delta: float) -> void:
	for slot: int in pool.advance(p_delta):
		multimesh.set_instance_transform(slot, HIDDEN)
	for slot: int in pool.active_slots():
		var damping: float = exp(-_drag[slot] * p_delta)
		_velocities[slot] = _velocities[slot] * damping + Vector3(0.0, _gravity[slot] * p_delta, 0.0)
		_positions[slot] += _velocities[slot] * p_delta
		_spins[slot] += _spin_rates[slot] * p_delta
		_draw(slot)

func _emit(
	p_position: Vector3,
	p_velocity: Vector3,
	p_life: float,
	p_size: float,
	p_color: Color,
	p_peak: float,
	p_shape: float,
	p_drag: float,
	p_gravity: float,
	p_spin_rate: float
) -> void:
	var slot: int = pool.acquire(p_life)
	_positions[slot] = p_position
	_velocities[slot] = p_velocity
	_sizes[slot] = p_size
	_colors[slot] = p_color
	_peaks[slot] = p_peak
	_shapes[slot] = p_shape
	_drag[slot] = p_drag
	_gravity[slot] = p_gravity
	_spin_rates[slot] = p_spin_rate
	_spins[slot] = _rng.randf() * TAU
	_draw(slot)

func _draw(p_slot: int) -> void:
	var progress: float = pool.progress_of(p_slot)
	var envelope: float = smoothstep(0.0, 0.1, progress) * (1.0 - smoothstep(0.55, 1.0, progress))
	var color: Color = _colors[p_slot]
	multimesh.set_instance_transform(
		p_slot,
		Transform3D(Basis.from_scale(Vector3.ONE * _sizes[p_slot]), _positions[p_slot])
	)
	multimesh.set_instance_color(p_slot, Color(color.r, color.g, color.b, _peaks[p_slot] * envelope))
	multimesh.set_instance_custom_data(p_slot, Color(_shapes[p_slot], _spins[p_slot], 0.0, 0.0))
