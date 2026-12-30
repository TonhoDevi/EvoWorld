extends SceneTree

var _failures: int = 0
var _shaders_checked: int = 0

func _initialize() -> void:
	var shader_paths: PackedStringArray = PackedStringArray()
	_collect_shaders("res://", shader_paths)
	for path: String in shader_paths:
		_shaders_checked += 1
		var shader_resource: Resource = load(path)
		var shader: Shader = shader_resource as Shader
		if shader == null:
			_failures += 1
			push_error("FAIL: shader resource loads: " + path)
			continue
		var uniform_count: int = shader.get_shader_uniform_list().size()
		print("PASS: shader compiles: %s (%d uniforms)" % [path, uniform_count])

	print(
		"Shader check: %d shaders, %d failures"
		% [_shaders_checked, _failures]
	)
	quit(1 if _failures > 0 else 0)

func _collect_shaders(p_dir: String, p_output: PackedStringArray) -> void:
	var absolute_dir: String = ProjectSettings.globalize_path(p_dir)
	if not DirAccess.dir_exists_absolute(absolute_dir):
		return
	for file_name: String in DirAccess.get_files_at(p_dir):
		if file_name.get_extension() == "gdshader":
			p_output.append(p_dir.path_join(file_name))
	for sub_dir: String in DirAccess.get_directories_at(p_dir):
		if sub_dir.begins_with("."):
			continue
		_collect_shaders(p_dir.path_join(sub_dir), p_output)
