extends SceneTree

var _failures: int = 0
var _scripts_checked: int = 0
var _scenes_checked: int = 0

func _initialize() -> void:
	_check_project()
	_check_script_compilation()
	_check_scene_paths()
	_check_scene_resources()
	print(
		"Project check: %d scripts, %d scenes, %d failures"
		% [_scripts_checked, _scenes_checked, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _check(p_condition: bool, p_label: String) -> void:
	if p_condition:
		print("PASS: " + p_label)
	else:
		_failures += 1
		push_error("FAIL: " + p_label)

func _check_project() -> void:
	_check(FileAccess.file_exists("res://project.godot"), "project.godot exists")
	var project_text: String = FileAccess.get_file_as_string("res://project.godot")
	var main_scene: String = _project_setting(project_text, "run/main_scene")
	_check(not main_scene.is_empty(), "project main scene is configured")
	if not main_scene.is_empty():
		_check(ResourceLoader.exists(main_scene, ""), "main scene resource exists")
		var main_text: String = FileAccess.get_file_as_string(main_scene)
		_check(main_text.contains('type="Node3D"'), "main scene uses a Node3D root")

func _check_script_compilation() -> void:
	var script_paths: PackedStringArray = PackedStringArray()
	_collect_files("res://src", "gd", script_paths)
	_collect_files("res://tests", "gd", script_paths)
	_collect_files("res://tools", "gd", script_paths)
	if FileAccess.file_exists("res://main.gd"):
		script_paths.append("res://main.gd")

	for path: String in script_paths:
		_scripts_checked += 1
		var script_resource: Resource = load(path)
		var script: Script = script_resource as Script
		_check(
			script != null and (script.can_instantiate() or script.is_abstract()),
			"GDScript compiles: " + path
		)

func _check_scene_paths() -> void:
	var scene_paths: PackedStringArray = PackedStringArray()
	_collect_files("res://", "tscn", scene_paths)
	for path: String in scene_paths:
		if _should_skip_path(path):
			continue
		_scenes_checked += 1
		var scene_resource: Resource = load(path)
		var scene: PackedScene = scene_resource as PackedScene
		_check(scene != null, "scene loads: " + path)
		var text: String = FileAccess.get_file_as_string(path)
		_check_scene_references(path, text)
		_check_scene_resource_ids(path, text)
		_check_scene_node_paths(path, text)

func _check_scene_resources() -> void:
	var script_paths: PackedStringArray = PackedStringArray()
	_collect_files("res://src", "gd", script_paths)
	_collect_files("res://tests", "gd", script_paths)
	_collect_files("res://tools", "gd", script_paths)
	if FileAccess.file_exists("res://main.gd"):
		script_paths.append("res://main.gd")

	for path: String in script_paths:
		var text: String = FileAccess.get_file_as_string(path)
		_check_res_resource_references(path, text)

func _check_scene_references(p_scene_path: String, p_text: String) -> void:
	var references: Array[String] = _extract_res_paths(p_text)
	for reference: String in references:
		_check(
			ResourceLoader.exists(reference, "") or FileAccess.file_exists(reference),
			p_scene_path + " reference exists: " + reference
		)

func _check_res_resource_references(p_source_path: String, p_text: String) -> void:
	var references: Array[String] = _extract_load_references(p_text)
	for reference: String in references:
		_check(
			ResourceLoader.exists(reference, "") or FileAccess.file_exists(reference),
			p_source_path + " resource exists: " + reference
		)

func _check_scene_resource_ids(p_scene_path: String, p_text: String) -> void:
	var ext_ids: Dictionary = {}
	var sub_ids: Dictionary = {}
	for line: String in p_text.split("\n"):
		if line.begins_with("[ext_resource"):
			var id: String = _attribute(line, "id")
			if not id.is_empty():
				ext_ids[id] = true
		elif line.begins_with("[sub_resource"):
			var id: String = _attribute(line, "id")
			if not id.is_empty():
				sub_ids[id] = true

	for line: String in p_text.split("\n"):
		if line.contains("ExtResource("):
			var id: String = _resource_id(line, "ExtResource")
			if not id.is_empty():
				_check(ext_ids.has(id), p_scene_path + " has declared ExtResource: " + id)
		elif line.contains("SubResource("):
			var id: String = _resource_id(line, "SubResource")
			if not id.is_empty():
				_check(sub_ids.has(id), p_scene_path + " has declared SubResource: " + id)

func _check_scene_node_paths(p_scene_path: String, p_text: String) -> void:
	var root_name: String = ""
	var known_paths: Dictionary = {}
	var root_count: int = 0

	for line: String in p_text.split("\n"):
		if not line.begins_with("[node "):
			continue

		var name: String = _attribute(line, "name")
		var parent: String = _attribute(line, "parent")
		if name.is_empty():
			continue

		if parent.is_empty():
			root_count += 1
			root_name = name
			known_paths["."] = root_name
			known_paths[root_name] = root_name
			continue

		var full_parent: String = ""
		if parent == ".":
			full_parent = root_name
		elif parent == "..":
			full_parent = root_name
		else:
			full_parent = root_name + "/" + parent

		_check(
			not root_name.is_empty()
				and (
					parent == "."
					or parent == ".."
					or known_paths.has(parent)
					or known_paths.has(full_parent)
				),
			p_scene_path + " node parent exists: " + parent
		)

		var full_path: String = (
			full_parent + "/" + name
			if not full_parent.is_empty()
			else name
		)
		known_paths[name] = full_path
		known_paths[parent] = full_parent
		known_paths[full_path] = full_path

	_check(root_count == 1, p_scene_path + " has exactly one root node")

func _collect_files(p_dir: String, p_extension: String, p_output: PackedStringArray) -> void:
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(p_dir)):
		return
	for file_name: String in DirAccess.get_files_at(p_dir):
		if file_name.get_extension() == p_extension:
			p_output.append(p_dir.path_join(file_name))
	for sub_dir: String in DirAccess.get_directories_at(p_dir):
		if sub_dir.begins_with("."):
			continue
		_collect_files(p_dir.path_join(sub_dir), p_extension, p_output)

func _extract_load_references(p_text: String) -> Array[String]:
	var result: Array[String] = []
	var needles: Array[String] = [
		'preload("',
		'load("',
		"preload('",
		"load('",
	]
	for needle: String in needles:
		var search_index: int = 0
		while true:
			var index: int = p_text.find(needle, search_index)
			if index < 0:
				break
			var start: int = index + needle.length()
			var quote: String = "\"" if needle.ends_with("\"") else "'"
			var end: int = p_text.find(quote, start)
			if end >= 0:
				var reference: String = p_text.substr(start, end - start)
				if reference.begins_with("res://") and not result.has(reference):
					result.append(reference)
			search_index = start
	return result

func _extract_res_paths(p_text: String) -> Array[String]:
	var result: Array[String] = []
	var search_index: int = 0
	while true:
		var index: int = p_text.find("res://", search_index)
		if index < 0:
			break
		var end: int = index
		while end < p_text.length():
			var character: String = p_text.substr(end, 1)
			if (
				character == "\""
				or character == "'"
				or character == ")"
				or character == " "
				or character == "\t"
				or character == "\n"
				or character == "\r"
			):
				break
			end += 1
		var reference: String = p_text.substr(index, end - index)
		if not reference.is_empty() and not result.has(reference):
			result.append(reference)
		search_index = index + 6
	return result

func _project_setting(p_project_text: String, p_key: String) -> String:
	var needle: String = p_key + "=\""
	for line: String in p_project_text.split("\n"):
		var index: int = line.find(needle)
		if index >= 0:
			var start: int = index + needle.length()
			var end: int = line.find("\"", start)
			if end >= 0:
				return line.substr(start, end - start)
	return ""

func _attribute(p_line: String, p_name: String) -> String:
	var needle: String = p_name + "=\""
	var index: int = p_line.find(needle)
	if index < 0:
		return ""
	var start: int = index + needle.length()
	var end: int = p_line.find("\"", start)
	if end < 0:
		return ""
	return p_line.substr(start, end - start)

func _resource_id(p_line: String, p_type: String) -> String:
	var needle: String = p_type + "(\""
	var index: int = p_line.find(needle)
	if index < 0:
		return ""
	var start: int = index + needle.length()
	var end: int = p_line.find("\"", start)
	if end < 0:
		return ""
	return p_line.substr(start, end - start)

func _should_skip_path(p_path: String) -> bool:
	var lower_path: String = p_path.to_lower()
	return (
		lower_path.contains("/.godot/")
		or lower_path.contains("/.git/")
		or lower_path.contains("/.agents/")
		or lower_path.contains("/.claude/")
	)
