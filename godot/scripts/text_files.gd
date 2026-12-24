extends Node
## Saving and opening a text file the student or teacher chooses, on the
## desktop with the system's file dialogs and in a browser with a download or
## an upload. Used for the word notebook.

signal opened(file_name: String, text: String)
signal saved(file_name: String)
signal failed(message: String)

const StoryFiles = preload("res://scripts/story_files.gd")
const UITheme = preload("res://scripts/ui_theme.gd")

## What the dialogs show, e.g. "*.json ; Word notebooks".
var filter := "*.json ; JSON files"
var _open_dialog: FileDialog
var _save_dialog: FileDialog
var _upload_callback: JavaScriptObject
var _text := ""


func _ready() -> void:
	if StoryFiles.on_web():
		JavaScriptBridge.eval(StoryFiles.UPLOAD_JS, true)
		_upload_callback = JavaScriptBridge.create_callback(func(args): opened.emit(str(args[0]), str(args[1])))
		return
	_open_dialog = _dialog(FileDialog.FILE_MODE_OPEN_FILE)
	_open_dialog.file_selected.connect(_read)
	_save_dialog = _dialog(FileDialog.FILE_MODE_SAVE_FILE)
	_save_dialog.file_selected.connect(_write)


func _dialog(mode: FileDialog.FileMode) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.file_mode = mode
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.filters = PackedStringArray([filter])
	dialog.use_native_dialog = true
	dialog.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	add_child(dialog)
	UITheme.apply(dialog)
	return dialog


## Asks where to save `text`; in a browser it downloads straight away.
func ask_save(text: String, file_name: String) -> void:
	if StoryFiles.on_web():
		JavaScriptBridge.download_buffer(text.to_utf8_buffer(), file_name, "application/json")
		saved.emit(file_name)
		return
	_text = text
	_save_dialog.current_file = file_name
	_save_dialog.popup_centered_ratio(0.6)


## Asks for a file to open; emits `opened` with its text.
func ask_open() -> void:
	if StoryFiles.on_web():
		JavaScriptBridge.get_interface("window").educoreUpload(_upload_callback)
	else:
		_open_dialog.popup_centered_ratio(0.6)


func _read(file_path: String) -> void:
	if not FileAccess.file_exists(file_path):
		failed.emit("%s doesn't exist." % file_path)
		return
	opened.emit(file_path.get_file(), FileAccess.get_file_as_string(file_path))


func _write(file_path: String) -> void:
	var file := FileAccess.open(file_path, FileAccess.WRITE)
	if file == null:
		failed.emit("Couldn't save %s: %s" % [file_path.get_file(), error_string(FileAccess.get_open_error())])
		return
	file.store_string(_text)
	file = null
	saved.emit(file_path.get_file())
