# Thallo

A free drawing toy from Awry Labs. A sketch grows into full-screen fractal art, then moves. A web app, live at thallo.awrylabs.com. The iPhone, iPad, Mac and watch apps were dropped on December 29, 2026 and are kept at the git tag `apple-apps`.

## Read first
1. `docs/PRD.md`: what the app does and why, and what is out of scope.
2. `docs/ENGINE.md`: how the math works and how to check it.
3. `prototype/index.html`: where it started. It is the reference for look, timing and behavior, except for what the PRD lists as changed since.

## Folders
- `prototype/`: the first version, in two files. **Never edit it.**
- `fixtures/scenes.json`: what the engine should output, for tests.
- `reference/`: pictures of the prototype's screens. The buttons have moved since.
- `docs/SAFARI.md`: what broke in Safari and how it was fixed.
- `web/`: the web app. No build step.
  - `engine/`: the math. No screen or browser calls.
  - `draw/`: turns a scene into canvas, SVG or animated SVG, and wraps video frames in an MP4.
  - `app/`: buttons, gestures, history and saving.
  - `shared/`: plain data. Change themes, defaults, timing and names here only.
  - `sw.js`: offline use. It lists every file in `web/`.
- `tools/stamp.mjs`: updates that list. Run `node tools/stamp.mjs` after any change in `web/`, or people keep the old version. A test fails if you forget.
- `tests/`: Run `node --test tests/*.mjs` after any change in `web/`.
- `.github/workflows/publish.yml`: runs the tests, then publishes `web/` to GitHub Pages. **A push to `main` that touches `web/`, `tests/`, `fixtures/`, `tools/` or this file goes live.**

Run the prototype with `python3 -m http.server 8000 --directory prototype`, then open http://localhost:8000. Opening the file directly breaks GIF saving. Run the web app the same way with `--directory web`. Offline use is off at `localhost` so edits show up; open http://127.0.0.1:8000 to test it.

## Rules
- Work in small steps. Stop after each, show the result, and wait for a go-ahead.
- Keep it simple: no server, no accounts, no trackers, no outside requests. Ask before adding any dependency.
- Keep the engine separate from drawing and interface code, with no screen or browser calls inside it.
- Any change to the math must pass the fixtures. If a change is meant to alter the output, say so and update the fixtures in the same commit.
- No words on the main screen except the title. Every control still needs a name for screen readers and hold-to-see labels.
- Ask before adding a style, button or option. The set was chosen on purpose.
- Do not deploy or change web address settings without a clear yes from Robert.
- Test on a real iPhone before calling anything done. So far it has run in Chrome and in a simulated iPhone.
