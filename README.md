# Educore

Tools for making educational 3D games, and the games made with them.

The repository holds two separate engines. **Educore Stories** (Godot) is the
one to use: it is playable, tested and where new work goes. The original
**C++ editor** still builds, but it is a prototype. They share no code, and
neither opens the other's files.

| Part | State | Try it |
| --- | --- | --- |
| [Educore Stories](#educore-stories): story games and a teacher's editor | Usable, early | [In a browser](https://matoo125.github.io/education-tool/stories/) |
| [C++ world editor](#c-world-editor): build a town, export it to glTF | Prototype | [Windows pre-release](https://github.com/Matoo125/education-tool/releases) |
| [Agent sandbox](#agent-sandbox): AI residents living in a town | Experiment | [Replay](https://matoo125.github.io/education-tool/) |
| [Sister games](#sister-games): four standalone games for kids | Playable, source not published | Links below |

## Educore Stories

Students walk around a small 3D world, talk to people and animals, collect
items and finish a goal. Teachers build these stories without code. It runs on
desktop and in a browser, with touch controls for tablets.
See [godot/README.md](godot/README.md) for the full guide.

### Bundled stories

There are 19: one English sample and 18 beginner German stories for
Czech-speaking students.

| Story | Practises |
| --- | --- |
| *Where Does the Water Go?* (English) | The water cycle |
| *Guten Tag, Lindenberg!* | Greetings, introducing yourself |
| *Auf dem Markt* | Shopping for food |
| *Mein erster Schultag* | School |
| *Wo ist Bello?* | Animals, colours, places |
| *Wie geht es dir?* | Feelings and needs |
| *Leise, bitte!* | Body parts, asking for help |
| *Kein Brot für Enten!* | Food, what ducks can eat |
| *Wo wohnst du?* | Nature, homes, litter |
| *Darf ich dich streicheln?* | Asking permission |
| *Ein Freund für Hoppel* | What a rabbit needs |

**Kurs 1–8** is a connected A1 series with a recurring cast:

| Part | Practises |
| --- | --- |
| 1. *Was ist das?* | Classroom objects |
| 2. *Das Nachbarschaftsessen* | Food, drink, home |
| 3. *Der Bücherflohmarkt* | Numbers, money |
| 4. *Im Kaufhaus* | Clothes, shopping |
| 5. *Das Fundbüro* | Everyday things, verbs |
| 6. *Meine Familie, deine Familie* | Family, days of the week |
| 7. *Wir kochen zusammen!* | Cooking, groceries |
| 8. *Ein Geschenk für dich* | Presents, time |

### Features

- **Story editor:** places, props, doors, weather, wandering animals,
  branching conversations, items and conditions, with undo and a list of
  problems to fix.
- **Sharing:** a student link carries the whole story, so nothing is uploaded.
- **Vocabulary:** 19 shared word lists, a notebook that fills as students
  read, an end-of-story quiz, and spaced review of words that are due.
- **Story writer:** `scripts/make_story.py` has Claude write a story from a
  topic, then checks that it can be finished. Needs an Anthropic API key.
- **Music:** three lofi loops, each with or without drums.

### Shortcomings

- **No spoken language.** There is no voice audio, a serious gap for language
  lessons: students read German but never hear it or say it.
- **Every bundled story has one ending.** The engine supports several, but
  for now choices change the route, not the outcome.
- **Progress isn't saved.** Closing a story loses it. Only the word notebook,
  a teacher's own word lists and the browser editor's draft are kept, on that
  one device. The notebook can be moved to another by exporting a file.
- **Teachers can't see results.** There are no accounts, classes or reports.
- **The interface is English only**, even around stories written for Czech
  children.
- **Automated checks don't judge teaching.** They show that a story works,
  not that its German is right or that anyone learns from it. Read a story
  before using it in class.
- **The first load is heavy:** over 40 MB before compression.
- **Only the web export is set up.** For desktop, run it from Godot.

## C++ world editor

Place roads, buildings, castles, water, trees, props, people and animals on a
grid, furnish interiors, and playtest the result on foot. Visual script cards
cover dialogue, yes/no questions, teleports and items. **Ctrl+E** exports the
world to `assets/world.glb` for Blender, Godot or Unity; see
[docs/gltf_export.md](docs/gltf_export.md).

### Shortcomings

- **Not ready for making a full game.** There is one world file,
  `assets/world.dat`, and no way to ship a game without the editor.
- **People's default dialogue is hard-coded** in the playtest code, including
  the sample town's Mayor, Engineer, Botanist and Librarian.
- **Umka text scripting isn't connected.** `assets/script/main.um` is loaded,
  but the engine never calls its `onInteract` or `onUI`. Use script cards.
- **Export always overwrites** the same file. The options to merge meshes or
  keep interiors in one scene are only reachable from C++.
- **The web build is broken.** The weekly job fails to compile (it can't find
  `imgui.h`), and the old online build is gone.
- **Only Windows gets binaries**, and they are automatic pre-releases.

### Build and run

You need git with Git LFS, Python 3.8+, CMake and a C++ compiler, plus Ninja
on Windows. On Ubuntu also install
`libx11-dev libxi-dev libxcursor-dev libgl-dev`.

```sh
git clone https://github.com/Matoo125/education-tool
cd education-tool
python build.py up      # pull, submodules and LFS files
python build.py run     # build and start the editor
```

`python build.py build` only builds; add `-release` for an optimised build.

## Agent sandbox

A Python API that runs the C++ world without graphics, and a demo in which
residents with goals of their own spend a morning in a generated town. It
produces a 3D replay. See [agents/README.md](agents/README.md).

```sh
python build.py build
python agents/demo.py --offline     # scripted residents, no API calls
```

This is a technical experiment, not a lesson or a game: you watch, but can't
take part. The replay on the project site uses **scripted** residents, not
Claude. Runs with Claude need an API key and cost money.

## Sister games

These are separate Godot projects, not made with the Educore editor. Their
source isn't in this repository or published elsewhere yet.

| Game | What you do |
| --- | --- |
| [Henrietta's Day](https://henrietta.altfresh.sk) | Be a hen at a sanctuary: breakfast, a dust bath, hiding from a hawk, finding the flock by ear, bedtime |
| [Asha's Herd](https://asha.altfresh.sk) | Be an elephant calf: smell out water, dig a well, have a mud fight, find the herd in a dust storm by feeling its rumbles |
| [Pemba's Reef](https://pemba.altfresh.sk) | Be a parrotfish: scrape algae, stay with the school near a barracuda, visit a cleaning station, sleep in a bubble |
| [Flute Echo](https://flute.altfresh.sk) | Play back a bird's tunes on a real flute, heard through the microphone, or on big buttons |

The three animal games are short, play through in a fixed order and don't save
progress. Flute Echo teaches only three notes (B, A and G), and playing a real
flute needs microphone access.

## Tests

```sh
python build.py test                       # C++ unit tests; replaces bin/educore
python build.py build                      # so build the editor again afterwards
python -m unittest discover agents         # needs the built editor
python -m unittest discover scripts
godot --headless --path godot --import     # once, needs Godot 4.7
godot --headless --path godot -s res://tests/run_tests.gd
```

CI runs all of these on every push. Nothing tests the C++ editor's interface
or the web build in a real browser.

## Contributing

Work on a branch, not on `main`, and open a pull request against
[Matoo125/education-tool](https://github.com/Matoo125/education-tool), a fork
of [ske2004/education-tool](https://github.com/ske2004/education-tool). Follow
`.clang-format` and `.editorconfig`. Commit messages are free-form; `message`
or `scope: message` is fine.

The repository has **no licence file**, so the terms for reusing the code and
stories are unclear. Ask before you do.
