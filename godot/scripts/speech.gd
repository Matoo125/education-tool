extends Node
## Plays the recordings of lines and words made by scripts/make_speech.py.
##
## speech/clips.json maps "<speaker>\n<text on screen>" to a file, so a line
## that a teacher changes has no recording instead of a wrong one. The clips
## stay out of the web export, to keep the first load small: the browser
## fetches each from the speech/ folder beside the page when it's needed.

signal started
signal stopped
## A recording couldn't be loaded.
signal failed

const INDEX := "res://speech/clips.json"
const FOLDER := "res://speech/clips/"
## The speaker name vocabulary is recorded under.
const WORDS := "Words"

## {key: file name}; null until first used. Tests put their own here.
static var index = null
## Streams loaded so far, by file name.
static var cache := {}

var player: AudioStreamPlayer
## The clip to play once it arrives.
var _wanted := ""
var _loading := {}


func _init() -> void:
	player = AudioStreamPlayer.new()
	player.finished.connect(func(): stopped.emit())
	add_child(player)


static func clip(who: String, text: String) -> String:
	if index == null:
		var data = JSON.parse_string(FileAccess.get_file_as_string(INDEX)) if FileAccess.file_exists(INDEX) else null
		index = data if data is Dictionary else {}
	return str(index.get(who + "\n" + text, ""))


static func has_clip(who: String, text: String) -> bool:
	return clip(who, text) != ""


## Gets a recording ready, so it starts at once when asked for.
func prepare(who: String, text: String) -> void:
	var file := clip(who, text)
	if file != "":
		_load(file)


## Plays a recording, from the start if it's already playing.
func say(who: String, text: String) -> void:
	stop()
	var file := clip(who, text)
	if file == "":
		return
	_wanted = file
	if cache.has(file):
		_play(file)
	else:
		_load(file)


func stop() -> void:
	_wanted = ""
	if player.playing:
		player.stop()
		stopped.emit()


## A button that says the word, or null when there is no recording.
func word_button(word: String) -> Button:
	if not has_clip(WORDS, word):
		return null
	var button := Button.new()
	button.text = "Listen"
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(say.bind(WORDS, word))
	return button


func _play(file: String) -> void:
	_wanted = ""
	player.stream = cache[file]
	player.play()
	started.emit()


func _load(file: String) -> void:
	if cache.has(file) or _loading.has(file):
		return
	if not OS.has_feature("web"):
		_loaded(file, FileAccess.get_file_as_bytes(FOLDER + file))
		return
	_loading[file] = true
	var request := HTTPRequest.new()
	add_child(request)
	request.request_completed.connect(func(result: int, code: int, _headers, body: PackedByteArray):
		request.queue_free()
		_loading.erase(file)
		_loaded(file, body if result == HTTPRequest.RESULT_SUCCESS and code == 200 else PackedByteArray())
	)
	var url = JavaScriptBridge.eval("new URL('speech/', document.baseURI).href", true)
	if request.request(str(url) + file) != OK:
		request.queue_free()
		_loading.erase(file)
		_loaded(file, PackedByteArray())


func _loaded(file: String, bytes: PackedByteArray) -> void:
	if not bytes.is_empty():
		var stream := AudioStreamMP3.new()
		stream.data = bytes
		if stream.get_length() > 0.0:
			cache[file] = stream
	if _wanted != file:
		return
	if cache.has(file):
		_play(file)
	else:
		_wanted = ""
		failed.emit()
