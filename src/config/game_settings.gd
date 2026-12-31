extends RefCounted

const PATH := "user://evoworld_settings.json"
const VERSION := 1
const UI_SCALES := [0.9, 1.0, 1.1]
const DEFAULTS := {
	"music": 0.65, "sfx": 0.8, "ambience": 0.6, "ui": 0.8,
	"reduce_motion": false, "reduce_flash": false, "reduce_shake": false,
	"compact": false, "intent_markers": true, "large_text": false,
	"fullscreen": false, "vsync": true, "ui_scale": 1.0,
}

var values: Dictionary = DEFAULTS.duplicate()
var _path: String
var _newer_version := false
var _keep_backup := false

func _init(path: String) -> void:
	_path = path

func read() -> String:
	if _path.is_empty():
		return ""
	for path: String in [_path, _path + ".bak"]:
		if not FileAccess.file_exists(path):
			continue
		var document := JSON.new()
		if document.parse(FileAccess.get_file_as_string(path)) != OK or not document.data is Dictionary:
			continue
		var data: Dictionary = document.data
		if not data.get("version") is float:
			continue
		_newer_version = data.version > VERSION
		if _newer_version:
			return "Preferências de uma versão mais recente. O arquivo será preservado."
		if data.version == VERSION and data.get("settings") is Dictionary:
			values = _validated(data.settings)
			_keep_backup = path != _path
			return "Preferências recuperadas da cópia de segurança." if _keep_backup else ""
	return "Preferências inválidas. Usando os padrões." if FileAccess.file_exists(_path) else ""

func save(changes: Dictionary) -> Error:
	if _newer_version:
		return ERR_UNAVAILABLE
	var next := _validated(changes)
	if not _path.is_empty():
		var error := _write(next)
		if error != OK:
			return error
	values = next
	return OK

func _validated(source: Dictionary) -> Dictionary:
	var result := DEFAULTS.duplicate()
	for key: String in DEFAULTS:
		var value: Variant = source.get(key)
		if DEFAULTS[key] is bool:
			if value is bool:
				result[key] = value
		elif (value is float or value is int) and is_finite(value):
			if key == "ui_scale":
				if value in UI_SCALES:
					result[key] = float(value)
			else:
				result[key] = clampf(value, 0.0, 1.0)
	return result

func _write(next: Dictionary) -> Error:
	var path := ProjectSettings.globalize_path(_path)
	var pending := path + ".tmp"
	var file := FileAccess.open(pending, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var written := file.store_string(JSON.stringify({"version": VERSION, "settings": next}))
	file.close()
	if not written:
		return ERR_FILE_CANT_WRITE
	if not _keep_backup and FileAccess.file_exists(path):
		var backup_error := DirAccess.rename_absolute(path, path + ".bak")
		if backup_error != OK:
			return backup_error
	var error := DirAccess.rename_absolute(pending, path)
	if error == OK:
		_keep_backup = false
	return error
