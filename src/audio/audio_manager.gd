extends Node

const MusicDirector = preload("res://src/audio/music_director.gd")
const SfxPool = preload("res://src/audio/sfx_pool.gd")
const BUSES := {
	"music": &"Music", "sfx": &"SFX", "ambience": &"Ambience", "ui": &"UI",
}

var _music: MusicDirector
var _effects: SfxPool

func _init(play_in_headless: bool = false) -> void:
	if not play_in_headless and DisplayServer.get_name() == "headless":
		return
	_effects = SfxPool.new()
	_music = MusicDirector.new()
	add_child(_effects)
	add_child(_music)

func _enter_tree() -> void:
	if _music == null:
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var tree := get_tree()
	tree.node_added.connect(_connect_button)
	tree.node_removed.connect(_disconnect_button)
	for button: Node in tree.root.find_children("*", "BaseButton", true, false):
		_connect_button(button)

func _exit_tree() -> void:
	if _music == null:
		return
	var tree := get_tree()
	tree.node_added.disconnect(_connect_button)
	tree.node_removed.disconnect(_disconnect_button)
	for button: Node in tree.root.find_children("*", "BaseButton", true, false):
		_disconnect_button(button)

func apply_settings(values: Dictionary) -> void:
	if _music == null:
		return
	for key: String in BUSES:
		if not values.has(key):
			continue
		var index := AudioServer.get_bus_index(BUSES[key])
		if index < 0:
			continue
		var gain := clampf(float(values[key]), 0.0, 1.0)
		if gain > 0.0:
			AudioServer.set_bus_volume_linear(index, gain * gain)
		AudioServer.set_bus_mute(index, gain <= 0.0)

func cue(event: String) -> void:
	if _music == null or not is_node_ready() or not is_inside_tree():
		return
	match event:
		"candidate", "confirmed", "extinct":
			_music.sting(event)
		_:
			_effects.play(event)

func set_instability(value: float) -> void:
	if _music != null:
		_music.target = clampf(value, 0.0, 1.0)

func _connect_button(node: Node) -> void:
	if node is BaseButton and not node.pressed.is_connected(_confirm):
		node.mouse_entered.connect(_hover)
		node.pressed.connect(_confirm)

func _disconnect_button(node: Node) -> void:
	if node is BaseButton and node.pressed.is_connected(_confirm):
		node.mouse_entered.disconnect(_hover)
		node.pressed.disconnect(_confirm)

func _hover() -> void:
	cue("hover")

func _confirm() -> void:
	cue("confirm")
