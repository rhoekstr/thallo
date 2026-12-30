# Contributing to Thallo

Bug reports, fixes and ideas are welcome. Thallo is small on purpose, so a small change is easier to say yes to than a big one.

## Before you start

- **Found a bug?** Open an issue with your browser, your device and what you drew. A screenshot helps.
- **Fixing one?** Go ahead and open a pull request.
- **Want a new style, button or option?** Open an issue first. The set was chosen on purpose, so let's talk before you build it. The same goes for adding a dependency.

[docs/PRD.md](docs/PRD.md) says what the app does, why, and what is out of scope. [docs/ENGINE.md](docs/ENGINE.md) explains the math and how to check it.

## Run it

There is nothing to install or build. You need Python for a local server, and Node 22 or later for the tests.

```
python3 -m http.server 8000 --directory web
```

Open http://localhost:8000. The offline copy is turned off at `localhost`, so your edits show up when you reload. To test offline use, open http://127.0.0.1:8000 instead.

## Find your way around

- `web/engine/`: the math. It never touches the screen or the browser.
- `web/draw/`: turns a scene into canvas, SVG or animated SVG, and wraps video frames in an MP4.
- `web/app/`: buttons, gestures, history and saving.
- `web/shared/`: themes, defaults, timing and names, as plain data. Change those here only.
- `web/sw.js`: offline use. It lists every file in `web/`.
- `tests/` and `fixtures/`: the tests, and the numbers the engine must match.
- `prototype/` and `reference/`: the first version, and pictures of it. The tests compare the app with the prototype, so please never edit it.

## After a change

1. If you changed anything in `web/`, run `node tools/stamp.mjs`. It updates the offline list. Without it, people keep the old version, and a test fails.
2. Run the tests: `node --test tests/*.mjs`
3. Try it in a browser, and on a phone if you changed drawing or gestures. Say in the pull request what you tried it on.

## What to keep

- **No server, no accounts, no trackers, and no requests to anyone else's server.**
- **The engine stays separate** from drawing and interface code.
- **Changes to the math must pass the fixtures.** If your change is meant to alter the output, say so and update `fixtures/scenes.json` in the same commit.
- **No words on the main screen** except the title. Every control still needs a name for screen readers and a label that shows when you hold it.
- **Every control works from the keyboard**, and motion respects the reduced motion setting.

## License

Thallo is under the [MIT license](LICENSE), and contributions are accepted under the same one.
