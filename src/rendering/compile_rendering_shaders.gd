extends SceneTree

var failed: int = 0

func _initialize() -> void:
	var paths: PackedStringArray = _find_shader_paths("res://src/shaders")
	for path: String in paths:
		print("compiling ", path)
		var shader_resource: Resource = load(path)
		var shader: Shader = shader_resource as Shader
		if shader == null:
			failed += 1
			push_error("FAIL shader resource: " + path)
			continue
		var uniforms: Array = shader.get_shader_uniform_list()
		print("  uniforms=%d" % uniforms.size())

	var script_paths: PackedStringArray = _find_script_paths("res://src/rendering")
	for script_path: String in script_paths:
		print("loading ", script_path)
		var script_resource: Resource = load(script_path)
		var script: Script = script_resource as Script
		if script == null:
			failed += 1
			push_error("FAIL rendering script: " + script_path)

	print("Compiled %d rendering shaders and loaded %d rendering scripts" % [
		paths.size(),
		script_paths.size(),
	])
	quit(1 if failed > 0 else 0)

func _find_shader_paths(p_dir: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file_name: String in DirAccess.get_files_at(p_dir):
		if file_name.get_extension() == "gdshader":
			found.append(p_dir.path_join(file_name))
	return found

func _find_script_paths(p_dir: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file_name: String in DirAccess.get_files_at(p_dir):
		if file_name.get_extension() == "gd":
			found.append(p_dir.path_join(file_name))
	return found
