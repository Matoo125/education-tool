extends PanelContainer
## The word notebook: the words met in this story, then the words kept from
## other stories, each with its meaning. Words answered wrong more often than
## right in quizzes are marked to practise.

signal closed
## The student wants a quiz over every word in the notebook.
signal practise

## Set by play mode on touch screens: bigger buttons.
var touch := false
var list: VBoxContainer
var scroll: ScrollContainer
var practise_button: Button
var close_button: Button


func _init() -> void:
	theme_type_variation = "Card"
	custom_minimum_size = Vector2(640, 0)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	var heading := Label.new()
	heading.text = "Your words"
	heading.theme_type_variation = "HeaderLabel"
	heading.add_theme_font_size_override("font_size", 30)
	box.add_child(heading)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(600, 420)
	box.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	practise_button = Button.new()
	practise_button.text = "Practise all words"
	practise_button.focus_mode = Control.FOCUS_NONE
	practise_button.pressed.connect(func(): practise.emit())
	row.add_child(practise_button)
	close_button = Button.new()
	close_button.text = "Close"
	close_button.theme_type_variation = "AccentButton"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.pressed.connect(func(): closed.emit())
	row.add_child(close_button)


## `met` is this story's words met so far ([{word, meaning}]); `others` is
## [{story, words}] for the other stories in the notebook.
func show_words(met: Array, others: Array, can_practise: bool) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	_section("IN THIS STORY")
	if met.is_empty():
		_note("No words yet. Talk to people and read what you find: new words land here.")
	for entry in met:
		_word(entry)
	for group in others:
		_section(str(group["story"]).to_upper())
		for entry in group["words"]:
			_word(entry)
	practise_button.visible = can_practise
	for button in [practise_button, close_button]:
		button.custom_minimum_size = Vector2(150, 64) if touch else Vector2.ZERO
	scroll.scroll_vertical = 0


func _section(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "SectionLabel"
	if list.get_child_count() > 0:
		var gap := Control.new()
		gap.custom_minimum_size.y = 8
		list.add_child(gap)
	list.add_child(label)


func _note(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "MutedLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = 560
	list.add_child(label)


func _word(entry: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var word := Label.new()
	word.text = entry["word"]
	word.custom_minimum_size.x = 260
	word.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	word.add_theme_font_size_override("font_size", 19)
	row.add_child(word)
	var meaning := Label.new()
	meaning.text = entry["meaning"]
	meaning.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meaning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meaning.theme_type_variation = "MutedLabel"
	meaning.add_theme_font_size_override("font_size", 18)
	row.add_child(meaning)
	if int(entry.get("wrong", 0)) > int(entry.get("right", 0)):
		var mark := Label.new()
		mark.text = "practise"
		mark.theme_type_variation = "WarningLabel"
		mark.tooltip_text = "You got this word wrong in a quiz more often than right."
		mark.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(mark)
	list.add_child(row)
