extends Node
## Plays a story: the student walks around, talks to people, picks things up
## and goes through doors until a choice ends the story.

signal exited

const StoryData = preload("res://scripts/story.gd")
const StoryState = preload("res://scripts/story_state.gd")
const Builder = preload("res://scripts/world_builder.gd")
const Player = preload("res://scripts/player.gd")
const CameraRig = preload("res://scripts/camera_rig.gd")
const DialogueBox = preload("res://scripts/dialogue_box.gd")
const TouchStick = preload("res://scripts/touch_stick.gd")
const JumpButton = preload("res://scripts/jump_button.gd")
const Vocabulary = preload("res://scripts/vocabulary.gd")
const WordLists = preload("res://scripts/word_lists.gd")
const QuizPanel = preload("res://scripts/quiz_panel.gd")
const NotebookPanel = preload("res://scripts/notebook_panel.gd")
const TextFiles = preload("res://scripts/text_files.gd")
const Speech = preload("res://scripts/speech.gd")
## Questions in a word quiz.
const QUIZ_LENGTH := 6
## Prop kinds students can't stand in; a jump into them puts the student back.
const WATER := ["river", "pond", "fountain"]
## Made by scripts/make_music.py. Each story opened plays the next one.
const MUSIC: Array[String] = [
	"res://audio/lofi_sunny_walk.ogg",
	"res://audio/lofi_window_seat.ogg",
	"res://audio/lofi_bike_ride.ogg",
]
## What the music button switches between, in order.
const MUSIC_MODES: Array[String] = ["on", "no drums", "off"]
const MUSIC_VOLUME_DB := -12.0
## The music while someone speaks.
const QUIET_MUSIC_DB := -26.0

## True on phones and tablets, and anywhere once the screen has been touched.
## Kept between stories, so the joystick stays after "Play again".
static var touch := OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")
## One of MUSIC_MODES. Also kept between stories.
static var music_mode := "on"
static var next_song := 0

var story: Dictionary
var exit_text := "Exit"
var state
var place_node: Node3D
var player
var rig
## The thing the student is close enough to use, or {}.
var focus := {}
## The character being talked to, or {}.
var speaking := {}
var line := -1
## True while a card, conversation or door transition is in the way.
var busy := true

var goal_label: Label
var backpack: HFlowContainer
var prompt: Button
var exit_button: Button
var music: AudioStreamPlayer
var music_button: Button
## Plays the recorded lines and words.
var speech
var song := ""
var stick: Control
var jump_button: Control
var toasts: VBoxContainer
var dialogue
var overlay: Control
var card_box: VBoxContainer
var fade: ColorRect
## Where the word notebook is kept; tests point it somewhere else.
static var notebook_path: String = Vocabulary.Notebook.PATH
var notebook
## The story's words: its word lists' and its own.
var words: Array = []
## Indices of `words` met so far, in the order they were met.
var met: Array[int] = []
var words_button: Button
## Covers the game while the notebook or a quiz is open.
var sheet: ColorRect
var notebook_panel
var quiz_panel
## The word list the open quiz asks about.
var _quiz_vocabulary: Array = []
var _rng := RandomNumberGenerator.new()
## Saves and opens notebook files.
var notebook_files


func setup(s: Dictionary, exit_button_text := "Exit") -> void:
	story = StoryData.normalized(s)
	words = WordLists.words_for(story)
	exit_text = exit_button_text


func _ready() -> void:
	notebook = Vocabulary.Notebook.new(notebook_path)
	player = Player.new()
	add_child(player)
	rig = CameraRig.new()
	add_child(rig)
	rig.target = player
	rig.exclude(player)
	player.rig = rig
	player.seat_changed.connect(_update_prompt)
	player.splashed.connect(_toast.bind("Splash! The water is too deep."))
	speech = Speech.new()
	speech.started.connect(func(): music.volume_db = QUIET_MUSIC_DB)
	speech.stopped.connect(func(): music.volume_db = MUSIC_VOLUME_DB)
	speech.failed.connect(_toast.bind("Couldn't load the recording."))
	add_child(speech)
	_build_hud()
	_start_music()
	if touch:
		_use_touch()
	_start()


func _start() -> void:
	state = StoryState.new(story)
	met = []
	_update_words_button()
	_refresh_backpack()
	_enter_place()
	var intro: String = story["intro"] if story["intro"] != "" else "Explore, talk to people and see where the story takes you."
	_show_card(story["title"], intro, [["Begin", _close_card]])


func _enter_place() -> void:
	player.stand_up()
	if place_node:
		remove_child(place_node)
		place_node.queue_free()
	place_node = Builder.build_place(story, state.place, state.collected)
	add_child(place_node)
	var props: Array = StoryData.find(story, "places", state.place).get("props", [])
	var entities: Dictionary = place_node.get_meta("entities")
	for i in props.size():
		if props[i]["kind"] in WATER and entities.has("prop:%d" % i):
			entities["prop:%d" % i].set_meta("water", true)
	player.global_position = Vector3(state.pos[0], 0.05, state.pos[1])
	player.velocity = Vector3.ZERO
	rig.snap()
	focus = {}
	_update_prompt()
	var place := StoryData.find(story, "places", state.place)
	_toast(place.get("name", ""))


func _process(_delta: float) -> void:
	stick.visible = touch and not busy
	jump_button.visible = stick.visible
	if place_node:
		Builder.update_walls(place_node, rig.camera.global_position)
	if busy or place_node == null:
		return
	var best := {}
	var best_distance := INF
	for entry in place_node.get_meta("interactables"):
		var node: Node3D = entry["node"]
		if not is_instance_valid(node) or not node.is_inside_tree():
			continue
		# While sitting, the only thing to do is stand up again.
		if player.seat:
			if node == player.seat:
				best = entry
			continue
		var offset: Vector3 = node.global_position - player.global_position
		var d := Vector2(offset.x, offset.z).length()
		if d < entry["radius"] and d < best_distance:
			best = entry
			best_distance = d
	if best.get("node") != focus.get("node"):
		focus = best
		_update_prompt()


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch and not touch:
		touch = true
		_use_touch()


func _unhandled_input(event: InputEvent) -> void:
	if sheet.visible:
		# The quiz takes its own keys first; here only closing is left.
		if event.is_action_pressed("ui_cancel") or (notebook_panel.visible and event.is_action_pressed("notebook")):
			_close_sheet()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("notebook") and not busy:
		get_viewport().set_input_as_handled()
		_open_notebook()
		return
	if event.is_action_pressed("ui_cancel"):
		if not speaking.is_empty():
			_end_talk()
		elif not overlay.visible:
			exited.emit()
		get_viewport().set_input_as_handled()
		return
	if dialogue.visible:
		if event.is_action_pressed("listen"):
			get_viewport().set_input_as_handled()
			_listen()
			return
		# Space jumps, but in a conversation it still moves the talk on.
		if event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode <= KEY_9:
			dialogue.pick(event.keycode - KEY_1)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed("interact") or event.is_action_pressed("jump"):
			dialogue.advance()
			get_viewport().set_input_as_handled()
		return
	if busy:
		return
	if not focus.is_empty() and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		_activate(focus)
	elif event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		player.jump()


func _activate(entry: Dictionary) -> void:
	match entry["kind"]:
		"character":
			_talk(entry)
		"item":
			_pick_up(entry)
		"door":
			_go_through(entry)
		"seat":
			if player.seat:
				player.stand_up()
			else:
				player.sit_on(entry["node"])


# Talking ---------------------------------------------------------------------

func _talk(entry: Dictionary) -> void:
	var character := StoryData.find(story, "characters", entry["id"])
	var start: int = state.opening_line(character)
	if start < 0:
		_toast("%s has nothing to say right now." % character["name"])
		return
	busy = true
	player.frozen = true
	speaking = character
	var node = entry["node"]
	node.face(player.global_position)
	node.talking = true
	player.visual.face(node.global_position)
	prompt.visible = false
	_say(start)


func _say(index: int) -> void:
	line = index
	var options: Array = state.choices(speaking, index)
	if options.is_empty():
		options = [{"index": -1, "text": "Goodbye."}]
	var said: String = speaking["lines"][index]["text"]
	for option in options:
		said += "\n" + option["text"]
	_meet(said)
	var text: String = speaking["lines"][index]["text"]
	speech.stop()
	speech.prepare(speaking["name"], text)
	dialogue.show_line(speaking["name"], Color(speaking["color"]), text, options, Speech.has_clip(speaking["name"], text))


## Says the line on screen, if it was recorded.
func _listen() -> void:
	if not speaking.is_empty():
		speech.say(speaking["name"], speaking["lines"][line]["text"])


func _on_chosen(index: int) -> void:
	if index < 0:
		_end_talk()
		return
	var before: Array = state.inventory.duplicate()
	var next: int = state.choose(speaking, line, index)
	_report_inventory(before)
	if state.ending != "":
		_end_talk()
		_show_ending()
	elif next < 0:
		_end_talk()
	else:
		_say(next)


func _end_talk() -> void:
	speech.stop()
	dialogue.close()
	var node = place_node.get_meta("entities").get("character:" + str(speaking.get("id", "")))
	if node:
		node.talking = false
	speaking = {}
	player.frozen = false
	busy = false
	_remove_collected()
	_update_prompt()


# Items and doors -------------------------------------------------------------

func _pick_up(entry: Dictionary) -> void:
	var before: Array = state.inventory.duplicate()
	state.pick_up(entry["id"])
	_report_inventory(before)
	place_node.get_meta("interactables").erase(entry)
	place_node.get_meta("entities").erase("item:" + entry["id"])
	var node: Node3D = entry["node"]
	var tween := create_tween()
	tween.tween_property(node, "scale", Vector3.ONE * 1.5, 0.12)
	tween.tween_property(node, "scale", Vector3.ONE * 0.01, 0.2)
	tween.tween_callback(node.queue_free)
	focus = {}
	_update_prompt()
	var item: Dictionary = state.item(entry["id"])
	_meet(item["name"] + "\n" + item["description"])
	if item["description"] != "":
		_show_card("You found: %s" % item["name"], item["description"], [["OK", _close_card]])


func _go_through(entry: Dictionary) -> void:
	if StoryData.find(story, "places", entry["to"]).is_empty():
		_toast("This door doesn't lead anywhere yet.")
		return
	busy = true
	player.frozen = true
	prompt.visible = false
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, 0.25)
	tween.tween_callback(_travel.bind(entry["to"]))
	tween.tween_property(fade, "color:a", 0.0, 0.3)
	tween.tween_callback(_resume)


func _travel(to_place: String) -> void:
	state.travel(to_place)
	_enter_place()


func _resume() -> void:
	busy = false
	player.frozen = false
	_update_prompt()


func _remove_collected() -> void:
	var entities: Dictionary = place_node.get_meta("entities")
	var interactables: Array = place_node.get_meta("interactables")
	for entry in interactables.duplicate():
		if entry["kind"] == "item" and state.collected.has(entry["id"]):
			interactables.erase(entry)
			entities.erase("item:" + entry["id"])
			entry["node"].queue_free()


func _report_inventory(before: Array) -> void:
	for id in state.inventory:
		if not before.has(id):
			_toast("Added to your backpack: %s" % state.item(id).get("name", id))
	for id in before:
		if not state.inventory.has(id):
			_toast("You handed over: %s" % state.item(id).get("name", id))
	_refresh_backpack()


func _show_ending() -> void:
	busy = true
	player.frozen = true
	var buttons := [["Play again", _restart], [exit_text, func(): exited.emit()]]
	if _quiz_ready(words):
		# Words met in this story come first; a shared list may hold more.
		buttons.push_front(["Word quiz", func(): _start_quiz(words, [], "Word quiz", met)])
	_show_card("The end", state.ending, buttons)


func _restart() -> void:
	_close_card()
	_start()


func _start_music() -> void:
	music = AudioStreamPlayer.new()
	music.volume_db = MUSIC_VOLUME_DB
	add_child(music)
	song = MUSIC[next_song]
	next_song = (next_song + 1) % MUSIC.size()
	music_button.visible = ResourceLoader.exists(song)
	if music_button.visible:
		_set_music(music_mode)


func _set_music(mode: String) -> void:
	music_mode = mode
	music_button.text = "Music: " + mode
	# Both versions of a song are the same length, so switching keeps the place.
	var at := music.get_playback_position() if music.playing else 0.0
	music.stop()
	if mode == "off":
		return
	music.stream = load(without_drums(song) if mode == "no drums" else song)
	music.stream.loop = true
	music.play(at)


static func without_drums(path: String) -> String:
	return path.replace(".ogg", "_no_drums.ogg")


# Words -----------------------------------------------------------------------

## Notes the story's words that appear in `text`, which the student just read.
func _meet(text: String) -> void:
	var vocabulary: Array = words
	var new_words: Array[String] = []
	for i in Vocabulary.found_in(text, vocabulary):
		if met.has(i):
			continue
		met.append(i)
		notebook.add(vocabulary[i]["word"], vocabulary[i]["meaning"], story["title"])
		new_words.append(vocabulary[i]["word"])
	if new_words.is_empty():
		return
	notebook.save()
	_update_words_button()
	if new_words.size() == 1:
		_toast("New word in your notebook: %s" % new_words[0])
	else:
		_toast("%d new words in your notebook" % new_words.size())


func _update_words_button() -> void:
	if words_button == null:
		return
	words_button.visible = not words.is_empty() or not notebook.entries.is_empty()
	words_button.text = "Words  %d" % met.size()


func _open_notebook() -> void:
	var here := []
	for i in met:
		var entry: Dictionary = words[i]
		var kept: int = notebook.find(entry["word"], story["title"])
		here.append(notebook.entries[kept] if kept >= 0 else entry)
	var others := []
	for title in notebook.stories():
		if title != story["title"]:
			others.append({"story": title, "words": notebook.in_story(title)})
	notebook_panel.show_words(here, others, _quiz_ready(notebook.as_vocabulary()), notebook.due().size())
	notebook_panel.show_status("")
	_open_sheet(notebook_panel)


func _export_notebook() -> void:
	notebook_files.ask_save(notebook.to_text(), "my_words.json")


## Adds the words of an exported notebook, then shows the notebook again.
func _import_notebook(text: String) -> void:
	var added: int = notebook.merge(text)
	if added < 0:
		notebook_panel.show_status("That file isn't a word notebook. Pick a file you exported with Export.", false)
		return
	notebook.save()
	_open_notebook()
	notebook_panel.show_status("Added %d new word%s." % [added, "" if added == 1 else "s"] if added > 0 else "No new words: you already had all of them.")


## Whether a list has enough words for a quiz (a question needs a wrong answer).
func _quiz_ready(vocabulary: Array) -> bool:
	return vocabulary.filter(func(e): return e["word"] != "" and e["meaning"] != "").size() >= 2


## A quiz over `vocabulary`; with `only`, over those entries (indices); the
## `prefer` entries are asked first.
func _start_quiz(vocabulary: Array, only: Array = [], title := "Word quiz", prefer: Array = []) -> void:
	_ask(Vocabulary.make_quiz(vocabulary, QUIZ_LENGTH, _rng, only, prefer), vocabulary, title)


## A quiz over the words due for review, from every story.
func _start_review() -> void:
	_ask(notebook.review(_rng), notebook.as_vocabulary(), "Words due today")


func _ask(questions: Array, vocabulary: Array, title: String) -> void:
	if questions.is_empty():
		return
	_quiz_vocabulary = vocabulary
	overlay.visible = false
	quiz_panel.start(questions, title)
	_open_sheet(quiz_panel)


func _on_quiz_answer(entry: int, correct: bool) -> void:
	var word: Dictionary = _quiz_vocabulary[entry]
	var title: String = word.get("story", story["title"])
	notebook.add(word["word"], word["meaning"], title)
	notebook.record(word["word"], title, correct)
	notebook.save()


func _open_sheet(panel: Control) -> void:
	busy = true
	player.frozen = true
	prompt.visible = false
	notebook_panel.visible = panel == notebook_panel
	quiz_panel.visible = panel == quiz_panel
	sheet.visible = true


## Closes the notebook or quiz: back to the ending if the story is over.
func _close_sheet() -> void:
	speech.stop()
	sheet.visible = false
	if state.ending != "":
		_show_ending()
		return
	busy = false
	player.frozen = false
	_update_words_button()
	_update_prompt()


# HUD -------------------------------------------------------------------------

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var margin := MarginContainer.new()
	_full_rect(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	layer.add_child(margin)
	var column := VBoxContainer.new()
	_ignore(column)
	margin.add_child(column)

	var top := HBoxContainer.new()
	_ignore(top)
	column.add_child(top)
	var goal_panel := PanelContainer.new()
	goal_panel.theme_type_variation = "Card"
	goal_panel.custom_minimum_size.x = 340
	goal_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	goal_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(goal_panel)
	var goal_box := VBoxContainer.new()
	_ignore(goal_box)
	goal_panel.add_child(goal_box)
	var title := Label.new()
	title.text = story["title"]
	title.theme_type_variation = "HeaderLabel"
	goal_box.add_child(title)
	goal_label = Label.new()
	goal_label.text = story["goal"]
	goal_label.visible = story["goal"] != ""
	goal_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goal_label.custom_minimum_size.x = 320
	goal_box.add_child(goal_label)
	var backpack_label := Label.new()
	backpack_label.text = "BACKPACK"
	backpack_label.theme_type_variation = "SectionLabel"
	goal_box.add_child(backpack_label)
	backpack = HFlowContainer.new()
	_ignore(backpack)
	goal_box.add_child(backpack)

	top.add_child(_spacer(true, false))
	words_button = Button.new()
	words_button.focus_mode = Control.FOCUS_NONE
	words_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	words_button.tooltip_text = "Your word notebook (V)"
	words_button.pressed.connect(func():
		if not busy:
			_open_notebook()
	)
	top.add_child(words_button)
	var gap := Control.new()
	gap.custom_minimum_size.x = 10
	_ignore(gap)
	top.add_child(gap)
	music_button = Button.new()
	music_button.focus_mode = Control.FOCUS_NONE
	music_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	music_button.pressed.connect(func(): _set_music(MUSIC_MODES[(MUSIC_MODES.find(music_mode) + 1) % MUSIC_MODES.size()]))
	top.add_child(music_button)
	exit_button = Button.new()
	exit_button.text = exit_text
	exit_button.focus_mode = Control.FOCUS_NONE
	exit_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	exit_button.pressed.connect(func(): exited.emit())
	top.add_child(exit_button)

	column.add_child(_spacer(false, true))
	var bottom := VBoxContainer.new()
	_ignore(bottom)
	bottom.alignment = BoxContainer.ALIGNMENT_END
	bottom.add_theme_constant_override("separation", 12)
	column.add_child(bottom)
	prompt = Button.new()
	prompt.theme_type_variation = "AccentButton"
	prompt.focus_mode = Control.FOCUS_NONE
	prompt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	prompt.visible = false
	prompt.pressed.connect(func():
		if not focus.is_empty():
			_activate(focus)
	)
	bottom.add_child(prompt)
	dialogue = DialogueBox.new()
	dialogue.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dialogue.chosen.connect(_on_chosen)
	dialogue.listen.connect(_listen)
	bottom.add_child(dialogue)

	var toast_margin := MarginContainer.new()
	_full_rect(toast_margin)
	toast_margin.add_theme_constant_override("margin_top", 24)
	layer.add_child(toast_margin)
	toasts = VBoxContainer.new()
	_ignore(toasts)
	toasts.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toasts.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	toast_margin.add_child(toasts)

	stick = TouchStick.new()
	stick.visible = false
	stick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_KEEP_SIZE, 30)
	layer.add_child(stick)
	jump_button = JumpButton.new()
	jump_button.visible = false
	jump_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 40)
	jump_button.pressed.connect(func():
		if not busy:
			player.jump()
	)
	layer.add_child(jump_button)

	overlay = ColorRect.new()
	overlay.color = Color(0.1, 0.08, 0.05, 0.45)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	layer.add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var card := PanelContainer.new()
	card.theme_type_variation = "Card"
	card.custom_minimum_size = Vector2(600, 0)
	center.add_child(card)
	card_box = VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 16)
	card.add_child(card_box)

	sheet = ColorRect.new()
	sheet.color = Color(0.1, 0.08, 0.05, 0.45)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.visible = false
	layer.add_child(sheet)
	var sheet_center := CenterContainer.new()
	sheet_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.add_child(sheet_center)
	notebook_panel = NotebookPanel.new()
	notebook_panel.speech = speech
	notebook_panel.closed.connect(_close_sheet)
	notebook_panel.export_requested.connect(_export_notebook)
	notebook_panel.import_requested.connect(func(): notebook_files.ask_open())
	notebook_files = TextFiles.new()
	notebook_files.filter = "*.json ; Word notebooks"
	notebook_files.opened.connect(func(_name, text): _import_notebook(text))
	notebook_files.saved.connect(func(file_name): notebook_panel.show_status("Saved your words as %s. Import it on another device to keep collecting." % file_name))
	notebook_files.failed.connect(func(message): notebook_panel.show_status(message, false))
	add_child(notebook_files)
	notebook_panel.practise.connect(func(): _start_quiz(notebook.as_vocabulary(), [], "Practise your words"))
	notebook_panel.review.connect(_start_review)
	sheet_center.add_child(notebook_panel)
	quiz_panel = QuizPanel.new()
	quiz_panel.speech = speech
	quiz_panel.answered.connect(_on_quiz_answer)
	quiz_panel.done.connect(_close_sheet)
	quiz_panel.practise.connect(func(entries: Array): _start_quiz(_quiz_vocabulary, entries, "Practise again"))
	sheet_center.add_child(quiz_panel)

	fade = ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(fade)


func _show_card(title: String, text: String, buttons: Array) -> void:
	busy = true
	player.frozen = true
	for child in card_box.get_children():
		card_box.remove_child(child)
		child.queue_free()
	var heading := Label.new()
	heading.text = title
	heading.theme_type_variation = "HeaderLabel"
	heading.add_theme_font_size_override("font_size", 30)
	card_box.add_child(heading)
	var body := Label.new()
	body.text = text
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size.x = 560
	body.add_theme_font_size_override("font_size", 19)
	card_box.add_child(body)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	card_box.add_child(row)
	for i in buttons.size():
		var button := Button.new()
		button.text = buttons[i][0]
		if i == 0:
			button.theme_type_variation = "AccentButton"
		if touch:
			button.custom_minimum_size = Vector2(150, 64)
		button.pressed.connect(buttons[i][1])
		row.add_child(button)
	overlay.visible = true
	var first: Button = row.get_child(0)
	first.grab_focus.call_deferred()


func _close_card() -> void:
	overlay.visible = false
	busy = false
	player.frozen = false
	_update_prompt()


func _update_prompt() -> void:
	if prompt == null:
		return
	prompt.visible = not busy and not focus.is_empty()
	if prompt.visible:
		var label: String = "Stand up" if player.seat else focus["label"]
		prompt.text = label if touch else "E   %s" % label


## Shows the joystick and makes the buttons big enough to tap.
func _use_touch() -> void:
	prompt.custom_minimum_size = Vector2(320, 88)
	prompt.add_theme_font_size_override("font_size", 26)
	exit_button.custom_minimum_size = Vector2(120, 60)
	dialogue.touch = true
	notebook_panel.touch = true
	quiz_panel.touch = true
	words_button.custom_minimum_size = Vector2(120, 60)
	stick.visible = not busy
	jump_button.visible = stick.visible
	_update_prompt()


func _refresh_backpack() -> void:
	for child in backpack.get_children():
		backpack.remove_child(child)
		child.queue_free()
	if state.inventory.is_empty():
		var empty := Label.new()
		empty.text = "Empty"
		empty.theme_type_variation = "MutedLabel"
		backpack.add_child(empty)
	for id in state.inventory:
		var item: Dictionary = state.item(id)
		var chip := PanelContainer.new()
		chip.theme_type_variation = "Chip"
		chip.tooltip_text = item.get("description", "")
		var row := HBoxContainer.new()
		chip.add_child(row)
		var dot := ColorRect.new()
		dot.color = Color(item.get("color", "#f2c14e"))
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(dot)
		var name_label := Label.new()
		name_label.text = item.get("name", id)
		row.add_child(name_label)
		backpack.add_child(chip)


func _toast(text: String) -> void:
	if text == "" or toasts == null:
		return
	var chip := PanelContainer.new()
	chip.theme_type_variation = "Chip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var label := Label.new()
	label.text = text
	chip.add_child(label)
	toasts.add_child(chip)
	chip.modulate.a = 0.0
	var tween := chip.create_tween()
	tween.tween_property(chip, "modulate:a", 1.0, 0.2)
	tween.tween_interval(2.6)
	tween.tween_property(chip, "modulate:a", 0.0, 0.4)
	tween.tween_callback(chip.queue_free)


func _full_rect(control: Control) -> void:
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ignore(control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _spacer(horizontal: bool, vertical: bool) -> Control:
	var spacer := Control.new()
	_ignore(spacer)
	if horizontal:
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if vertical:
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return spacer
