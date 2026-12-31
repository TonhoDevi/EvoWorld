extends RefCounted

var active: bool = false
var _compared: Dictionary = {}

func record_comparison(snapshot: Dictionary, branch_id: int) -> void:
	for row: Dictionary in snapshot.branches:
		if row.id == branch_id and row.confirmed_step >= 0 and row.sample > 0 and row.peers > 0:
			_compared[branch_id] = true
			return

func describe(snapshot: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not active:
		return result
	# Do not assemble a win out of unrelated candidates.
	var best: Dictionary = {}
	var rank: int = -1
	for row: Dictionary in snapshot.branches:
		if row.parent_id == 0:
			continue
		var score: int = mini(int(row.peak), 7)
		if row.confirmed_step >= 0:
			score += 10 + int(_compared.has(row.id)) * 2 + int(not row.nickname.is_empty())
		if score > rank:
			rank = score
			best = row
	var confirmed: bool = int(best.get("confirmed_step", -1)) >= 0
	var suffix: String = "  /  " + str(best.code) if not best.is_empty() else ""
	result.append({"label": "Divergência de 20%" + suffix, "done": not best.is_empty()})
	result.append({"label": "Observar descendentes do ramo", "done": int(best.get("births", 0)) > 0})
	result.append({"label": "Sete sobreviventes", "done": int(best.get("peak", 0)) >= 7})
	result.append({"label": "Observar isolamento", "done": bool(best.get("isolated", false))})
	result.append({"label": "Confirmar a linhagem", "done": confirmed})
	result.append({"label": "Comparar com pares", "done": _compared.has(best.get("id", 0))})
	result.append({"label": "Nomear a linhagem", "done": confirmed and not best.nickname.is_empty()})
	return result
