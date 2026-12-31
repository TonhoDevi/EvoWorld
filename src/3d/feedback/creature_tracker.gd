extends RefCounted

# Observa as criaturas vivas sem alterar nada: guarda a ultima posicao
# conhecida de cada id para localizar nascimentos e mortes (os eventos de jogo
# nao carregam posicao) e responde "qual criatura tem este id?".

var _system: Object = null
var _last_position: Dictionary = {}
var _by_id: Dictionary = {}

func bind(p_creature_system: Object) -> void:
	_system = p_creature_system
	snapshot()

func snapshot() -> void:
	_last_position.clear()
	_by_id.clear()
	for creature: Object in _living():
		_last_position[int(creature.get("id"))] = creature.get("position")
		_by_id[int(creature.get("id"))] = creature

# Mantem posicoes recentes dos ids ja conhecidos e o indice por id.
func refresh() -> void:
	_by_id.clear()
	for creature: Object in _living():
		var id: int = int(creature.get("id"))
		_by_id[id] = creature
		if _last_position.has(id):
			_last_position[id] = creature.get("position")

# Compara com a ultima sincronizacao: `born` sao criaturas novas; `gone` sao as
# ultimas posicoes de quem sumiu. Depois da chamada o baseline esta atualizado.
func diff() -> Dictionary:
	var born: Array = []
	var gone: Array[Vector2] = []
	var current: Dictionary = {}
	for creature: Object in _living():
		var id: int = int(creature.get("id"))
		current[id] = creature
		if not _last_position.has(id):
			born.append(creature)
	for id: Variant in _last_position:
		if not current.has(id):
			gone.append(_last_position[id])
	_by_id = current
	_last_position.clear()
	for id: Variant in current:
		_last_position[id] = (current[id] as Object).get("position")
	return {"born": born, "gone": gone}

func find(p_id: int) -> Object:
	var cached: Variant = _by_id.get(p_id, null)
	if cached != null and is_instance_valid(cached as Object):
		return cached as Object
	for creature: Object in _living():
		if int(creature.get("id")) == p_id:
			return creature
	return null

func living() -> Array:
	return _living()

func known_count() -> int:
	return _last_position.size()

func _living() -> Array:
	if _system == null:
		return []
	var raw: Variant = _system.get("creatures")
	return raw if raw is Array else []
