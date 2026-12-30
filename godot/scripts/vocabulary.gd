extends RefCounted
## A story's word list: finding its words in what students read, making word
## quizzes from it, and the notebook that keeps the words a student has met
## across stories (saved on the device, in the browser on the web).
##
## A story's vocabulary is [{word, meaning}], e.g. {"word": "die Tafel",
## "meaning": "tabule"}. It works for any pair of languages.

## Short first words of an entry that can be left out when looking for it in
## a text, so "die Tafel" is found in "Das ist eine Tafel." Articles mostly.
const LEADING := ["der", "die", "das", "den", "dem", "des", "ein", "eine", "einen",
		"the", "a", "an", "to", "le", "la", "les", "un", "une", "el", "los", "las"]
## Articles a "der, die or das?" question can ask about.
const ARTICLES := ["der", "die", "das"]
const PUNCTUATION := ".,;:!?¡¿\"'„“”‚‘’«»()[]{}…–—-/*"


## The indices of the vocabulary entries that appear in `text`, as whole words.
static func found_in(text: String, vocabulary: Array) -> Array[int]:
	var found: Array[int] = []
	var plain := " %s " % _plain(text)
	for i in vocabulary.size():
		for key in _keys(vocabulary[i]["word"]):
			if plain.contains(" %s " % key):
				found.append(i)
				break
	return found


## Lowercase, punctuation turned into spaces, one space between words.
static func _plain(text: String) -> String:
	var out := text.to_lower()
	for c in PUNCTUATION:
		out = out.replace(c, " ")
	out = out.replace("\n", " ").replace("\t", " ")
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges()


## The forms of an entry to look for: the whole entry, and without its article.
static func _keys(word: String) -> Array[String]:
	var keys: Array[String] = []
	var plain := _plain(word)
	if plain == "":
		return keys
	keys.append(plain)
	var parts := plain.split(" ", false, 1)
	if parts.size() == 2 and LEADING.has(parts[0]):
		keys.append(parts[1])
	return keys


## Up to `count` questions about the vocabulary, as [{prompt, word, options,
## answer, entry}] where `answer` is the index of the right option. With
## `only`, it asks about those entries (indices); the wrong options still come
## from the whole list. Each entry is asked about once. Entries in `prefer`
## (indices) are asked before the others.
static func make_quiz(vocabulary: Array, count: int, rng: RandomNumberGenerator, only: Array = [], prefer: Array = []) -> Array:
	var all: Array = only.duplicate() if not only.is_empty() else range(vocabulary.size())
	all = all.filter(func(i): return i >= 0 and i < vocabulary.size() and _usable(vocabulary[i]))
	var first := all.filter(func(i): return prefer.has(i))
	var rest := all.filter(func(i): return not prefer.has(i))
	_shuffle(first, rng)
	_shuffle(rest, rng)
	var pool := first + rest
	var questions := []
	for i in pool:
		if questions.size() >= count:
			break
		var question := _question(vocabulary, i, rng)
		if not question.is_empty():
			questions.append(question)
	return questions


static func _usable(entry: Dictionary) -> bool:
	return str(entry.get("word", "")).strip_edges() != "" and str(entry.get("meaning", "")).strip_edges() != ""


## One question about entry `i`: what it means, how to say it, or (for a noun
## with der/die/das) its article. Kinds that can't get a wrong option are skipped.
static func _question(vocabulary: Array, i: int, rng: RandomNumberGenerator) -> Dictionary:
	var entry: Dictionary = vocabulary[i]
	var word: String = entry["word"].strip_edges()
	var meaning: String = entry["meaning"].strip_edges()
	var kinds := ["meaning", "word"]
	var parts := word.split(" ", false, 1)
	if parts.size() == 2 and ARTICLES.has(parts[0]):
		kinds.append("article")
	_shuffle(kinds, rng)
	for kind in kinds:
		var right: String
		var wrong := []
		var prompt: String
		match kind:
			"meaning":
				right = meaning
				wrong = _others(vocabulary, i, "meaning", right)
				prompt = "What does „%s“ mean?" % word
			"word":
				right = word
				wrong = _others(vocabulary, i, "word", right)
				prompt = "How do you say „%s“?" % meaning
			"article":
				right = parts[0]
				wrong = ARTICLES.filter(func(a): return a != right)
				prompt = "der, die or das: „… %s“?" % parts[1]
		if wrong.is_empty():
			continue
		var options: Array
		if kind == "article":
			# Always in the same order, like a student would say them.
			options = ARTICLES.duplicate()
		else:
			_shuffle(wrong, rng)
			options = [right] + wrong.slice(0, 3)
			_shuffle(options, rng)
		return {"prompt": prompt, "word": word, "meaning": meaning, "options": options,
				"answer": options.find(right), "entry": i, "kind": kind}
	return {}


## The other entries' values for `key`, without repeats or the right answer.
## Entries that would also be right are left out: the same word from another
## story, or another word with the same meaning.
static func _others(vocabulary: Array, i: int, key: String, right: String) -> Array:
	var out := []
	var asked := "word" if key == "meaning" else "meaning"
	var given: String = vocabulary[i][asked].strip_edges().to_lower()
	for j in vocabulary.size():
		if j == i or not _usable(vocabulary[j]):
			continue
		if vocabulary[j][asked].strip_edges().to_lower() == given:
			continue
		var value: String = vocabulary[j][key].strip_edges()
		if value.to_lower() != right.to_lower() and not out.has(value):
			out.append(value)
	return out


static func _shuffle(list: Array, rng: RandomNumberGenerator) -> void:
	for i in range(list.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap = list[i]
		list[i] = list[j]
		list[j] = swap


## The words a student has met, from every story they played, kept on the
## device. Each entry is {word, meaning, story, right, wrong, step, due}: right
## and wrong count quiz answers, so the notebook can show which words need
## practice. `due` is the day to review the word (see today()), and `step` is
## how many reviews in a row went well; each one makes the next wait longer.
class Notebook:
	extends RefCounted
	const PATH := "user://notebook.json"
	## Days until the next review, by step. A wrong answer goes back to step 0.
	const WAITS := [1, 3, 7, 14, 30, 60]
	## Words in one review, so a long break doesn't end in an endless quiz.
	const REVIEW_LENGTH := 10

	var path: String
	var entries: Array = []

	func _init(file_path := PATH) -> void:
		path = file_path
		load_file()

	func load_file() -> void:
		entries = []
		if FileAccess.file_exists(path):
			entries = Notebook.parse(FileAccess.get_file_as_string(path))

	## Today's date on this device, as a number of days.
	static func today() -> int:
		return floori(Time.get_unix_time_from_datetime_dict(Time.get_date_dict_from_system()) / 86400.0)

	## The words in notebook text, or [] when it isn't a notebook. Words from
	## before there were reviews have no `due` day, so they are due right away.
	static func parse(text: String) -> Array:
		var out := []
		var json := JSON.new()
		if json.parse(text) != OK or not json.data is Dictionary or not json.data.get("words") is Array:
			return out
		for entry in json.data["words"]:
			if entry is Dictionary and entry.get("word") != null and str(entry["word"]).strip_edges() != "":
				out.append({
					"word": str(entry["word"]).strip_edges(), "meaning": str(entry.get("meaning", "")),
					"story": str(entry.get("story", "")),
					"right": maxi(0, int(entry.get("right", 0))), "wrong": maxi(0, int(entry.get("wrong", 0))),
					"step": clampi(int(entry.get("step", 0)), 0, WAITS.size() - 1),
					# Never further off than the longest wait, in case a clock was wrong.
					"due": clampi(int(entry.get("due", 0)), 0, today() + WAITS[-1]),
				})
		return out

	## The notebook as text to keep or take to another device.
	func to_text() -> String:
		return JSON.stringify({"notebook": "Educore Stories", "words": entries}, "\t") + "\n"

	## Adds the words of an exported notebook to this one. Words already here
	## keep the higher quiz counts, and the review day of the notebook where
	## they were practised more. Returns how many words were new, or -1 if the
	## text isn't a notebook.
	func merge(text: String) -> int:
		var json := JSON.new()
		if json.parse(text) != OK or not json.data is Dictionary or not json.data.get("words") is Array:
			return -1
		var added := 0
		for entry in Notebook.parse(text):
			var i := find(entry["word"], entry["story"])
			if i < 0:
				entries.append(entry)
				added += 1
			else:
				if entry["right"] + entry["wrong"] > entries[i]["right"] + entries[i]["wrong"]:
					entries[i]["step"] = entry["step"]
					entries[i]["due"] = entry["due"]
				entries[i]["right"] = maxi(entries[i]["right"], entry["right"])
				entries[i]["wrong"] = maxi(entries[i]["wrong"], entry["wrong"])
				if entries[i]["meaning"] == "":
					entries[i]["meaning"] = entry["meaning"]
		return added

	func save() -> void:
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_string(to_text())

	func find(word: String, story: String) -> int:
		for i in entries.size():
			if entries[i]["word"] == word and entries[i]["story"] == story:
				return i
		return -1

	## Adds a word met in `story`, to review from the next day on. Returns true
	## if it's new to the notebook. A word already known from another story
	## keeps its review day.
	func add(word: String, meaning: String, story: String, day := today()) -> bool:
		var i := find(word, story)
		if i >= 0:
			entries[i]["meaning"] = meaning
			return false
		var entry := {"word": word, "meaning": meaning, "story": story, "right": 0, "wrong": 0,
				"step": 0, "due": day + WAITS[0]}
		for known in _copies(entry):
			entry["step"] = known["step"]
			entry["due"] = known["due"]
			break
		entries.append(entry)
		return true

	## Counts a quiz answer and picks the next review day. A right answer only
	## moves a word on when it was due: practising it five times in one day
	## isn't the same as still knowing it a week later.
	func record(word: String, story: String, correct: bool, day := today()) -> void:
		var i := find(word, story)
		if i < 0:
			return
		entries[i]["right" if correct else "wrong"] += 1
		var copies := _copies(entries[i])
		var step: int = entries[i]["step"]
		if not correct:
			step = 0
		elif copies.any(func(e): return e["due"] <= day):
			step = mini(step + 1, WAITS.size() - 1)
		else:
			return
		for entry in copies:
			entry["step"] = step
			entry["due"] = day + WAITS[step]

	## The entries for the same word with the same meaning, from any story.
	func _copies(entry: Dictionary) -> Array:
		return entries.filter(func(e): return e["word"] == entry["word"] and e["meaning"] == entry["meaning"])

	## The indices of the words to review, longest overdue first. A word met in
	## several stories is there once.
	func due(day := today()) -> Array[int]:
		var out: Array[int] = []
		var seen := {}
		for i in entries.size():
			var key := [entries[i]["word"], entries[i]["meaning"]]
			if entries[i]["due"] > day or seen.has(key) or entries[i]["meaning"].strip_edges() == "":
				continue
			seen[key] = true
			out.append(i)
		out.sort_custom(func(a, b): return [entries[a]["due"], a] < [entries[b]["due"], b])
		return out

	## A quiz over the words that are due, at most REVIEW_LENGTH of them.
	func review(rng: RandomNumberGenerator, day := today()) -> Array:
		var indices := due(day).slice(0, REVIEW_LENGTH)
		if indices.is_empty():
			return []
		return load("res://scripts/vocabulary.gd").make_quiz(as_vocabulary(), REVIEW_LENGTH, rng, indices)

	## The stories in the notebook, in the order their first word was added.
	func stories() -> Array:
		var out := []
		for entry in entries:
			if not out.has(entry["story"]):
				out.append(entry["story"])
		return out

	func in_story(story: String) -> Array:
		return entries.filter(func(e): return e["story"] == story)

	## The notebook as a vocabulary list, for a practice quiz over every word.
	func as_vocabulary() -> Array:
		return entries.map(func(e): return {"word": e["word"], "meaning": e["meaning"], "story": e["story"]})
