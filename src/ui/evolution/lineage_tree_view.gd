extends Tree

const UI = preload("res://src/ui/evolution/evolution_style.gd")

var _rows: Dictionary[int, TreeItem] = {}
var _structure := PackedInt64Array()
var _journal: bool = false

func _ready() -> void:
	name = "LineageTree"
	columns = 3
	hide_root = true
	select_mode = Tree.SELECT_ROW
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	set_column_titles_visible(true)
	for column: int in range(columns):
		set_column_clip_content(column, true)
		set_column_expand(column, column == 0)
		set_column_title_alignment(column, HORIZONTAL_ALIGNMENT_LEFT if column == 0 else HORIZONTAL_ALIGNMENT_CENTER)

func configure(large: bool) -> void:
	set_column_custom_minimum_width(1, 120 if large else 103)
	set_column_custom_minimum_width(2, 77 if large else 67)

func display(records: Array, preferred: int, journal: bool) -> Dictionary:
	var structure := PackedInt64Array()
	var by_id: Dictionary[int, Dictionary] = {}
	for record: Dictionary in records:
		by_id[record.id] = record
		structure.append(record.id)
		structure.append(record.get("parent_id", 0))
	# Atualizações de população não devem reabrir nós recolhidos nem mover a rolagem.
	var rebuild: bool = structure != _structure or _journal != journal or not get_root()
	set_block_signals(true)
	if rebuild:
		_structure = structure
		_journal = journal
		_rebuild(by_id)
	var newest: Dictionary = {}
	for record: Dictionary in records:
		if not _rows.has(record.id):
			continue
		var item: TreeItem = _rows[record.id]
		item.set_metadata(0, record)
		var state: String = record.kind if journal else record.status
		var nickname: String = record.get("nickname", "")
		item.set_text(0, record.code if nickname.is_empty() else nickname)
		item.set_text(1, UI.STATES.get(state, state))
		item.set_text(2, str(record.step if journal else record.population))
		item.set_custom_color(1, UI.accent(state))
		item.set_tooltip_text(0, "%s  ·  %s  ·  Passo %d" % [record.code, record.location, record.step])
		if newest.is_empty() or record.step > newest.step:
			newest = record
	var chosen: Dictionary = by_id[preferred] if _rows.has(preferred) else newest
	if not chosen.is_empty() and get_selected() != _rows[chosen.id]:
		_rows[chosen.id].select(0)
		call_deferred("ensure_cursor_is_visible")
	set_block_signals(false)
	return chosen

func _rebuild(by_id: Dictionary[int, Dictionary]) -> void:
	clear()
	_rows.clear()
	accessibility_name = "Diário de descobertas" if _journal else "Árvore de linhagens"
	set_column_title(0, "Registro" if _journal else "Linhagem")
	set_column_title(1, "Evento" if _journal else "Estado")
	set_column_title(2, "Passo" if _journal else "Vivos")
	var families: Dictionary[int, Array] = {}
	for id: int in by_id:
		var parent_id: int = by_id[id].get("parent_id", 0)
		if not by_id.has(parent_id):
			parent_id = 0
		if not families.has(parent_id):
			families[parent_id] = []
		families[parent_id].append(id)
	var root: TreeItem = create_item()
	var queue: Array = families.get(0, []).duplicate()
	var index: int = 0
	while index < queue.size():
		var id: int = queue[index]
		index += 1
		var parent_id: int = by_id[id].get("parent_id", 0)
		var item: TreeItem = create_item(root if parent_id == 0 else _rows.get(parent_id, root))
		item.set_custom_minimum_height(34)
		item.set_text_alignment(1, HORIZONTAL_ALIGNMENT_CENTER)
		item.set_text_alignment(2, HORIZONTAL_ALIGNMENT_CENTER)
		_rows[id] = item
		if id != 0 and families.has(id):
			queue.append_array(families[id])
