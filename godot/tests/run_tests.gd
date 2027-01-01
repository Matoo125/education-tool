extends SceneTree
## Runs the story engine's tests without a window:
##
##   godot --headless --path godot -s res://tests/run_tests.gd
##
## Exits with status 1 if any check fails.

const StoryData = preload("res://scripts/story.gd")
const StoryState = preload("res://scripts/story_state.gd")
const Builder = preload("res://scripts/world_builder.gd")
const Controls = preload("res://scripts/controls.gd")
const PlayMode = preload("res://scripts/play_mode.gd")
const StoryEditor = preload("res://scripts/editor_mode.gd")
const Vocabulary = preload("res://scripts/vocabulary.gd")
const ReviewMode = preload("res://scripts/review_mode.gd")
const WordLists = preload("res://scripts/word_lists.gd")
const Speech = preload("res://scripts/speech.gd")

const SAMPLE := "res://stories/water_cycle.json"
## Play mode keeps its word notebook here during tests, not in the real one.
const TEST_NOTEBOOK := "user://test_notebook.json"
## Word lists "made on this device" go here during tests.
const TEST_LISTS := "user://test_wordlists"

var checks := 0
var failures := 0
var current := ""


func _initialize() -> void:
	Controls.ensure_actions()
	PlayMode.notebook_path = TEST_NOTEBOOK
	DirAccess.remove_absolute(TEST_NOTEBOOK)
	WordLists.folders = [WordLists.BUILT_IN, TEST_LISTS]
	_clear_test_lists()
	_run.call_deferred()


func _run() -> void:
	for test in [
		"test_sample_is_ready_to_play",
		"test_every_story_in_the_library_is_ready_to_play",
		"test_blank_story_explains_what_is_missing",
		"test_normalized_fills_defaults",
		"test_save_and_load_round_trip",
		"test_story_links_round_trip",
		"test_parse_reports_bad_files",
		"test_walkthrough_reaches_the_ending",
		"test_conditions_hide_choices",
		"test_problems_catch_broken_links",
		"test_doors_lead_back_to_the_door_you_came_through",
		"test_new_ids_are_unique",
		"test_every_place_builds",
		"test_water_and_weather_build",
		"test_school_props_build",
		"test_animals_build",
		"test_vocabulary_is_normalized",
		"test_words_are_found_in_text",
		"test_quiz_questions",
		"test_notebook_keeps_words",
		"test_shared_word_lists",
		"test_notebook_export_and_import",
		"test_words_come_back_when_due",
		"test_words_shared_by_stories_are_reviewed_once",
		"test_quiz_has_one_right_answer",
	]:
		current = test
		call(test)
	current = "test_play_mode_talk_pick_up_and_travel"
	await test_play_mode_talk_pick_up_and_travel()
	current = "test_play_mode_touch"
	await test_play_mode_touch()
	current = "test_music_loops_and_mutes"
	await test_music_loops_and_mutes()
	current = "test_rivers_block_and_bridges_cross"
	await test_rivers_block_and_bridges_cross()
	current = "test_animals_wander_and_react"
	await test_animals_wander_and_react()
	current = "test_jumping"
	await test_jumping()
	current = "test_space_still_talks_and_confirms"
	await test_space_still_talks_and_confirms()
	current = "test_sitting_on_benches"
	await test_sitting_on_benches()
	current = "test_play_mode_words_and_quiz"
	await test_play_mode_words_and_quiz()
	current = "test_review_from_the_menu_and_notebook"
	await test_review_from_the_menu_and_notebook()
	current = "test_listening_to_lines_and_words"
	await test_listening_to_lines_and_words()
	current = "test_editor_vocabulary_table"
	await test_editor_vocabulary_table()
	current = "test_play_mode_with_a_shared_list"
	await test_play_mode_with_a_shared_list()
	current = "test_editor_shared_word_lists"
	await test_editor_shared_word_lists()
	current = "test_editor_places_moves_and_deletes"
	await test_editor_places_moves_and_deletes()
	current = "test_editor_undo_and_redo"
	await test_editor_undo_and_redo()
	DirAccess.remove_absolute(TEST_NOTEBOOK)
	_clear_test_lists()
	print("%d checks, %d failed" % [checks, failures])
	quit(1 if failures > 0 else 0)


func check(condition: bool, what: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL %s: %s" % [current, what])


func sample() -> Dictionary:
	return StoryData.load_file(SAMPLE)["story"]


func test_sample_is_ready_to_play() -> void:
	var result := StoryData.load_file(SAMPLE)
	check(not result.has("error"), "sample loads: %s" % result.get("error", ""))
	check(StoryData.problems(result["story"]).is_empty(), "sample has no problems: %s" % [StoryData.problems(result["story"])])


func test_every_story_in_the_library_is_ready_to_play() -> void:
	var library := StoryData.library()
	var paths := library.map(func(entry): return entry["path"])
	check(SAMPLE in paths, "the library lists the sample")
	check(library.size() >= 4, "the library lists the other stories: %s" % [paths])
	for entry in library:
		var story: Dictionary = StoryData.load_file(entry["path"])["story"]
		check(entry["title"] == story["title"], "%s is listed by its title" % entry["path"])
		var found := StoryData.problems(story)
		check(found.is_empty(), "%s has no problems: %s" % [entry["path"], found])
		for place in story["places"]:
			var node := Builder.build_place(story, place["id"])
			check(node != null, "%s: %s builds" % [entry["path"], place["id"]])
			node.free()


func test_blank_story_explains_what_is_missing() -> void:
	var problems := StoryData.problems(StoryData.blank())
	check(problems.has("No choice ends the story yet."), "blank story says it has no ending")


func test_normalized_fills_defaults() -> void:
	var story := StoryData.normalized({"places": [{"id": "a", "props": [{"kind": "spaceship"}]}],
			"characters": [{"id": "x", "lines": [{"text": "hi", "choices": [{"text": "bye", "next": 3.0}]}, {}]}]})
	check(story["start_place"] == "a", "start place defaults to the first place")
	check(story["places"][0]["props"][0]["kind"] == "crate", "unknown prop kinds become crates")
	var colours := StoryData.normalized({"places": [{"id": "a", "sky": "", "props": [
			{"kind": "tree", "color": ""}, {"kind": "tree", "color": "#123456"}, {"kind": "tree", "color": "greenish"}]}],
			"items": [{"id": "i", "color": ""}]})
	var props: Array = colours["places"][0]["props"]
	check(props[0]["color"] == StoryData.PROP_COLORS["tree"], "an empty colour becomes the default")
	check(props[1]["color"] == "#123456", "a valid colour stays")
	check(props[2]["color"] == StoryData.PROP_COLORS["tree"], "an invalid colour becomes the default")
	check(colours["items"][0]["color"] == "#f2c14e", "an item with an empty colour gets the default")
	check(colours["places"][0]["sky"] == "#8ec5ff", "a missing sky colour gets the default")
	var lines: Array = story["characters"][0]["lines"]
	check(lines[0]["opens"] and not lines[1]["opens"], "only the first line opens by default")
	check(typeof(lines[0]["choices"][0]["next"]) == TYPE_INT, "next becomes an int")
	check(lines[0]["choices"][0]["gives"] == "", "missing choice fields become empty")


func test_save_and_load_round_trip() -> void:
	var story := sample()
	var file := "user://round_trip_test.json"
	check(StoryData.save_file(story, file) == "", "saves")
	var loaded: Dictionary = StoryData.load_file(file)["story"]
	check(JSON.stringify(loaded) == JSON.stringify(story), "loads back the same story")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	check(StoryData.load_file("user://missing.json").has("error"), "missing files report an error")


func test_story_links_round_trip() -> void:
	var story := sample()
	var code := StoryData.to_code(story)
	check(code.length() < JSON.stringify(story).length() / 2, "a link code is much shorter than the story (%d chars)" % code.length())
	var url_safe := true
	for ch in code:
		if not (ch.is_valid_identifier() or ch.is_valid_int() or ch == "-"):
			url_safe = false
	check(url_safe, "a link code only uses URL-safe characters")
	var result := StoryData.from_code(code)
	check(result.has("story") and JSON.stringify(result["story"]) == JSON.stringify(story), "a link code gives back the same story")
	check(StoryData.from_code(code.substr(0, code.length() / 2)).has("error"), "a cut-off link reports an error")
	check(StoryData.from_code("not a story!").has("error"), "a broken link reports an error")
	check(StoryData.from_code("").has("error"), "an empty link reports an error")


func test_parse_reports_bad_files() -> void:
	check(StoryData.parse("{\"title\": \"x\"}").has("story"), "parses a minimal story")
	check(StoryData.parse("{oops", "a.json")["error"].begins_with("a.json isn't valid JSON"), "names the file with bad JSON")
	check(StoryData.parse("[1, 2]", "b.json").has("error"), "a JSON list isn't a story")


func _talk(state, story: Dictionary, who: String, picks: Array) -> int:
	var character := StoryData.find(story, "characters", who)
	var line: int = state.opening_line(character)
	for pick in picks:
		if line < 0:
			return line
		var options: Array = state.choices(character, line)
		line = state.choose(character, line, options[pick]["index"])
	return line


func test_walkthrough_reaches_the_ending() -> void:
	var story := sample()
	var state = StoryState.new(story)
	var mayor := StoryData.find(story, "characters", "mayor")
	var omar := StoryData.find(story, "characters", "librarian")
	check(state.opening_line(mayor) == 0, "the mayor starts with the problem")
	check(_talk(state, story, "mayor", [0]) == -1, "agreeing ends the first talk")
	check(state.has("quest"), "agreeing sets the quest fact")
	check(state.opening_line(omar) == 0, "Omar points at the notebook first")
	state.pick_up("notebook")
	check(state.inventory == ["notebook"] and state.collected.has("notebook"), "the notebook is in the backpack")
	check(state.opening_line(omar) == 1, "with the notebook, Omar asks a question")
	check(_talk(state, story, "librarian", [1]) == 3, "a wrong answer gets a hint")
	check(_talk(state, story, "librarian", [0, 0]) == -1, "the right answer finishes the lesson")
	check(state.has("learned_cycle"), "the lesson sets learned_cycle")
	check(state.opening_line(omar) == 4, "afterwards Omar sends the student back")
	check(state.opening_line(mayor) == 2, "the mayor asks for the answer")
	_talk(state, story, "mayor", [0, 0, 0])
	check(state.ending.begins_with("The village built rain barrels"), "explaining the cycle ends the story")


func test_conditions_hide_choices() -> void:
	var story := StoryData.normalized({"places": [{"id": "p"}], "items": [{"id": "key", "name": "Key"}],
			"characters": [{"id": "guard", "place": "p", "lines": [{"text": "Halt!", "choices": [
				{"text": "Open up", "requires": "key", "takes": "key", "sets": "opened"},
				{"text": "Please?", "unless": "key"},
			]}]}]})
	var state = StoryState.new(story)
	var guard := StoryData.find(story, "characters", "guard")
	check(state.choices(guard, 0).map(func(c): return c["text"]) == ["Please?"], "without the key only begging is offered")
	state.pick_up("key")
	check(state.choices(guard, 0).map(func(c): return c["text"]) == ["Open up"], "with the key only opening is offered")
	state.choose(guard, 0, 0)
	check(not state.has("key") and state.has("opened"), "the guard takes the key and the door opens")


func test_problems_catch_broken_links() -> void:
	var story := sample()
	story["places"][0]["doors"][0]["to"] = "nowhere"
	story["characters"][0]["lines"][0]["choices"][0]["next"] = 99
	story["characters"][0]["lines"][0]["choices"][0]["gives"] = "unicorn"
	var problems := "\n".join(StoryData.problems(story))
	check(problems.contains("doesn't lead anywhere"), "broken doors are reported")
	check(problems.contains("line 100, which doesn't exist"), "missing lines are reported")
	check(problems.contains("\"unicorn\" isn't an item"), "unknown items are reported")


func test_doors_lead_back_to_the_door_you_came_through() -> void:
	var story := sample()
	var state = StoryState.new(story)
	state.travel("library")
	check(state.place == "library", "travel changes place")
	check(is_zero_approx(state.pos[0]) and is_equal_approx(state.pos[1], 5.0), "students arrive inside the library door: %s" % [state.pos])
	state.travel("village")
	check(is_equal_approx(state.pos[0], 11.0) and is_equal_approx(state.pos[1], -2.8), "and in front of the library outside: %s" % [state.pos])


func test_new_ids_are_unique() -> void:
	var story := sample()
	check(StoryData.new_id(story, "characters", "Mayor!") == "mayor_2", "taken ids get a number")
	check(StoryData.new_id(story, "items", "Shiny Key") == "shiny_key", "names become ids")
	check(StoryData.slug("  ") == "thing", "empty names still give an id")


func test_every_place_builds() -> void:
	var story := sample()
	for place in story["places"]:
		var node := Builder.build_place(story, place["id"], {}, true)
		var entities: Dictionary = node.get_meta("entities")
		check(entities.keys().filter(func(k): return k.begins_with("prop:")).size() == place["props"].size(), "%s builds every prop" % place["name"])
		node.free()
	var village := Builder.build_place(story, "village")
	var kinds: Array = village.get_meta("interactables").map(func(e): return e["kind"])
	check(kinds.count("character") == 2 and kinds.count("door") == 1, "the village has two people and a door")
	check(kinds.count("seat") == 1, "the village bench can be sat on")
	check(not village.get_meta("entities").has("start"), "the start marker only shows while editing")
	village.free()
	var library := Builder.build_place(story, "library", {"notebook": true})
	check(not library.get_meta("entities").has("item:notebook"), "collected items stay gone")
	library.free()


func test_water_and_weather_build() -> void:
	var story := StoryData.normalized({"places": [{"id": "a", "weather": "hail"}, {"id": "b", "weather": "rain"}]})
	check(story["places"][0]["weather"] == "clear", "unknown weather becomes clear")
	check(story["places"][1]["weather"] == "rain", "rain stays rain")
	for weather in StoryData.WEATHERS:
		story["places"][0]["weather"] = weather
		story["places"][0]["props"] = []
		for kind in ["pond", "river", "bridge", "fountain"]:
			story["places"][0]["props"].append({"kind": kind, "pos": [0, 0], "rot": 0, "color": StoryData.PROP_COLORS[kind]})
		var node := Builder.build_place(story, "a")
		var rain := node.get_children().filter(func(n): return n is CPUParticles3D)
		check(rain.size() == (1 if weather == "rain" else 0), "%s weather has %s rain" % [weather, "" if weather == "rain" else "no"])
		var clouds := node.get_children().filter(func(n): return n.get_script() == Builder.Drifter)
		check(clouds.size() == Builder.WEATHER[weather]["clouds"], "%s weather has %d clouds" % [weather, clouds.size()])
		node.free()
	story["places"][0]["indoor"] = true
	var room := Builder.build_place(story, "a")
	check(room.get_children().filter(func(n): return n.get_script() == Builder.Drifter).is_empty(), "rooms have no clouds")
	room.free()


func test_school_props_build() -> void:
	var props := []
	for kind in ["desk", "chair", "blackboard", "locker"]:
		check(StoryData.PROP_KINDS.has(kind), "%s is a prop kind" % kind)
		props.append({"kind": kind, "pos": [props.size() * 3, 0], "rot": 0, "color": StoryData.PROP_COLORS[kind]})
	var story := StoryData.normalized({"places": [{"id": "a", "indoor": true, "props": props}]})
	check(story["places"][0]["props"][0]["kind"] == "desk", "school props stay what they are")
	var room := Builder.build_place(story, "a")
	var entities: Dictionary = room.get_meta("entities")
	for i in props.size():
		var body: Node = entities["prop:%d" % i]
		var shapes := body.get_children().filter(func(n): return n is CollisionShape3D)
		check(not shapes.is_empty(), "the %s is solid" % props[i]["kind"])
	var seats: Array = room.get_meta("interactables").filter(func(e): return e["kind"] == "seat")
	check(seats.size() == 1 and seats[0]["id"] == 1, "chairs can be sat on, desks can't")
	room.free()


## Walks right for two seconds from x = -4 across a river running along z at
## x = 0, and returns where the student ends up.
func _walk_across(props: Array) -> Vector3:
	var story := StoryData.normalized({"places": [{"id": "a", "size": 30, "props": props}],
			"start_place": "a", "start_pos": [-4, 0]})
	var play = PlayMode.new()
	play.setup(story)
	root.add_child(play)
	await _frames(3)
	play._close_card()
	Input.action_press("move_right")
	for i in 120:
		await physics_frame
	Input.action_release("move_right")
	var at: Vector3 = play.player.global_position
	play.queue_free()
	await _frames(2)
	return at


func test_rivers_block_and_bridges_cross() -> void:
	var river := {"kind": "river", "pos": [0, 0], "rot": 0}
	var blocked := await _walk_across([river])
	check(blocked.x < -1.5, "a river stops the student (x = %.2f)" % blocked.x)
	var crossed := await _walk_across([river, {"kind": "bridge", "pos": [0, 0], "rot": 0}])
	check(crossed.x > 3.0, "a bridge takes the student across (x = %.2f)" % crossed.x)
	check(absf(crossed.z) < 0.5, "the bridge's rails keep the student on it (z = %.2f)" % crossed.z)


func test_animals_build() -> void:
	var props := []
	for kind in StoryData.ANIMALS:
		props.append({"kind": kind, "pos": [0, 0]})
	var story := StoryData.normalized({"places": [{"id": "a", "props": props}],
			"characters": [{"id": "hoot", "name": "Hoot", "place": "a", "look": "owl"},
				{"id": "x", "name": "X", "place": "a", "look": "dragon"}]})
	check(story["characters"][0]["look"] == "owl", "characters can look like an animal")
	check(story["characters"][1]["look"] == "person", "unknown looks become people")
	var editing := Builder.build_place(story, "a", {}, true)
	var entities: Dictionary = editing.get_meta("entities")
	var animals := 0
	for i in props.size():
		var animal = entities["prop:%d" % i].get_node_or_null("Animal")
		if animal and animal.kind == props[i]["kind"] and not animal.wander:
			animals += 1
	check(animals == StoryData.ANIMALS.size(), "every animal builds and stands still in the editor")
	var hoot = entities["character:hoot"]
	check(hoot.has_method("face") and "talking" in hoot and hoot.get_node_or_null("Body/Head") != null, "a talking owl can be talked to like a person")
	editing.free()
	var playing := Builder.build_place(story, "a")
	var dog = playing.get_meta("entities")["prop:0"].get_node("Animal")
	check(dog.wander, "animals wander while playing")
	check(not playing.get_meta("entities")["character:hoot"].wander, "talking animals stay put")
	playing.free()


## Builds a place with one animal, optionally with a stand-in student, and
## runs physics for `seconds`. Returns how far it ended up from `from`.
func _animal_run(kind: String, student_at, seconds: float, from := Vector3.ZERO) -> float:
	var story := StoryData.normalized({"places": [{"id": "a", "size": 30, "props": [{"kind": kind, "pos": [0, 0]}]}]})
	var place := Builder.build_place(story, "a")
	root.add_child(place)
	var student: Node3D
	if student_at != null:
		student = Node3D.new()
		student.add_to_group("student")
		place.add_child(student)
		student.global_position = student_at
	var animal = place.get_meta("entities")["prop:0"].get_node("Animal")
	var furthest := 0.0
	for i in int(seconds * 60):
		await physics_frame
		furthest = maxf(furthest, animal.global_position.distance_to(Vector3.ZERO))
	var distance: float = animal.global_position.distance_to(from)
	place.queue_free()
	await _frames(1)
	check(furthest <= 3.5 * 1.5 + 0.1, "%s stays near home (went %.1f m)" % [kind, furthest])
	return distance


func test_animals_wander_and_react() -> void:
	var wandered := await _animal_run("sheep", null, 8.0)
	check(wandered > 0.3, "a sheep wanders off its spot (%.1f m)" % wandered)
	var student := Vector3(1.0, 0, 0)
	var fled := await _animal_run("chicken", student, 2.0, student)
	check(fled > 2.0, "a chicken runs from a student who comes close (%.1f m away)" % fled)
	var far := Vector3(5.0, 0, 0)
	var dog_gap := await _animal_run("dog", far, 4.0, far)
	check(dog_gap < 2.0, "a dog comes over to the student (%.1f m away)" % dog_gap)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func test_play_mode_talk_pick_up_and_travel() -> void:
	var play = PlayMode.new()
	play.setup(sample())
	root.add_child(play)
	await _frames(3)
	check(play.overlay.visible, "the intro card shows first")
	play._close_card()
	var mayor: Dictionary = play.place_node.get_meta("interactables").filter(func(e): return e["id"] is String and e["id"] == "mayor")[0]
	play._activate(mayor)
	check(play.dialogue.visible and play.busy, "talking opens the dialogue")
	play.dialogue.pick(0)
	play.dialogue.pick(0)
	await _frames(2)
	check(not play.dialogue.visible and play.state.has("quest"), "picking a choice ends the talk and sets the fact")

	var door: Dictionary = play.place_node.get_meta("interactables").filter(func(e): return e["kind"] == "door")[0]
	play._activate(door)
	await create_timer(0.8).timeout
	check(play.state.place == "library", "the door leads into the library")
	check(not play.busy, "play resumes after the door")
	var notebook: Dictionary = play.place_node.get_meta("interactables").filter(func(e): return e["kind"] == "item")[0]
	play._activate(notebook)
	check(play.state.inventory.has("notebook"), "picking up adds to the backpack")
	check(play.overlay.visible, "the item's description is shown")
	play._close_card()
	await _frames(2)
	play.queue_free()
	await _frames(1)


## Touches go through the root viewport like real ones, so the HUD gets first pick.
func _touch(index: int, at: Vector2, pressed := true) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = at
	event.pressed = pressed
	root.push_input(event, true)


func _drag(index: int, from: Vector2, to: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = to
	event.relative = to - from
	root.push_input(event, true)


func _walk_input() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back")


func test_music_loops_and_mutes() -> void:
	for song in PlayMode.MUSIC:
		var quiet := PlayMode.without_drums(song)
		check(ResourceLoader.exists(song) and ResourceLoader.exists(quiet), "%s is there, with and without drums" % song)
		check(is_equal_approx(load(song).get_length(), load(quiet).get_length()), "both versions of %s are as long" % song)
	var play = PlayMode.new()
	play.setup(sample())
	root.add_child(play)
	await _frames(2)
	check(play.music_button.visible, "the music is there")
	check(play.music.playing and play.music.stream.loop, "music plays and loops")
	var first: String = play.song
	check(play.music.stream.resource_path == first, "it starts with drums")
	play.music_button.pressed.emit()
	check(play.music.playing and play.music.stream.loop, "music still plays and loops without drums")
	check(play.music.stream.resource_path == PlayMode.without_drums(first), "the button takes the drums out")
	play.music_button.pressed.emit()
	check(not play.music.playing, "the button then turns the music off")
	play.queue_free()
	await _frames(2)
	play = PlayMode.new()
	play.setup(sample())
	root.add_child(play)
	await _frames(2)
	check(not play.music.playing, "it stays off in the next story")
	check(play.song != first, "the next story has another song")
	play.music_button.pressed.emit()
	check(play.music.playing and play.music.stream.resource_path == play.song, "the button turns it back on, with drums")
	play.queue_free()
	await _frames(2)


func test_play_mode_touch() -> void:
	var play = PlayMode.new()
	play.setup(sample())
	root.add_child(play)
	await _frames(3)
	play._close_card()
	await _frames(1)
	check(not play.stick.visible, "no joystick before the screen is touched")

	var stick_at: Vector2 = play.stick.get_global_rect().get_center()
	_touch(0, stick_at)
	check(play.touch and play.stick.visible, "the first touch shows the joystick")
	var start: Vector3 = play.player.global_position
	var yaw: float = play.rig.yaw
	_drag(0, stick_at, stick_at + Vector2(0, -100))
	check(_walk_input().y < -0.9, "pushing the stick up holds move_forward: %s" % _walk_input())
	await create_timer(0.4).timeout
	var moved: Vector3 = play.player.global_position - start
	var forward := Vector3.FORWARD.rotated(Vector3.UP, play.rig.yaw)
	check(moved.dot(forward) > 0.5, "the stick walks the student forward: %s" % moved)
	check(play.rig.yaw == yaw, "the stick doesn't turn the camera")
	_touch(0, stick_at + Vector2(0, -100), false)
	check(_walk_input() == Vector2.ZERO, "letting go of the stick stops the student")

	var spot: Vector2 = root.get_visible_rect().size * Vector2(0.5, 0.4)
	_touch(0, spot)
	_drag(0, spot, spot + Vector2(120, 0))
	check(play.rig.yaw < yaw - 0.5, "a one-finger drag turns the camera")
	var distance: float = play.rig.distance
	_touch(1, spot + Vector2(200, 0))
	_drag(1, spot + Vector2(200, 0), spot + Vector2(400, 0))
	check(play.rig.distance < distance, "spreading two fingers zooms in")
	_touch(1, spot + Vector2(400, 0), false)
	_touch(0, spot + Vector2(120, 0), false)

	yaw = play.rig.yaw
	var exit_at: Vector2 = play.exit_button.get_global_rect().get_center()
	_touch(0, exit_at)
	_drag(0, exit_at, spot)
	_touch(0, spot, false)
	check(play.rig.yaw == yaw, "a drag that starts on a button doesn't turn the camera")

	check(play.jump_button.visible, "the Jump button shows with the joystick")
	var jump_at: Vector2 = play.jump_button.get_global_rect().get_center()
	_touch(1, jump_at)
	_touch(1, jump_at, false)
	var top: float = await _hold("", 15, play.player)
	check(top > 0.5, "tapping Jump jumps (%.2f)" % top)
	check(play.rig.yaw == yaw, "tapping Jump doesn't turn the camera")
	await _physics(40)

	var mayor: Dictionary = play.place_node.get_meta("interactables").filter(func(e): return e["id"] is String and e["id"] == "mayor")[0]
	play._activate(mayor)
	await _frames(2)
	check(play.dialogue.typing(), "the mayor starts talking")
	check(not play.jump_button.visible, "the Jump button hides while talking")
	var box_at: Vector2 = play.dialogue.get_global_rect().get_center()
	_touch(0, box_at)
	_touch(0, box_at, false)
	check(not play.dialogue.typing() and play.dialogue.options.get_child_count() > 0, "tapping the box finishes the line")
	check(play.rig.yaw == yaw, "tapping the box doesn't turn the camera")
	await _frames(2)
	var choice_at: Vector2 = play.dialogue.options.get_child(0).get_global_rect().get_center()
	_touch(0, choice_at)
	_touch(0, choice_at, false)
	await _frames(1)
	check(not play.dialogue.visible and play.state.has("quest"), "tapping a choice picks it")
	play.queue_free()
	PlayMode.touch = false
	await _frames(1)


func test_editor_places_moves_and_deletes() -> void:
	var editor = StoryEditor.new()
	root.add_child(editor)
	editor.load_story(sample(), SAMPLE)
	await _frames(2)
	var props_before: int = editor._place()["props"].size()
	editor._set_tool("prop:tree")
	editor._click(Vector2(2.2, 3.1), false)
	check(editor._place()["props"].size() == props_before + 1, "the tree tool adds a tree")
	check(editor._place()["props"][-1]["pos"] == [2.0, 3.0], "placing snaps to the half-metre grid")
	check(editor.tool == "select", "the tool goes back to Select")
	check(editor.selected["kind"] == "prop", "the new tree is selected")
	await _frames(2)
	check(editor.inspector.get_child_count() > 0, "the inspector shows the tree")

	editor._click(Vector2(-2.0, -0.5), false)
	check(editor.selected == {"kind": "character", "id": "mayor"}, "clicking the mayor selects her")
	editor._drag_to(Vector2(-4.0, 1.0))
	check(StoryData.find(editor.story, "characters", "mayor")["pos"] == [-4.0, 1.0], "dragging moves her")
	await _frames(2)
	check(editor.inspector.get_child_count() > 10, "the inspector shows her dialogue")

	editor._select("prop", editor._place()["props"].size() - 1)
	editor._delete_selected()
	check(editor._place()["props"].size() == props_before, "Delete removes the tree")
	for kind in ["story", "place"]:
		editor._select(kind, editor.place_id if kind == "place" else "")
		await _frames(1)
		check(editor.inspector.get_child_count() > 0, "the %s inspector builds" % kind)
	editor._go_to("item", "notebook")
	await _frames(1)
	check(editor.place_id == "library", "selecting an item shows its place")
	check(editor.dirty, "edits mark the story unsaved")
	editor.queue_free()
	await _frames(1)


func _ctrl_key(keycode: Key, shift := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.ctrl_pressed = true
	event.shift_pressed = shift
	event.pressed = true
	return event


func test_editor_undo_and_redo() -> void:
	var editor = StoryEditor.new()
	root.add_child(editor)
	editor.load_story(sample(), SAMPLE)
	await _frames(2)
	check(editor.undo_button.disabled and editor.redo_button.disabled, "a fresh story has nothing to undo or redo")

	var props_before: int = editor._place()["props"].size()
	editor._set_tool("prop:tree")
	editor._click(Vector2(2.0, 3.0), false)
	check(not editor.undo_button.disabled, "adding a tree can be undone")
	editor.undo()
	check(editor._place()["props"].size() == props_before, "Undo removes the tree")
	check(editor.selected == {"kind": "place", "id": "village"}, "the missing tree's selection falls back to the place")
	check(editor.undo_button.disabled and not editor.redo_button.disabled, "then only Redo is possible")
	editor.redo()
	check(editor._place()["props"].size() == props_before + 1, "Redo brings the tree back")
	check(editor.dirty, "undo and redo mark the story unsaved")

	editor._click(Vector2(-2.0, -0.5), false)
	var mayor_pos: Array = StoryData.find(editor.story, "characters", "mayor")["pos"].duplicate()
	for x in [-3.0, -4.0, -5.0]:
		editor._drag_to(Vector2(x, 1.0))
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	editor._on_view_input(release)
	var steps: int = editor._undo.size()
	editor.undo()
	check(StoryData.find(editor.story, "characters", "mayor")["pos"] == mayor_pos, "one Undo puts back a whole drag")
	check(editor.selected == {"kind": "character", "id": "mayor"}, "the mayor stays selected")
	check(editor._undo.size() == steps - 1, "a drag is one step")

	editor._select("story", "")
	await _frames(2)
	var title_before: String = editor.story["title"]
	var title_edit: LineEdit = editor.inspector.find_children("*", "LineEdit", true, false)[0]
	steps = editor._undo.size()
	for text in ["R", "Ra", "Rain"]:
		title_edit.text_changed.emit(text)
	check(editor.story["title"] == "Rain" and editor._undo.size() == steps + 1, "typing a title is one step")
	check(editor._redo.is_empty(), "a new edit clears Redo")
	title_edit.grab_focus()
	editor._shortcut_input(_ctrl_key(KEY_Z))
	check(editor.story["title"] == "Rain", "Ctrl+Z is left to a focused text field")
	title_edit.release_focus()
	editor._shortcut_input(_ctrl_key(KEY_Z))
	check(editor.story["title"] == title_before, "Ctrl+Z undoes the whole title at once")
	editor._shortcut_input(_ctrl_key(KEY_Z, true))
	check(editor.story["title"] == "Rain", "Ctrl+Shift+Z redoes it")
	editor._shortcut_input(_ctrl_key(KEY_Z))
	editor._shortcut_input(_ctrl_key(KEY_Y))
	check(editor.story["title"] == "Rain", "so does Ctrl+Y")

	editor._go_to("item", "notebook")
	editor._add_place()
	check(editor._place()["name"] == "New place", "adding a place shows it")
	editor.undo()
	check(editor.place_id == editor.story["start_place"], "undoing the place goes back to the start place")
	await _frames(2)
	check(editor.outline.get_child_count() > 0 and editor.inspector.get_child_count() > 0, "the outline and inspector rebuild")

	editor.load_story(sample(), SAMPLE)
	check(editor._undo.is_empty() and editor._redo.is_empty(), "loading a story clears the history")
	check(editor.undo_button.disabled and editor.redo_button.disabled, "and disables Undo and Redo")
	editor.queue_free()
	await _frames(1)


## Starts play mode in a place made of `props`, with the intro card closed.
func _play_in(props: Array, start: Array):
	var story := StoryData.normalized({"places": [{"id": "a", "size": 30, "props": props}],
			"start_place": "a", "start_pos": start})
	var play = PlayMode.new()
	play.setup(story)
	root.add_child(play)
	await _frames(3)
	play._close_card()
	await _physics(10)
	return play


func _physics(n: int) -> void:
	for i in n:
		await physics_frame


## Presses and releases a key, going through the viewport like a real one.
func _key(keycode: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.pressed = pressed
		root.push_input(event)


## Holds a move action (or none) for `n` physics frames and returns the
## highest the student got.
func _hold(action: String, n: int, player) -> float:
	var top := -INF
	if action != "":
		Input.action_press(action)
	for i in n:
		await physics_frame
		top = maxf(top, player.global_position.y)
	if action != "":
		Input.action_release(action)
	return top


func test_jumping() -> void:
	var play = await _play_in([{"kind": "crate", "pos": [0, -1.5], "rot": 0}], [0, 0.4])
	var player = play.player
	check(player.is_on_floor(), "the student starts on the floor")
	_key(KEY_SPACE)
	await _physics(5)
	check(player.visual.airborne, "the actor knows the student is in the air")
	var top: float = await _hold("", 60, player)
	check(top > 0.85 and top < 1.3, "Space jumps about a metre (%.2f)" % top)
	check(player.is_on_floor() and player.global_position.y < 0.1, "the student lands again (y = %.2f)" % player.global_position.y)

	_key(KEY_SPACE)
	var stood_on := -1.0
	Input.action_press("move_forward")
	for i in 40:
		await physics_frame
		if player.is_on_floor() and player.global_position.y > stood_on:
			stood_on = player.global_position.y
	Input.action_release("move_forward")
	check(absf(stood_on - 0.9) < 0.1, "a jump gets onto a crate (stood at y = %.2f)" % stood_on)
	play.queue_free()
	await _frames(2)

	play = await _play_in([{"kind": "river", "pos": [0, 0], "rot": 0}], [-2.2, 0])
	var splashes := [0]
	play.player.splashed.connect(func(): splashes[0] += 1)
	_key(KEY_SPACE)
	await _hold("move_right", 60, play.player)
	check(splashes[0] > 0 and play.player.global_position.x < -1.5, "jumping onto a river puts the student back on the bank (x = %.2f)" % play.player.global_position.x)
	play.queue_free()
	await _frames(2)


func test_space_still_talks_and_confirms() -> void:
	var play = PlayMode.new()
	play.setup(sample())
	root.add_child(play)
	await _frames(3)
	check(play.overlay.visible, "the intro card shows")
	_key(KEY_SPACE)
	await _frames(1)
	check(not play.overlay.visible, "Space still presses the card's button")
	var top: float = await _hold("", 20, play.player)
	check(top < 0.1, "closing the card with Space doesn't jump (%.2f)" % top)

	var mayor: Dictionary = play.place_node.get_meta("interactables").filter(func(e): return e["id"] is String and e["id"] == "mayor")[0]
	play._activate(mayor)
	await _frames(2)
	check(play.dialogue.typing(), "the mayor starts talking")
	_key(KEY_SPACE)
	check(not play.dialogue.typing(), "Space finishes the line")
	top = await _hold("", 30, play.player)
	check(top < 0.1, "the student doesn't jump while talking (%.2f)" % top)
	play.player.jump()
	await _physics(5)
	check(play.player.global_position.y < 0.1, "jump() does nothing while frozen")
	play._end_talk()
	await _frames(1)
	play.queue_free()
	await _frames(2)


func test_sitting_on_benches() -> void:
	# The bench turned 90 degrees faces +x; the other two stand side by side facing +z.
	var props := [{"kind": "bench", "pos": [2, 0], "rot": 90}, {"kind": "bench", "pos": [-2, 0], "rot": 0},
			{"kind": "bench", "pos": [0, 0], "rot": 0}]
	var play = await _play_in(props, [3.2, 0])
	var player = play.player
	await _frames(2)
	check(play.focus.get("kind") == "seat" and play.focus["id"] == 0, "the turned bench is in reach")
	check(play.prompt.visible and play.prompt.text.ends_with("Sit on the bench"), "the prompt offers a seat: %s" % play.prompt.text)
	_key(KEY_E)
	check(player.seat == play.focus["node"], "E sits down")
	var at: Vector3 = player.global_position
	check(at.distance_to(Vector3(2.14, 0.55, 0)) < 0.05, "the student is on the seat: %s" % at)
	check(play.prompt.text.ends_with("Stand up"), "the prompt offers standing up")
	await create_timer(0.6).timeout
	check(absf(angle_difference(player.visual.rotation.y, PI / 2.0)) < 0.1, "the student faces the way the bench does (%.2f)" % player.visual.rotation.y)
	check(player.visual.get_node("Legs").visible, "the legs show while sitting")
	await _physics(10)
	check(player.global_position.distance_to(at) < 0.01, "sitting stays put")

	await _hold("move_back", 2, player)
	check(player.seat == null and not player.visual.sitting, "moving stands the student up")
	check(not player.visual.get_node("Legs").visible, "the legs hide again")
	check(player.global_position.x > 2.8 and player.global_position.y < 0.3, "standing up puts the student in front of the bench: %s" % player.global_position)
	await _frames(2)
	check(play.prompt.text.ends_with("Sit on the bench"), "the prompt offers the seat again")

	_key(KEY_E)
	check(player.seat != null, "E sits down again")
	_key(KEY_E)
	check(player.seat == null, "and E stands up")
	_key(KEY_E)
	_key(KEY_SPACE)
	var top: float = await _hold("", 20, player)
	check(player.seat == null and top < 0.2, "Space stands up instead of jumping (%.2f)" % top)

	player.global_position = Vector3(0, 0.05, 1.2)
	await _physics(5)
	await _frames(2)
	check(play.focus.get("id") == 2, "of two benches side by side, the nearer one is in reach")
	_key(KEY_E)
	check(player.global_position.distance_to(Vector3(0, 0.55, 0.14)) < 0.05, "and that is the one sat on: %s" % player.global_position)
	play.queue_free()
	await _frames(2)


# Vocabulary ------------------------------------------------------------------

const WORDS := [
	{"word": "die Tafel", "meaning": "tabule"},
	{"word": "der Stuhl", "meaning": "židle"},
	{"word": "das Heft", "meaning": "sešit"},
	{"word": "Guten Morgen", "meaning": "dobré ráno"},
	{"word": "lesen", "meaning": "číst"},
]


func test_vocabulary_is_normalized() -> void:
	var s := StoryData.normalized({"vocabulary": [
		{"word": " die Tafel ", "meaning": "tabule "},
		{"word": "", "meaning": "nothing"},
		{"meaning": "no word"},
		{"word": "lesen"},
		"not a dict",
	]})
	check(s["vocabulary"] == [{"word": "die Tafel", "meaning": "tabule"}, {"word": "lesen", "meaning": ""}],
			"entries are trimmed, wordless ones dropped, missing meanings empty")
	check(StoryData.normalized({})["vocabulary"] == [], "a story without vocabulary gets an empty list")
	check(StoryData.normalized({"vocabulary": "oops"})["vocabulary"] == [], "a broken vocabulary becomes empty")


func test_words_are_found_in_text() -> void:
	check(Vocabulary.found_in("Das ist eine Tafel.", WORDS) == [0], "a noun is found without its article")
	check(Vocabulary.found_in("Guten Morgen, Lena! Setz dich auf den Stuhl.", WORDS) == [1, 3],
			"several words and phrases are found, case and punctuation ignored")
	check(Vocabulary.found_in("Ich lese gern. Hefte!", WORDS).is_empty(), "only whole words count")
	check(Vocabulary.found_in("„Lesen“ macht Spaß", WORDS) == [4], "German quotes don't hide a word")
	check(Vocabulary.found_in("Hallo", []).is_empty(), "an empty list finds nothing")


func test_quiz_questions() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var quiz := Vocabulary.make_quiz(WORDS, 4, rng)
	check(quiz.size() == 4, "the quiz has as many questions as asked")
	var asked := {}
	var all_ok := true
	for q in quiz:
		asked[q["entry"]] = true
		var options: Array = q["options"]
		all_ok = all_ok and q["answer"] >= 0 and q["answer"] < options.size()
		all_ok = all_ok and options.size() >= 3 and options.size() <= 4
		var unique := {}
		for o in options:
			unique[o] = true
		all_ok = all_ok and unique.size() == options.size()
		var entry: Dictionary = WORDS[q["entry"]]
		match q["kind"]:
			"meaning":
				all_ok = all_ok and options[q["answer"]] == entry["meaning"]
			"word":
				all_ok = all_ok and options[q["answer"]] == entry["word"]
			"article":
				all_ok = all_ok and options == ["der", "die", "das"] and entry["word"].begins_with(options[q["answer"]] + " ")
	check(all_ok, "every question has distinct options and points at the right one")
	check(asked.size() == 4, "no word is asked twice")
	check(Vocabulary.make_quiz(WORDS, 10, rng).size() == WORDS.size(), "a quiz can't be longer than the list")
	var again := Vocabulary.make_quiz(WORDS, 10, rng, [2, 4])
	check(again.size() == 2 and again.all(func(q): return q["entry"] in [2, 4]), "a practice round asks only the missed words")
	var kinds := {}
	for i in 30:
		for q in Vocabulary.make_quiz(WORDS, 10, rng):
			kinds[q["kind"]] = true
	check(kinds.has("meaning") and kinds.has("word") and kinds.has("article"), "all three kinds of question come up")
	check(Vocabulary.make_quiz([WORDS[0]], 5, rng).all(func(q): return q["kind"] == "article"),
			"with one word, only a der/die/das question is possible")
	check(Vocabulary.make_quiz([{"word": "lesen", "meaning": "číst"}], 5, rng).is_empty(), "one plain word makes no quiz")


func test_notebook_keeps_words() -> void:
	var path := "user://test_notebook_unit.json"
	DirAccess.remove_absolute(path)
	var book = Vocabulary.Notebook.new(path)
	check(book.entries.is_empty(), "a new notebook is empty")
	check(book.add("die Tafel", "tabule", "Kurs 1"), "a new word is added")
	check(not book.add("die Tafel", "tabule", "Kurs 1"), "the same word in the same story isn't added twice")
	book.add("die Tafel", "tabule", "Schultag")
	book.add("lesen", "číst", "Kurs 1")
	book.record("lesen", "Kurs 1", false)
	book.record("lesen", "Kurs 1", false)
	book.record("lesen", "Kurs 1", true)
	book.save()
	var again = Vocabulary.Notebook.new(path)
	check(again.entries.size() == 3, "the words are saved and loaded")
	check(again.stories() == ["Kurs 1", "Schultag"], "stories are listed in the order they were met")
	var lesen: Dictionary = again.entries[again.find("lesen", "Kurs 1")]
	check(lesen["right"] == 1 and lesen["wrong"] == 2, "quiz answers are counted")
	check(again.in_story("Kurs 1").size() == 2, "words can be listed per story")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("not json")
	file = null
	check(Vocabulary.Notebook.new(path).entries.is_empty(), "a broken notebook file starts over instead of failing")
	DirAccess.remove_absolute(path)


func test_play_mode_words_and_quiz() -> void:
	DirAccess.remove_absolute(TEST_NOTEBOOK)
	var story := StoryData.normalized({
		"title": "Wörter",
		"places": [{"id": "a", "size": 20}],
		"start_place": "a", "start_pos": [0, 0],
		"characters": [{"id": "lena", "name": "Lena", "place": "a", "pos": [2, 0], "lines": [
			{"text": "Guten Morgen! Das ist die Tafel.", "opens": true, "choices": [
				{"text": "Und das ist ein Stuhl.", "next": -1, "ending": "Fertig!"},
			]},
		]}],
		"items": [{"id": "heft", "name": "Heft", "description": "Ein Heft zum Lesen.", "place": "a", "pos": [-2, 0]}],
		"vocabulary": WORDS,
	})
	var play = PlayMode.new()
	play.setup(story)
	root.add_child(play)
	await _frames(3)
	play._close_card()
	check(play.words_button.visible and play.words_button.text.ends_with("0"), "the Words button shows, with no words yet")
	var heft: Dictionary = play.place_node.get_meta("interactables").filter(func(e): return e["kind"] == "item")[0]
	play._activate(heft)
	check(play.met == [2, 4], "reading an item's name and description meets its words")
	play._close_card()
	_key(KEY_V)
	await _frames(1)
	check(play.sheet.visible and play.notebook_panel.visible and play.busy, "V opens the notebook")
	_key(KEY_V)
	await _frames(1)
	check(not play.sheet.visible and not play.busy, "V closes it again")

	var lena: Dictionary = play.place_node.get_meta("interactables").filter(func(e): return e["kind"] == "character")[0]
	play._activate(lena)
	check(play.met.has(0) and play.met.has(3) and play.met.has(1), "a line and its choices meet their words")
	check(play.words_button.text.ends_with("5"), "the button counts the words met")
	check(Vocabulary.Notebook.new(TEST_NOTEBOOK).entries.size() == 5, "met words are saved to the notebook right away")
	play.dialogue.pick(0)
	play.dialogue.pick(0)
	await _frames(2)
	check(play.state.ending != "" and play.overlay.visible, "the story ends")
	var first: Button = play.card_box.get_child(2).get_child(0)
	check(first.text == "Word quiz", "the ending offers a word quiz first")
	first.pressed.emit()
	check(play.quiz_panel.visible and not play.overlay.visible, "the quiz replaces the ending card")
	var quiz = play.quiz_panel
	var total: int = quiz.questions.size()
	check(total == WORDS.size(), "the quiz asks about the story's words")
	# Answer the first question wrong and the rest right.
	for n in total:
		var q: Dictionary = quiz.questions[quiz.current]
		quiz.pick((q["answer"] + 1) % q["options"].size() if n == 0 else q["answer"])
		quiz.next()
	check(quiz.finished() and quiz.score == total - 1 and quiz.missed.size() == 1, "the score counts right answers")
	var book = Vocabulary.Notebook.new(TEST_NOTEBOOK)
	var wrong_word: String = quiz.questions[0]["word"]
	check(book.entries[book.find(wrong_word, "Wörter")]["wrong"] == 1, "a wrong answer is kept in the notebook")
	var practise: Button = quiz.buttons.get_child(0)
	check(practise.text.begins_with("Practise"), "missed words can be practised")
	practise.pressed.emit()
	check(quiz.questions.size() == 1 and quiz.questions[0]["word"] == wrong_word, "practice asks only the missed word")
	quiz.pick(quiz.questions[0]["answer"])
	quiz.next()
	var done: Button = quiz.buttons.get_child(0)
	check(done.text == "Done", "with nothing missed, only Done is left")
	done.pressed.emit()
	check(not play.sheet.visible and play.overlay.visible, "after the quiz the ending card comes back")
	play.queue_free()
	await _frames(1)

	var plain = PlayMode.new()
	plain.setup(no_words_story())
	root.add_child(plain)
	await _frames(3)
	check(plain.words_button.visible, "the notebook stays reachable in a story without vocabulary once it has words")
	plain.queue_free()
	await _frames(1)
	DirAccess.remove_absolute(TEST_NOTEBOOK)
	var empty = PlayMode.new()
	empty.setup(no_words_story())
	root.add_child(empty)
	await _frames(3)
	check(not empty.words_button.visible, "with no vocabulary and an empty notebook, there's no Words button")
	empty.queue_free()
	await _frames(1)


func test_editor_vocabulary_table() -> void:
	var editor = StoryEditor.new()
	root.add_child(editor)
	editor.load_story(no_words_story(), SAMPLE)
	editor._select("story", "")
	await _frames(2)
	var add: Button = _find_button(editor.inspector, "+ Add word")
	check(add != null, "the story inspector has a word list")
	add.pressed.emit()
	await _frames(2)
	check(editor.story["vocabulary"] == [{"word": "", "meaning": ""}], "Add word adds an empty row")
	var edits: Array = editor.inspector.find_children("*", "LineEdit", true, false).filter(func(e): return e.placeholder_text == "die Tafel")
	check(edits.size() == 1, "the row has a word field")
	edits[0].text = "die Tafel"
	edits[0].text_changed.emit("die Tafel")
	check(editor.story["vocabulary"][0]["word"] == "die Tafel" and editor.dirty, "typing a word changes the story")
	editor.undo()
	check(editor.story["vocabulary"][0]["word"] == "", "undo takes the word back")
	await _frames(2)
	var remove: Button = _find_button(editor.inspector, "x")
	remove.pressed.emit()
	await _frames(2)
	check(editor.story["vocabulary"].is_empty(), "x removes the row")
	check(StoryData.normalized(editor.story.duplicate(true))["vocabulary"].is_empty(), "an empty row isn't saved")
	editor.queue_free()
	await _frames(1)


func no_words_story() -> Dictionary:
	var s := sample()
	s.erase("vocabulary")
	return s


func _find_button(container: Node, text: String) -> Button:
	for button in container.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	return null


func _clear_test_lists() -> void:
	if not DirAccess.dir_exists_absolute(TEST_LISTS):
		return
	for file in DirAccess.get_files_at(TEST_LISTS):
		DirAccess.remove_absolute(TEST_LISTS.path_join(file))


func test_shared_word_lists() -> void:
	_clear_test_lists()
	var lists := WordLists.available()
	var kurs: Array = lists.filter(func(l): return l["id"] == "deutsch_kurs_01")
	check(kurs.size() == 1 and kurs[0]["built_in"] and kurs[0]["words"].size() >= 10, "built-in lists are found")
	check(WordLists.load_list("nowhere").is_empty(), "a list that doesn't exist is {}")
	for entry in StoryData.library():
		var story := StoryData.normalized(StoryData.load_file(entry["path"])["story"])
		check(WordLists.missing(story).is_empty(), "%s's word lists all exist" % entry["title"])

	check(WordLists.save_list("farben", "Farben", [{"word": "rot", "meaning": "červená"}, {"word": " blau ", "meaning": "modrá"}, {"word": ""}]) == "",
			"a teacher's list is saved on the device")
	var farben := WordLists.load_list("farben")
	check(farben["title"] == "Farben" and not farben["built_in"] and farben["words"].size() == 2, "and loads back, cleaned up")
	check(WordLists.available().any(func(l): return l["id"] == "farben"), "it's listed with the built-in ones")
	check(WordLists.new_id("Farben") == "farben_2", "a new list never takes an id in use")

	var story := StoryData.normalized({"wordlists": ["farben", "farben", "", "nowhere"],
			"vocabulary": [{"word": "Blau", "meaning": "x"}, {"word": "grün", "meaning": "zelená"}]})
	check(story["wordlists"] == ["farben", "nowhere"], "list ids are kept once, empty ones dropped")
	check(WordLists.words_for(story).map(func(e): return e["word"]) == ["rot", "blau", "grün"],
			"a story's words are its lists' words then its own, each once")
	check(WordLists.missing(story) == ["nowhere"], "lists that aren't on the device are reported")
	var inside := WordLists.with_words_inside(story)
	check(inside["vocabulary"].size() == 3 and inside["wordlists"] == ["nowhere"], "a link copy carries the list words itself")
	var code := StoryData.to_code(inside)
	check(WordLists.words_for(StoryData.normalized(StoryData.from_code(code)["story"])).size() == 3,
			"so the words survive a link without the list")
	_clear_test_lists()


func test_notebook_export_and_import() -> void:
	var a_path := "user://test_notebook_a.json"
	var b_path := "user://test_notebook_b.json"
	for path in [a_path, b_path]:
		DirAccess.remove_absolute(path)
	var home = Vocabulary.Notebook.new(a_path)
	home.add("die Tafel", "tabule", "Kurs 1")
	home.add("lesen", "číst", "Kurs 3")
	home.record("lesen", "Kurs 3", false)
	var school = Vocabulary.Notebook.new(b_path)
	school.add("lesen", "číst", "Kurs 3")
	school.record("lesen", "Kurs 3", true)
	school.record("lesen", "Kurs 3", true)
	school.add("der Stuhl", "židle", "Schultag")
	check(school.merge(home.to_text()) == 1, "importing adds only the new words")
	var lesen: Dictionary = school.entries[school.find("lesen", "Kurs 3")]
	check(lesen["right"] == 2 and lesen["wrong"] == 1, "words already there keep the higher counts")
	check(school.entries.size() == 3, "nothing is lost or doubled")
	check(school.merge(home.to_text()) == 0, "importing the same file again adds nothing")
	check(school.merge("{\"story\": 1}") == -1 and school.merge("nonsense") == -1, "a file that isn't a notebook is refused")
	for path in [a_path, b_path]:
		DirAccess.remove_absolute(path)

	DirAccess.remove_absolute(TEST_NOTEBOOK)
	var play = PlayMode.new()
	play.setup(sample())
	root.add_child(play)
	await process_frame
	play._close_card()
	play._import_notebook(home.to_text())
	check(play.notebook.entries.size() == 2 and play.notebook_panel.visible, "play mode imports a notebook and shows it")
	check(play.notebook_panel.status.text.begins_with("Added 2"), "and says how many words came in")
	check(Vocabulary.Notebook.new(TEST_NOTEBOOK).entries.size() == 2, "the imported words are saved")
	play._import_notebook("not a notebook")
	check(play.notebook_panel.status.theme_type_variation == "WarningLabel", "a wrong file gets a warning")
	check(not play.notebook_panel.export_button.disabled, "with words, the notebook can be exported")
	play.queue_free()
	await process_frame
	DirAccess.remove_absolute(TEST_NOTEBOOK)


func test_words_come_back_when_due() -> void:
	var book = Vocabulary.Notebook.new("user://test_notebook_none.json")
	book.add("lesen", "číst", "Kurs 1", 100)
	check(book.due(100).is_empty() and book.due(101) == [0], "a new word is due the next day")
	book.record("lesen", "Kurs 1", true, 100)
	check(book.due(101) == [0], "practising before a word is due doesn't put it off")
	var day := 101
	for wait in [3, 7, 14, 30, 60, 60]:
		book.record("lesen", "Kurs 1", true, day)
		check(book.due(day + wait - 1).is_empty() and book.due(day + wait) == [0], "a known word waits %d days" % wait)
		day += wait
	book.record("lesen", "Kurs 1", false, day)
	check(book.entries[0]["step"] == 0 and book.due(day + 1) == [0], "a wrong answer brings it back the next day")

	var old := Vocabulary.Notebook.parse("{\"words\": [{\"word\": \"lesen\", \"meaning\": \"číst\", \"story\": \"Kurs 1\"}]}")
	check(old[0]["due"] <= Vocabulary.Notebook.today(), "words from an older notebook are due right away")

	var other = Vocabulary.Notebook.new("user://test_notebook_none.json")
	other.merge(book.to_text())
	check(other.entries[0]["step"] == 0 and other.entries[0]["due"] == book.entries[0]["due"], "the review day is exported and imported")
	other.record("lesen", "Kurs 1", true, day + 1)
	book.merge(other.to_text())
	check(book.entries[0]["due"] == day + 4, "importing keeps the review day of the notebook practised more")

	var many = Vocabulary.Notebook.new("user://test_notebook_none.json")
	for n in 15:
		many.add("Wort %d" % n, "slovo %d" % n, "Kurs 1", 100 - n)
	var quiz: Array = many.review(RandomNumberGenerator.new(), 200)
	check(quiz.size() == 10 and quiz.all(func(q): return q["entry"] >= 5), "a review is short and starts with the longest overdue")


func test_words_shared_by_stories_are_reviewed_once() -> void:
	var book = Vocabulary.Notebook.new("user://test_notebook_none.json")
	book.add("der Hund", "pes", "Kurs 1", 100)
	book.add("der Hund", "pes", "Tiere", 100)
	book.add("die Tafel", "", "Tiere", 100)
	check(book.due(101) == [0], "the same word is due once, and words without a meaning never")
	book.record("der Hund", "Kurs 1", true, 101)
	check(book.due(103).is_empty(), "reviewing it counts for every story")
	book.add("der Hund", "pes", "Kurs 2", 102)
	check(book.due(103).is_empty(), "meeting a known word again keeps its review day")


func test_quiz_has_one_right_answer() -> void:
	var rng := RandomNumberGenerator.new()
	var list := [{"word": "Hallo", "meaning": "ahoj"}, {"word": "Servus", "meaning": "ahoj"},
			{"word": "lesen", "meaning": "číst"}, {"word": "Lesen", "meaning": "čtení"}]
	for n in 40:
		for q in Vocabulary.make_quiz(list, 4, rng):
			if q["kind"] == "word" and q["meaning"] == "ahoj":
				check(not (q["options"].has("Hallo") and q["options"].has("Servus")), "words with the same meaning aren't offered together")
			elif q["kind"] == "meaning" and q["word"].to_lower() == "lesen":
				check(not (q["options"].has("číst") and q["options"].has("čtení")), "two meanings of a word aren't offered together")


func test_review_from_the_menu_and_notebook() -> void:
	DirAccess.remove_absolute(TEST_NOTEBOOK)
	check(ReviewMode.due_count() == 0, "with no words, nothing is due")
	var today: int = Vocabulary.Notebook.today()
	var book = Vocabulary.Notebook.new(TEST_NOTEBOOK)
	book.add("lesen", "číst", "Kurs 1", today - 5)
	book.add("malen", "malovat", "Kurs 2", today - 5)
	book.add("singen", "zpívat", "Kurs 2", today)
	book.save()
	check(ReviewMode.due_count() == 2, "the menu counts the words due today")

	var review = ReviewMode.new()
	var left := [false]
	review.exited.connect(func(): left[0] = true)
	root.add_child(review)
	await _frames(2)
	var quiz = review.quiz_panel
	check(quiz.questions.size() == 2, "the review asks the words that are due")
	quiz.pick((quiz.questions[0]["answer"] + 1) % quiz.questions[0]["options"].size())
	quiz.next()
	quiz.pick(quiz.questions[1]["answer"])
	quiz.next()
	check(ReviewMode.due_count() == 0, "the answers are saved, and nothing is due any more")
	quiz.buttons.get_child(0).pressed.emit()
	check(quiz.questions.size() == 1 and not quiz.finished(), "missed words can be practised again")
	_key(KEY_ESCAPE)
	await _frames(1)
	check(left[0], "Escape leaves the review")
	left[0] = false
	review.menu_button.pressed.emit()
	check(left[0], "and so does the Menu button")
	review.queue_free()

	book = Vocabulary.Notebook.new(TEST_NOTEBOOK)
	book.entries[0]["due"] = today
	book.save()
	var play = PlayMode.new()
	play.setup(no_words_story())
	root.add_child(play)
	await _frames(3)
	play._close_card()
	play._open_notebook()
	check(play.notebook_panel.review_button.is_visible_in_tree() and play.notebook_panel.due_label.text.begins_with("1 word is"),
			"the notebook says how many words are due")
	play.notebook_panel.review_button.pressed.emit()
	check(play.quiz_panel.visible and play.quiz_panel.questions.size() == 1, "and starts the review")
	play.quiz_panel.pick(play.quiz_panel.questions[0]["answer"])
	play._open_notebook()
	check(not play.notebook_panel.review_button.is_visible_in_tree(), "once nothing is due, the button goes away")
	play.queue_free()
	await _frames(1)
	DirAccess.remove_absolute(TEST_NOTEBOOK)


func test_play_mode_with_a_shared_list() -> void:
	DirAccess.remove_absolute(TEST_NOTEBOOK)
	WordLists.save_list("schule_test", "Schule", [{"word": "die Tafel", "meaning": "tabule"},
			{"word": "der Stuhl", "meaning": "židle"}, {"word": "das Heft", "meaning": "sešit"}])
	var story := StoryData.normalized({"title": "Liste", "places": [{"id": "a"}], "start_place": "a",
			"wordlists": ["schule_test"], "vocabulary": [{"word": "lesen", "meaning": "číst"}]})
	var play = PlayMode.new()
	play.setup(story)
	root.add_child(play)
	await process_frame
	play._close_card()
	check(play.words.size() == 4, "play mode uses the list's words and the story's own")
	play._meet("Hier ist ein Heft zum Lesen.")
	check(play.met.size() == 2, "words from a shared list are collected like the story's own")
	var questions := Vocabulary.make_quiz(play.words, 2, RandomNumberGenerator.new(), [], play.met)
	check(questions.all(func(q): return q["entry"] in play.met), "the quiz asks the words met in the story first")
	play.queue_free()
	await process_frame
	DirAccess.remove_absolute(TEST_NOTEBOOK)
	_clear_test_lists()


func test_editor_shared_word_lists() -> void:
	_clear_test_lists()
	var editor = StoryEditor.new()
	root.add_child(editor)
	editor.load_story(StoryData.load_file("res://stories/kurs_01.json")["story"], "res://stories/kurs_01.json")
	editor._select("story", "")
	await _frames(2)
	var boxes: Array = editor.inspector.find_children("*", "CheckBox", true, false)
	var kurs1: Array = boxes.filter(func(b): return b.text.begins_with("Deutsch Kurs 1"))
	check(kurs1.size() == 1 and kurs1[0].button_pressed, "the story's list is ticked")
	var kurs2: CheckBox = boxes.filter(func(b): return b.text.begins_with("Deutsch Kurs 2"))[0]
	check(not kurs2.button_pressed, "other lists aren't")
	kurs2.button_pressed = true
	check(editor.story["wordlists"] == ["deutsch_kurs_01", "deutsch_kurs_02"], "ticking a list adds it to the story")
	editor.undo()
	check(editor.story["wordlists"] == ["deutsch_kurs_01"], "undo takes it out again")
	await _frames(2)

	_find_button(editor.inspector, "+ Add word").pressed.emit()
	await _frames(2)
	var word: LineEdit = editor.inspector.find_children("*", "LineEdit", true, false).filter(func(e): return e.placeholder_text == "die Tafel")[0]
	word.text_changed.emit("die Lampe")
	await _frames(2)
	var name_field: LineEdit = editor.inspector.find_children("*", "LineEdit", true, false).filter(func(e): return e.placeholder_text == "Name for a shared list")[0]
	name_field.text = "Licht"
	_find_button(editor.inspector, "Save as shared list").pressed.emit()
	await _frames(2)
	check(editor.story["wordlists"] == ["deutsch_kurs_01", "licht"] and editor.story["vocabulary"].is_empty(),
			"Save as shared list moves the story's words into a new list it uses")
	check(WordLists.load_list("licht")["words"] == [{"word": "die Lampe", "meaning": ""}], "the new list is saved on the device")

	_find_button(editor.inspector, "Edit").pressed.emit()
	await _frames(2)
	var meaning: LineEdit = editor.inspector.find_children("*", "LineEdit", true, false).filter(func(e): return e.text == "" and e.placeholder_text == "tabule")[0]
	meaning.text_changed.emit("lampa")
	check(WordLists.load_list("licht")["words"][0]["meaning"] == "lampa", "editing a list saves it for every story")
	check(_find_button(editor.inspector, "Done") != null, "the list being edited can be closed")
	editor.queue_free()
	await _frames(1)
	_clear_test_lists()


func test_listening_to_lines_and_words() -> void:
	var story: Dictionary = StoryData.load_file("res://stories/kurs_01.json")["story"]
	var lena: Dictionary = story["characters"][0]
	var wav := AudioStreamWAV.new()
	wav.data = PackedByteArray()
	wav.data.resize(44100)
	Speech.index = {"Words\nder Tisch": "word.mp3", "Lena\nmissing": "missing.mp3"}
	for entry in lena["lines"]:
		Speech.index["Lena\n" + entry["text"]] = "line.mp3"
	Speech.cache = {"line.mp3": wav, "word.mp3": wav}
	var play = PlayMode.new()
	play.setup(story)
	root.add_child(play)
	await process_frame
	play._close_card()
	var node = play.place_node.get_meta("entities")["character:" + lena["id"]]
	play._talk({"kind": "character", "id": lena["id"], "node": node})
	check(play.dialogue.listen_button.visible, "a recorded line has a Listen button")
	check(not play.speech.player.playing, "nothing is said until the student asks")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_L
	key.pressed = true
	play._unhandled_input(key)
	check(play.speech.player.playing, "L says the line")
	check(play.music.volume_db == PlayMode.QUIET_MUSIC_DB, "the music turns down")
	play._end_talk()
	check(not play.speech.player.playing, "ending the talk stops the voice")
	check(play.music.volume_db == PlayMode.MUSIC_VOLUME_DB, "the music comes back")
	var paul: Dictionary = story["characters"][1]
	node = play.place_node.get_meta("entities")["character:" + paul["id"]]
	play._talk({"kind": "character", "id": paul["id"], "node": node})
	check(not play.dialogue.listen_button.visible, "a line without a recording has no button")
	play._end_talk()
	var word_button: Button = play.speech.word_button("der Tisch")
	check(word_button != null, "a recorded word has a button")
	word_button.free()
	check(play.speech.word_button("die Tafel") == null, "another word has none")
	var failed := [0]
	play.speech.failed.connect(func(): failed[0] += 1)
	play.speech.say("Lena", "missing")
	check(failed[0] == 1 and not play.speech.player.playing, "a lost recording is reported")
	play._quiz_vocabulary = [{"word": "der Tisch", "meaning": "stůl"}]
	play.quiz_panel.start([{"prompt": "?", "word": "der Tisch", "meaning": "stůl", "options": ["a", "b"], "answer": 0, "entry": 0}])
	check(play.quiz_panel.buttons.get_child_count() == 0, "the quiz doesn't offer the word before the answer")
	play.quiz_panel.pick(1)
	check(play.quiz_panel.buttons.get_child_count() == 2, "after the answer it can be heard")
	play.queue_free()
	await process_frame
	Speech.index = null
	Speech.cache = {}
