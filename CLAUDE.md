# Thallo

A free drawing toy from Awry Labs. A sketch grows into full-screen fractal art, then moves. On the web (live at thallo.awrylabs.com), iPhone, iPad, Mac and Apple Watch.

## Read first
1. `docs/PRD.md`: what to build, in what order, and what is out of scope.
2. `docs/ENGINE.md`: how the math works and how to check it.
3. `prototype/index.html`: where it started. It is the reference for look, timing and behavior, except for what the PRD lists as changed since.

## Folders
- `prototype/`: the first version, in two files. **Never edit it.** Copy from it.
- `fixtures/scenes.json`: what the engine should output, for tests.
- `reference/`: pictures of the prototype's screens. The buttons have moved since.
- `docs/SAFARI.md`: what broke in Safari and how it was fixed.
- `docs/app-store/`: the App Store listing, screenshots and what is left before submitting.
- `web/`: the web app. No build step.
  - `engine/`: the math. No screen or browser calls.
  - `draw/`: turns a scene into canvas, SVG or animated SVG, and wraps video frames in an MP4.
  - `app/`: buttons, gestures, history and saving.
  - `shared/`: plain data every app uses. Change themes, defaults, timing and names here only.
  - `sw.js`: offline use. It lists every file in `web/`.
- `tools/stamp.mjs`: updates that list. Run `node tools/stamp.mjs` after any change in `web/`, or people keep the old version. A test fails if you forget.
- `tests/`: Run `node --test tests/*.mjs` after any change in `web/`.
- `.github/workflows/publish.yml`: runs the tests, then publishes `web/` to GitHub Pages. **A push to `main` that touches `web/` goes live.**
- `ios/`: the iPhone, iPad and Mac app. iOS 27 and macOS 27 or later, drawn with Metal. The Mac version is Mac Catalyst: the same `Thallo` scheme, with this Mac as the destination.
  - `ThalloEngine/`: the math in Swift, and undo history. No screen calls. Run `swift test --package-path ios/ThalloEngine` after any change here, in `fixtures/` or in `web/shared/`.
  - `Thallo/`: the app. Open `Thallo.xcodeproj` in Xcode. `Studio` holds the state, `ArtView` the fingers, `Pointer` the trackpad, mouse and keys, `Commands` the menu bar, `ArtRenderer` the drawing, `Camera` the zoom, `Layout` where buttons go, `AllStyles` the nine-tile view, `Saving` photos and video (a file on a Mac), `About` the page behind awryLabs in the title, `SplashView` the opening, and `Shared/Store` what survives closing. It reads `web/shared/` directly. Set `THALLO_DEMO` to the path of a JSON file with strokes and a look to open a debug build on one still picture.
  - `Mac.entitlements` (in `ios/Thallo/`): what the Mac version may do, which is only to write files where the person chooses.
  - `Shared/` (in `ios/Thallo/`): what the iPhone and watch apps both use: icons, control names, `Store`, and `Parcel`, a drawing on its way from the watch to the iPhone.
  - `Watch/` (in `ios/Thallo/`): the watch app, scheme `ThalloWatch`, watchOS 26 or later, drawn with SpriteKit. `Studio` holds the state, `ArtScene` the drawing, `DistanceField` the drawing as a texture, `WatchView` the fingers, `MenuScreen` the menus, `PictureMaker` the small still pictures, `Sender` what Save sends to the iPhone, where `Thallo/Receiver` takes it in. It is built into the iPhone app. `THALLO_DEMO` works here too, but holds the JSON itself.
  - `SpeedTest/` and `WatchSpeedTest/`: throwaway apps that time drawing on the iPhone and the watch. See their READMEs.

Run the prototype with `python3 -m http.server 8000 --directory prototype`, then open http://localhost:8000. Opening the file directly breaks GIF saving. Run the web app the same way with `--directory web`. Offline use is off at `localhost` so edits show up; open http://127.0.0.1:8000 to test it.

## Rules
- Work one milestone at a time from PRD section 14. Stop after each, show the result, and wait for a go-ahead.
- Keep it simple: no server, no accounts, no trackers, no outside requests. Ask before adding any dependency.
- Keep the engine separate from drawing and interface code, with no screen or browser calls inside it.
- Any change to the math must pass the fixtures in both engines, JavaScript and Swift. If a change is meant to alter the output, say so and update the fixtures in the same commit.
- No words on the main screen except the title. Every control still needs a name for screen readers and hold-to-see labels.
- Ask before adding a style, button or option. The set was chosen on purpose.
- Do not deploy, submit to the App Store, or change web address settings without a clear yes from Robert.
- Test on a real iPhone before calling anything done. So far everything but the Mac version has run only in simulators and in Chrome.
