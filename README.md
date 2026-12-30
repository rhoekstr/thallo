# Thallo

Draw something and watch it bloom. Thallo is a free drawing toy: one line grows into a pattern that fills the screen, then sets itself moving.

**Try it: [thallo.awrylabs.com](https://thallo.awrylabs.com)** · [About it](https://awrylabs.com/thallo/) · by [awryLabs](https://awrylabs.com/)

![A spiral flower of overlapping petals in every color of the rainbow](web/share.png)

- Nine ways to repeat a drawing, from a spiral bloom to a kaleidoscope, a sunflower and an infinite disk.
- Save what you made as a JPEG, GIF, SVG or MP4, still or moving.
- It works offline and installs to a home screen. There is no account, no tracking and no request to anyone else's server.

## Run it

There is nothing to install or build. You need Python for a local server, and Node 22 or later for the tests.

```
python3 -m http.server 8000 --directory web
```

Then open http://localhost:8000. Opening `web/index.html` as a file does not work, because browsers only load modules from a server.

```
node --test tests/*.mjs
```

After changing anything in `web/`, run `node tools/stamp.mjs`. It updates the list of files that offline copies use, and a test fails without it.

## Find your way around

| Folder | What is in it |
| --- | --- |
| `web/engine/` | The math that turns a drawing into a pattern. No browser calls |
| `web/draw/` | Turns a pattern into canvas, SVG or video |
| `web/app/` | Buttons, gestures, history and saving |
| `web/shared/` | Colors, timing, names and starter shapes, as plain data |
| `tests/`, `fixtures/` | The tests, and the numbers the engine must match |
| `prototype/`, `reference/` | The first version, kept as it was, and pictures of it |

[docs/ENGINE.md](docs/ENGINE.md) explains the math. [docs/PRD.md](docs/PRD.md) says what the app does and why. [docs/SAFARI.md](docs/SAFARI.md) lists what broke in Safari and how it was fixed.

Want to change something? Start with [CONTRIBUTING.md](CONTRIBUTING.md).

Every push to `main` that changes the app or its tests runs them, then publishes `web/` to GitHub Pages.

## License

[MIT](LICENSE). GIFs are made with [gifenc](https://github.com/mattdesl/gifenc) by Matt DesLauriers, also [MIT](web/vendor/gifenc-LICENSE.md).
