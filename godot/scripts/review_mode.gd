extends Node
## A quiz over the words due today, from every story in the notebook, opened
## from the menu so students can review without starting a story.

const Vocabulary = preload("res://scripts/vocabulary.gd")
const QuizPanel = preload("res://scripts/quiz_panel.gd")
const PlayMode = preload("res://scripts/play_mode.gd")
const Speech = preload("res://scripts/speech.gd")

signal exited

var notebook
var quiz_panel
## Leaves the review early; tablets have no Escape key.
var menu_button: Button
var _vocabulary: Array = []
var _rng := RandomNumberGenerator.new()


## How many words are due, or 0 when there are too few words for a quiz.
static func due_count() -> int:
	var book = Vocabulary.Notebook.new(PlayMode.notebook_path)
	return 0 if book.review(RandomNumberGenerator.new()).is_empty() else book.due().size()


func _ready() -> void:
	notebook = Vocabulary.Notebook.new(PlayMode.notebook_path)
	_vocabulary = notebook.as_vocabulary()
	var layer := CanvasLayer.new()
	add_child(layer)
	var background := ColorRect.new()
	background.color = Color("dfe9e2")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(background)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_child(center)
	quiz_panel = QuizPanel.new()
	quiz_panel.touch = PlayMode.touch
	quiz_panel.speech = Speech.new()
	add_child(quiz_panel.speech)
	quiz_panel.praise = "Each word comes back in a few days, and later each time you still know it."
	quiz_panel.answered.connect(_on_answer)
	quiz_panel.done.connect(func(): exited.emit())
	quiz_panel.practise.connect(_practise)
	center.add_child(quiz_panel)
	menu_button = Button.new()
	menu_button.text = "Menu"
	menu_button.focus_mode = Control.FOCUS_NONE
	menu_button.custom_minimum_size = Vector2(120, 60) if PlayMode.touch else Vector2.ZERO
	menu_button.pressed.connect(func(): exited.emit())
	menu_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu_button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	margin.add_child(menu_button)
	background.add_child(margin)
	var questions: Array = notebook.review(_rng)
	if questions.is_empty():
		exited.emit()
		return
	quiz_panel.start(questions, "Words due today")


func _practise(entries: Array) -> void:
	quiz_panel.start(Vocabulary.make_quiz(_vocabulary, entries.size(), _rng, entries), "Practise again")


func _on_answer(entry: int, correct: bool) -> void:
	notebook.record(_vocabulary[entry]["word"], _vocabulary[entry]["story"], correct)
	notebook.save()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		exited.emit()
