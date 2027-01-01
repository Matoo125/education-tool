# Educore Stories (Godot)

A storytelling engine for teachers, built on Godot 4.7. Teachers make a story
out of places, people, items and conversations in a simple editor; students
play it in 3D: they walk around, talk to people, pick things up and go through
doors until one of their choices ends the story.

This is an early version of moving Educore to Godot. It doesn't use the C++
engine.

## Running it

Open this folder in Godot 4.7 and press F5, or:

```sh
godot --path godot                                   # menu
godot --path godot -- --play res://stories/water_cycle.json
godot --path godot -- --edit res://stories/water_cycle.json
```

The menu can play or edit the sample story ("Where Does the Water Go?"),
create a new story, or open a story file. Every other story in `stories/` is
listed beside it under "More stories to play"; to change one, open its file
with "Open a story to edit...".

## In a browser

Classrooms can use the web version, with nothing to install:

```sh
godot --headless --path godot --export-release Web ../build/web/index.html
python3 -m http.server -d build/web 8000       # then open http://localhost:8000
```

The Pages workflow publishes it at `<pages site>/stories/`. In the browser:

- **Copy student link** in the editor copies a link with the whole story
  packed into it (after `#story=`). Students open it and start playing; the
  story isn't uploaded anywhere. The link plays the story as it was when it
  was copied, so copy a new one after changing the story.
- **Download** saves the story as a JSON file, and **Open...** loads one.
- The editor keeps a draft in the browser as you work, and the menu offers
  to continue it.

The export doesn't use threads, so any static file host works without
special headers.

## Making a story

- **Places** are outdoor areas or rooms. Place props (houses, trees, shelves...)
  with the tools above the 3D view: click to place, drag to move, R to turn,
  Delete to remove. Right-drag turns the camera, the wheel zooms, WASD moves.
  Ctrl+Z undoes and Ctrl+Shift+Z (or Ctrl+Y) redoes.
- **Water**: ponds, fountains, and river sections 8 m long that join up when
  placed 8 m apart. Rivers stop students; put a bridge across one to let
  them over.
- **Weather**: outdoor places can be clear, cloudy or rainy.
- **Animals**: dogs, cats, chickens, ducks, sheep, cows, rabbits, foxes and
  owls wander around where you put them. Shy ones run from students, dogs
  come over to say hello. A person can also look like an animal ("Looks
  like" in their settings), for a talking fox or a wise owl.
- **Doors** take students to another place. Students arrive in front of the
  door that leads back, so give each place a door back.
- **People** say lines. A conversation starts at the first line marked "Can
  start a conversation" whose conditions hold. Each choice leads to another
  line or ends the talk, and can give or take an item, set a fact, or end the
  story with an ending text.
- **Items** can lie in a place for students to pick up, or be given in a
  conversation. What students read when they pick one up is a good place for
  the lesson itself.
- **Conditions** ("Only if they have" / "Not if they have") check items and
  facts, so people can say different things as the story goes on.
- **Words** (on the Story page): tick shared word lists the story uses, and
  add words of its own. Students collect a word in their notebook when they
  read it in a line, a choice or an item, and the ending offers a quiz on the
  words (meaning, word, and der/die/das for nouns written with their
  article). "Save as shared list" turns the story's own words into a list
  other stories can use; lists made this way are kept on the device and can
  be edited there. Built-in lists live in `wordlists/` as
  `{"title": "...", "words": [{"word": "...", "meaning": "..."}]}`.

Students walk with WASD or the arrow keys, jump with Space, and press E (or
Enter) to talk, pick things up, go through doors and sit on benches; moving,
jumping or E again stands them up. Space also moves a conversation on. Holding
the right mouse button and dragging looks around. On a tablet, students walk
with an on-screen joystick, jump with the round Jump button, drag to look
around, pinch to zoom and tap to talk.

Quiet lofi music plays during a story; the "Music" button at the top right switches
between music with drums, without drums, and off. The choice holds for later
stories until the app is closed.

V (or the Words button) opens the student's word notebook. It is kept on the
device, in the browser on the web, and gathers words across every story.
Export saves it as a file and Import adds the words from such a file, so a
student can take their words to another device or browser.

Words come back for review: a new word the next day, then after 3, 7, 14, 30
and 60 days as long as the student still knows it. A wrong answer brings it
back the next day. When words are due, the menu and the notebook offer a short
review (up to ten words, from every story). Extra practice on the same day
doesn't put a review off.

When a line or word has a recording, a Listen button (or L in a conversation)
plays it, and the music turns down meanwhile. See "Speech" below.

The left panel lists problems to fix before playing, such as doors that lead
nowhere or a story with no ending. Play tries the story straight from the
editor.

## Writing a story with Claude

`scripts/make_story.py` writes a whole story from a topic:

```sh
pip install anthropic                      # once; needs ANTHROPIC_API_KEY set
python3 scripts/make_story.py "photosynthesis" --age 10
python3 scripts/make_story.py "zlomky" --age 9 --language Czech --notes "halves and quarters only"
```

It asks Claude for the story, runs the same checks as the editor's problem
list, plays the story through to make sure a student can reach an ending, and
sends anything it finds back to Claude to fix (up to `--attempts` times). Then
it saves the story to `godot/stories/`, prints the steps a student takes to
finish it, and prints a student link. Read the story before giving it to a
class: the checks can tell that it works, not that it teaches well.

`python3 scripts/make_story.py --check story.json` checks a story file and
prints its link without calling Claude.

## Music

The three lofi loops in `audio/`, each with and without drums, are written in code. Each story you open
plays the next one. To change a tune, edit its tempo, chords, melody and
drums in `SONGS` in `scripts/make_music.py`, then:

```sh
pip install numpy soundfile
python3 scripts/make_music.py
```

## Speech

`scripts/make_speech.py` records German lines and words with ElevenLabs, once,
as MP3 files. Nothing is sent to ElevenLabs while students play. So far only
the texts for *Kurs 1* and its word list are prepared.

```sh
python3 scripts/make_speech.py --check         # check the texts, no network
export ELEVENLABS_API_KEY=...
python3 scripts/make_speech.py --list-voices   # then fill in speech/voices.json
python3 scripts/make_speech.py --sample 5      # try a few lines
python3 scripts/make_speech.py                 # record what's missing
```

- `speech/texts/` holds what is spoken for each text on screen: only the
  German, without the Czech, stage directions or wrong examples. Student
  replies aren't recorded, because some are wrong on purpose.
- `speech/clips/` holds the recordings and `speech/clips.json` lists them. Texts
  without a recording have no Listen button. Neither does a line that has been
  edited since, so a student never hears something else than they read.
- Someone who speaks German well should listen to every clip before students do.
- ElevenLabs' free plan has no commercial licence and requires attribution.

The clips aren't part of the web export. The page fetches each one from
`speech/` beside it, so after a local export copy them there:
`mkdir -p build/web/speech && cp godot/speech/clips/*.mp3 build/web/speech/`.

## Story files

Stories are JSON (`stories/water_cycle.json` is a full example):

```json
{
  "title": "...", "intro": "...", "goal": "...",
  "start_place": "village", "start_pos": [0, 7],
  "places": [{"id": "village", "name": "Village square", "indoor": false, "size": 40,
              "ground": "#86b85e", "sky": "#8ec5ff",
              "props": [{"kind": "well", "pos": [0, -3], "rot": 0, "color": "#a9a297"}],
              "doors": [{"pos": [11, -5.4], "rot": 0, "to": "library", "label": "Library"}]}],
  "characters": [{"id": "mayor", "name": "Mayor Lena", "place": "village", "pos": [-2, -0.5],
                  "lines": [{"text": "...", "opens": true, "requires": "", "unless": "learned",
                             "choices": [{"text": "...", "next": 1, "requires": "", "unless": "",
                                          "gives": "", "takes": "", "sets": "quest", "ending": ""}]}]}],
  "items": [{"id": "notebook", "name": "Cloud notebook", "place": "library", "pos": [0, 0],
             "description": "..."}],
  "wordlists": ["deutsch_kurs_01"],
  "vocabulary": [{"word": "evaporation", "meaning": "..."}]
}
```

Positions are `[x, z]` in metres on the ground, with `z` towards the camera.
`next` is a line index, or -1 to stop talking. Missing fields get defaults.
`wordlists` names shared lists by file name; `vocabulary` holds the story's
own words. A story link carries its lists' words, so it works on any device.

## Code

| File | What it does |
| --- | --- |
| `scripts/story.gd` | Story data: defaults, loading, saving, problems, IDs |
| `scripts/story_state.gd` | A student's progress: place, backpack, facts, ending |
| `scripts/world_builder.gd` | Builds a place's 3D scene from simple shapes |
| `scripts/play_mode.gd` | Playing: walking, talking, items, doors, HUD |
| `scripts/editor_mode.gd` | The teacher's editor |
| `scripts/camera_rig.gd`, `player.gd`, `actor.gd` | Camera, student, animation |
| `scripts/dialogue_box.gd`, `ui_theme.gd` | Dialogue UI and the app's look |
| `scripts/main.gd` | Menu and switching between screens |
| `scripts/story_files.gd` | Opening and saving stories; browser drafts and story links |
| `scripts/touch_stick.gd`, `jump_button.gd` | The on-screen joystick and Jump button for tablets |
| `scripts/drifter.gd`, `rain.gd`, `shaders/water.gdshader` | Clouds, rain and water |
| `scripts/animals.gd`, `animal.gd` | Animal models, and how they wander and react |
| `scripts/vocabulary.gd`, `word_lists.gd` | Finding words in text, quizzes, the student's notebook; shared word lists |
| `scripts/review_mode.gd` | The review of due words, opened from the menu |
| `scripts/quiz_panel.gd`, `notebook_panel.gd`, `text_files.gd` | The quiz and notebook screens; exporting and importing the notebook |

## Tests

```sh
godot --headless --path godot -s res://tests/run_tests.gd
```

They check the story logic, a full walkthrough of the sample, building every
place, and drive play mode and the editor without a window. CI runs them on
every push, and before the web version is published.
