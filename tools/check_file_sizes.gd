extends SceneTree

# Orçamento de tamanho por arquivo GDScript.
# Uso: godot --headless --path . --script res://tools/check_file_sizes.gd
# Com "-- --strict" o processo termina com erro se houver arquivo acima do limite duro.

const SOFT_LIMIT: int = 600
const HARD_LIMIT: int = 1000
const TEST_SOFT_LIMIT: int = 900
const SCAN_ROOTS: Array[String] = ["res://src", "res://tools", "res://tests"]
const EXTRA_FILES: Array[String] = ["res://main.gd"]

var _rows: Array[Dictionary] = []

func _initialize() -> void:
	var strict: bool = OS.get_cmdline_user_args().has("--strict")
	var paths: PackedStringArray = PackedStringArray()
	for root: String in SCAN_ROOTS:
		_collect(root, paths)
	for extra: String in EXTRA_FILES:
		if FileAccess.file_exists(extra):
			paths.append(extra)

	for path: String in paths:
		_rows.append({"path": path, "lines": _count_lines(path)})
	_rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["lines"] > b["lines"])

	var over_hard: int = 0
	var over_soft: int = 0
	for row: Dictionary in _rows:
		var path: String = row["path"]
		var lines: int = row["lines"]
		var soft: int = TEST_SOFT_LIMIT if path.begins_with("res://tests") else SOFT_LIMIT
		if lines > HARD_LIMIT:
			over_hard += 1
			print("HARD  %5d  %s" % [lines, path])
		elif lines > soft:
			over_soft += 1
			print("SOFT  %5d  %s" % [lines, path])

	print(
		"File size budget: %d files, %d above hard limit (%d), %d above soft limit (%d)"
		% [_rows.size(), over_hard, HARD_LIMIT, over_soft, SOFT_LIMIT]
	)
	quit(1 if strict and over_hard > 0 else 0)

func _count_lines(p_path: String) -> int:
	var file: FileAccess = FileAccess.open(p_path, FileAccess.READ)
	if file == null:
		return 0
	var count: int = 0
	while not file.eof_reached():
		file.get_line()
		count += 1
	return count

func _collect(p_directory: String, p_output: PackedStringArray) -> void:
	var directory: DirAccess = DirAccess.open(p_directory)
	if directory == null:
		return
	directory.list_dir_begin()
	var entry: String = directory.get_next()
	while not entry.is_empty():
		if not entry.begins_with("."):
			var full_path: String = p_directory.path_join(entry)
			if directory.current_is_dir():
				_collect(full_path, p_output)
			elif entry.ends_with(".gd"):
				p_output.append(full_path)
		entry = directory.get_next()
	directory.list_dir_end()
