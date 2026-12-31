extends RefCounted

# Pool de slots de tamanho fixo para efeitos de feedback. Nao aloca durante o
# jogo: quando cheio, `acquire` recicla o slot ativo mais antigo, entao o
# numero de instancias visuais nunca passa de `capacity`, por maior que seja a
# rajada de eventos. Os dados de cada efeito ficam com quem usa o pool.

var capacity: int = 0
var recycled_count: int = 0
var spawned_count: int = 0

var _active: PackedByteArray = PackedByteArray()
var _age: PackedFloat32Array = PackedFloat32Array()
var _lifetime: PackedFloat32Array = PackedFloat32Array()
var _order: Array[int] = []

func _init(p_capacity: int = 8) -> void:
	capacity = maxi(p_capacity, 1)
	_active.resize(capacity)
	_age.resize(capacity)
	_lifetime.resize(capacity)

# `p_lifetime <= 0` cria um slot persistente: so termina em `release`.
func acquire(p_lifetime: float) -> int:
	var slot: int = -1
	for index: int in range(capacity):
		if _active[index] == 0:
			slot = index
			break
	if slot < 0:
		slot = _oldest_recyclable()
		recycled_count += 1
	_active[slot] = 1
	_age[slot] = 0.0
	_lifetime[slot] = p_lifetime
	_order.erase(slot)
	_order.append(slot)
	spawned_count += 1
	return slot

func release(p_slot: int) -> void:
	if p_slot < 0 or p_slot >= capacity or _active[p_slot] == 0:
		return
	_active[p_slot] = 0
	_order.erase(p_slot)

func is_active(p_slot: int) -> bool:
	return p_slot >= 0 and p_slot < capacity and _active[p_slot] != 0

func is_persistent(p_slot: int) -> bool:
	return is_active(p_slot) and _lifetime[p_slot] <= 0.0

func active_count() -> int:
	return _order.size()

func active_slots() -> Array[int]:
	return _order.duplicate()

# Avanca a idade de todos os slots e devolve os que terminaram neste passo.
func advance(p_delta: float) -> Array[int]:
	var finished: Array[int] = []
	for slot: int in _order:
		_age[slot] += p_delta
		if _lifetime[slot] > 0.0 and _age[slot] >= _lifetime[slot]:
			finished.append(slot)
	for slot: int in finished:
		release(slot)
	return finished

func age_of(p_slot: int) -> float:
	return _age[p_slot] if is_active(p_slot) else 0.0

# Progresso 0..1 do slot; persistentes ficam em 0.
func progress_of(p_slot: int) -> float:
	if not is_active(p_slot) or _lifetime[p_slot] <= 0.0:
		return 0.0
	return clampf(_age[p_slot] / _lifetime[p_slot], 0.0, 1.0)

func clear() -> void:
	_active.fill(0)
	_age.fill(0.0)
	_lifetime.fill(0.0)
	_order.clear()

# Prefere o efeito passageiro mais antigo; persistentes so cedem se nao houver outro.
func _oldest_recyclable() -> int:
	for slot: int in _order:
		if _lifetime[slot] > 0.0:
			return slot
	return _order[0]
