# Contributing to Thallo

Bug reports, fixes and ideas are welcome. Thallo is small on purpose, so a small change is easier to say yes to than a big one.

## Before you start

- **Found a bug?** Open an issue with your browser, your device and what you drew. A screenshot helps.
- **Fixing one?** Go ahead and open a pull request.
- **Want a new style, button or option?** Open an issue first. The set was chosen on purpose, so let's talk before you build it. The same goes for adding a dependency.

[docs/PRD.md](docs/PRD.md) says what the app does, why, and what is out of scope. [docs/ENGINE.md](docs/ENGINE.md) explains the math and how to check it.

## Run it

Thallo runs straight from its source files. Python gives you a local server, and Node 22 or later runs the tests.

```
python3 -m http.server 8000 --directory web
```

Open http://localhost:8000 to see your edits each time you reload. Open http://127.0.0.1:8000 to test offline use.

## Find your way around

- `web/engine/`: the math, kept separate from the screen and the browser.
- `web/draw/`: turns a scene into canvas, SVG or animated SVG, and wraps video frames in an MP4.
- `web/app/`: buttons, gestures, history and saving.
- `web/shared/`: themes, defaults, timing and names, as plain data. This is the one place to change them.
- `web/sw.js`: offline use. It lists every file in `web/`.
- `tests/` and `fixtures/`: the tests, and the numbers the engine must match.
- `prototype/` and `reference/`: the first version, and pictures of it. The tests compare the app with the prototype, so it stays as it is.

## After a change

1. If you changed anything in `web/`, run `node tools/stamp.mjs`. It updates the offline list, which is how people get the new version. A test checks it.
2. Run the tests: `node --test tests/*.mjs`
3. Try it in a browser, and on a phone if you changed drawing or gestures. Say in the pull request what you tried it on.

## What to keep

- **Everything runs on the visitor's device**, from files in this repository. That rules out servers, accounts, trackers and outside requests.
- **The engine stays separate** from drawing and interface code.
- **Changes to the math must pass the fixtures.** If your change is meant to alter the output, say so and update `fixtures/scenes.json` in the same commit.
- **The title is the only text on the main screen.** Every control has a name for screen readers and a label that shows when you hold it.
- **Every control works from the keyboard**, and motion respects the reduced motion setting.

## License

Thallo is under the [MIT license](LICENSE), and contributions are accepted under the same one.
