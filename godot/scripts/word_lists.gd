extends RefCounted
## Word lists kept apart from stories, so several stories can share one and a
## teacher fixes a word in one place. A list is a JSON file
## {"title": "...", "words": [{"word": "...", "meaning": "..."}]}; its id is
## the file name without ".json".
##
## Built-in lists ship with the game in res://wordlists/. Lists a teacher makes
## in the editor are kept on the device in user://wordlists/ (in the browser
## on the web) and can be changed there.
##
## A story names the lists it uses in "wordlists" and can add its own words in
## "vocabulary". words_for() puts them together.

const StoryData = preload("res://scripts/story.gd")

const BUILT_IN := "res://wordlists"
const OWN := "user://wordlists"

## Where lists are looked for; tests point OWN somewhere else.
static var folders := [BUILT_IN, OWN]


## Every list that can be found, as [{id, title, words, built_in}], sorted by
## title. A teacher's list with the same id as a built-in one is left out.
static func available() -> Array:
	var out := []
	var seen := {}
	for folder in folders:
		for file in _json_files(folder):
			var id: String = file.get_basename()
			if seen.has(id):
				continue
			var list := load_list(id)
			if not list.is_empty():
				seen[id] = true
				out.append(list)
	out.sort_custom(func(a, b): return a["title"].naturalnocasecmp_to(b["title"]) < 0)
	return out


## The list with this id, or {} if there is none.
static func load_list(id: String) -> Dictionary:
	if id == "":
		return {}
	for folder in folders:
		var path := "%s/%s.json" % [folder, id]
		if not FileAccess.file_exists(path):
			continue
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
			return {}
		var data: Dictionary = json.data
		var title = data.get("title")
		return {
			"id": id,
			"title": id if title == null or str(title).strip_edges() == "" else str(title).strip_edges(),
			"words": StoryData.vocabulary(data.get("words")),
			"built_in": folder != folders[-1],
		}
	return {}


## Saves a teacher's list on the device. Returns "" or an error message.
static func save_list(id: String, title: String, words: Array) -> String:
	var folder: String = folders[-1]
	DirAccess.make_dir_recursive_absolute(folder)
	var file := FileAccess.open("%s/%s.json" % [folder, id], FileAccess.WRITE)
	if file == null:
		return "Couldn't save the word list: %s" % error_string(FileAccess.get_open_error())
	var kept := StoryData.vocabulary(words)
	file.store_string(JSON.stringify({"title": title, "words": kept}, "\t") + "\n")
	return ""


## An id for a new list made from `title` that no list uses yet.
static func new_id(title: String) -> String:
	var base := StoryData.slug(title)
	if base == "":
		base = "words"
	var id := base
	var n := 2
	while not load_list(id).is_empty():
		id = "%s_%d" % [base, n]
		n += 1
	return id


## The story's words: those of its lists, in order, then its own. A word that
## comes twice is kept once, the first time.
static func words_for(story: Dictionary) -> Array:
	var out := []
	var seen := {}
	var sources := []
	for id in story.get("wordlists", []):
		sources.append(load_list(id).get("words", []))
	sources.append(story.get("vocabulary", []))
	for words in sources:
		for entry in words:
			var key: String = entry["word"].to_lower()
			if not seen.has(key):
				seen[key] = true
				out.append(entry)
	return out


## The ids of the story's lists that aren't on this device.
static func missing(story: Dictionary) -> Array:
	return story.get("wordlists", []).filter(func(id): return load_list(id).is_empty())


## A copy of the story that carries its lists' words itself, for a link that
## has to work on any device. Lists that can't be found are left named.
static func with_words_inside(story: Dictionary) -> Dictionary:
	var copy := story.duplicate(true)
	var gone := missing(story)
	copy["vocabulary"] = words_for(story)
	copy["wordlists"] = gone
	return copy


static func _json_files(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder):
		return out
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".json"):
			out.append(file)
	out.sort()
	return out
