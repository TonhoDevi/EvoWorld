extends RefCounted

# Cursor de eventos do jogo para consumidores visuais: entrega cada evento uma
# unica vez. Eventos antigos (de antes do `bind`) nunca sao reproduzidos, um
# `seq` repetido e ignorado, e eventos logicamente iguais (mesmo comando de
# sussurro, mesma ramificacao confirmada) nao disparam o efeito duas vezes,
# mesmo que um save restaurado reapresente o historico.

const MAX_PER_POLL: int = 64
const SEEN_LIMIT: int = 512
# Recusas nao entram na chave: comandos nulos repetem o id 0.
const WHISPER_LIFECYCLE: Array[String] = ["whisper_accepted", "whisper_completed", "whisper_interrupted"]

var last_seq: int = 0
var delivered_count: int = 0
var ignored_duplicates: int = 0

var _log: Object = null
var _seen_seq: Dictionary = {}
var _seen_keys: Dictionary = {}
var _order: Array = []

func bind(p_event_log: Object) -> void:
	_log = p_event_log
	_seen_seq.clear()
	_seen_keys.clear()
	_order.clear()
	last_seq = int(p_event_log.get("last_seq")) if p_event_log != null else 0

func is_bound() -> bool:
	return _log != null

func poll() -> Array[Dictionary]:
	var fresh: Array[Dictionary] = []
	if _log == null:
		return fresh
	var current: int = int(_log.get("last_seq"))
	if current < last_seq:
		# Historico trocado (save restaurado): recomeca daqui, sem repetir o passado.
		last_seq = current
		return fresh
	if current == last_seq:
		return fresh
	for event: Dictionary in _log.since(last_seq):
		if _remember(event):
			fresh.append(event)
	last_seq = current
	if fresh.size() > MAX_PER_POLL:
		fresh = fresh.slice(fresh.size() - MAX_PER_POLL)
	delivered_count += fresh.size()
	return fresh

# false quando o evento (ou o fato que ele conta) ja foi entregue.
func _remember(p_event: Dictionary) -> bool:
	var seq: int = int(p_event.get("seq", -1))
	if _seen_seq.has(seq):
		ignored_duplicates += 1
		return false
	var key: String = content_key(p_event)
	if key != "" and _seen_keys.has(key):
		ignored_duplicates += 1
		return false
	_seen_seq[seq] = true
	_order.append([seq, key])
	if key != "":
		_seen_keys[key] = true
	while _order.size() > SEEN_LIMIT:
		var oldest: Array = _order.pop_front()
		_seen_seq.erase(oldest[0])
		_seen_keys.erase(oldest[1])
	return true

static func content_key(p_event: Dictionary) -> String:
	var id: String = str(p_event.get("id", ""))
	var data: Variant = p_event.get("data", {})
	if not data is Dictionary:
		return ""
	var fields: Dictionary = data
	if id in WHISPER_LIFECYCLE and fields.has("command_id"):
		return "%s:%d" % [id, int(fields["command_id"])]
	if id.begins_with("divergence_") or id == "lineage_extinct":
		return "%s:%d:%s" % [id, int(fields.get("branch_id", -1)), str(fields.get("code", ""))]
	return ""
