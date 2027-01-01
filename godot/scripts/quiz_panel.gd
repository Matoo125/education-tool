extends PanelContainer
## A short word quiz: one question at a time with four (or three) answers.
## After each answer it shows whether it was right, then moves on; at the end
## it shows the score and the words to practise again.
## Keys: 1–4 pick an answer, E / Enter / Space go on.

const UITheme = preload("res://scripts/ui_theme.gd")

signal answered(entry: int, correct: bool)
## The student is done with the quiz.
signal done
## The student wants another round with the words they got wrong.
signal practise(entries: Array)

## Set by play mode on touch screens: bigger buttons.
var touch := false
## Plays recorded words; set by whoever shows the quiz.
var speech
var questions: Array = []
var current := 0
var score := 0
var missed: Array = []
## Shown under the score when every answer was right.
var praise := "Every word is in your notebook. Press Words any time to look at them again."
var _answered := false

var heading: Label
var progress: Label
var prompt: Label
var grid: GridContainer
var feedback: Label
var buttons: HBoxContainer


func _init() -> void:
	theme_type_variation = "Card"
	custom_minimum_size = Vector2(640, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	heading = Label.new()
	heading.theme_type_variation = "HeaderLabel"
	heading.add_theme_font_size_override("font_size", 30)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(heading)
	progress = Label.new()
	progress.theme_type_variation = "MutedLabel"
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(progress)
	prompt = Label.new()
	prompt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prompt.custom_minimum_size.x = 600
	prompt.add_theme_font_size_override("font_size", 24)
	box.add_child(prompt)
	grid = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	feedback = Label.new()
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size.x = 600
	feedback.add_theme_font_size_override("font_size", 19)
	box.add_child(feedback)
	buttons = HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 10)
	box.add_child(buttons)


func start(quiz: Array, title := "Word quiz") -> void:
	questions = quiz
	heading.text = title
	current = 0
	score = 0
	missed = []
	_show_question()


func _show_question() -> void:
	_answered = false
	var q: Dictionary = questions[current]
	progress.text = "%d / %d" % [current + 1, questions.size()]
	progress.visible = true
	prompt.text = q["prompt"]
	grid.visible = true
	_clear(grid)
	var options: Array = q["options"]
	for n in options.size():
		var button := Button.new()
		button.text = "%d.  %s" % [n + 1, options[n]]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size = Vector2(295, 64 if touch else 52)
		button.add_theme_font_size_override("font_size", 19)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(pick.bind(n))
		grid.add_child(button)
	feedback.text = ""
	feedback.visible = false
	_set_buttons([])


## Answers the current question with option `n`.
func pick(n: int) -> void:
	if _answered or current >= questions.size():
		return
	var q: Dictionary = questions[current]
	if n < 0 or n >= q["options"].size():
		return
	_answered = true
	var correct: bool = n == q["answer"]
	if correct:
		score += 1
	elif not missed.has(q["entry"]):
		missed.append(q["entry"])
	for i in grid.get_child_count():
		var button: Button = grid.get_child(i)
		button.disabled = true
		if i == q["answer"]:
			_paint(button, UITheme.GOOD)
		elif i == n:
			_paint(button, UITheme.WARNING)
	feedback.visible = true
	if correct:
		feedback.theme_type_variation = "GoodLabel"
		feedback.text = "Right!  %s = %s" % [q["word"], q["meaning"]]
	else:
		feedback.theme_type_variation = "WarningLabel"
		feedback.text = "Not quite. The answer is „%s“.  %s = %s" % [q["options"][q["answer"]], q["word"], q["meaning"]]
	answered.emit(q["entry"], correct)
	var last := current == questions.size() - 1
	_set_buttons([["See your score" if last else "Next", next]])
	# Only now: before the answer, hearing the word could give it away.
	var listen: Button = speech.word_button(q["word"]) if speech else null
	if listen:
		listen.custom_minimum_size = buttons.get_child(0).custom_minimum_size
		buttons.add_child(listen)
		buttons.move_child(listen, 0)


func next() -> void:
	if not _answered:
		return
	current += 1
	if current < questions.size():
		_show_question()
	else:
		_show_score()


func _show_score() -> void:
	progress.visible = false
	grid.visible = false
	_clear(grid)
	var total := questions.size()
	if score == total:
		prompt.text = "All %d right. Excellent!" % total
	else:
		prompt.text = "You got %d of %d right." % [score, total]
	feedback.theme_type_variation = "MutedLabel"
	if missed.is_empty():
		feedback.text = praise
	else:
		var lines := ["Words to practise:"]
		for q in questions:
			if missed.has(q["entry"]):
				lines.append("%s = %s" % [q["word"], q["meaning"]])
		feedback.text = "\n".join(lines)
	feedback.visible = true
	var actions := []
	if not missed.is_empty():
		actions.append(["Practise these again", func(): practise.emit(missed.duplicate())])
	actions.append(["Done", func(): done.emit()])
	_set_buttons(actions)


func finished() -> bool:
	return current >= questions.size()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode >= KEY_1 and event.keycode <= KEY_4:
		pick(event.keycode - KEY_1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact") or event.is_action_pressed("jump"):
		if buttons.get_child_count() > 0:
			var first: Button = buttons.get_child(0)
			first.pressed.emit()
		get_viewport().set_input_as_handled()


## Buttons for the bottom row as [text, callable]; the first is the main one.
func _set_buttons(actions: Array) -> void:
	_clear(buttons)
	for i in actions.size():
		var button := Button.new()
		button.text = actions[i][0]
		button.focus_mode = Control.FOCUS_NONE
		if i == 0:
			button.theme_type_variation = "AccentButton"
		if touch:
			button.custom_minimum_size = Vector2(150, 64)
		button.pressed.connect(actions[i][1])
		buttons.add_child(button)


func _paint(button: Button, color: Color) -> void:
	var style := UITheme.box(color.lightened(0.75), 8, color)
	style.set_border_width_all(2)
	button.add_theme_stylebox_override("disabled", style)
	button.add_theme_color_override("font_disabled_color", color.darkened(0.3))


func _clear(container: Control) -> void:
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
