extends SceneTree

const NeuralLabScript = preload("res://src/ui/neural_lab/neural_lab.gd")
const FixtureScript = preload(
	"res://tests/ui/neural_lab/neural_lab_fixture.gd"
)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	await process_frame
	await process_frame
	var lab: NeuralLabScript = NeuralLabScript.new()
	root.add_child(lab)
	await process_frame
	lab.open_snapshot(FixtureScript.build_snapshot())
	for _frame in range(6):
		await process_frame

	var output_path: String = (
		"res://tests/ui/neural_lab/neural_lab_1280x720.png"
	)
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--capture-path="):
			output_path = argument.trim_prefix("--capture-path=")
	if not output_path.is_absolute_path():
		output_path = ProjectSettings.globalize_path(output_path)

	var texture: ViewportTexture = root.get_texture()
	var image: Image = texture.get_image() if texture != null else null
	if image == null:
		push_error("Neural Lab capture requires a rendering viewport")
		quit(1)
		return
	var error: Error = image.save_png(output_path)
	if error != OK:
		push_error("Neural Lab capture failed: " + output_path)
		quit(1)
		return
	print(
		"Neural Lab screenshot: %s (%dx%d)" % [
			output_path,
			image.get_width(),
			image.get_height(),
		]
	)
	quit(0)
