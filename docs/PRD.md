# Thallo: product requirements

**Status:** built and live at https://thallo.awrylabs.com.
**Owner:** Robert Hoekstra, Awry Labs
**The first prototype:** `prototype/index.html`. It is the reference for how things look and move, except for what changed after it. For what to build, this document wins.

**Changed since the prototype:** the buttons sit on the short side, the title is new, a pinch moves a camera instead of changing size and twist, color by copy and round is new, the bloom's largest round fades out, and saving is new.

## 1. What it is

You draw something on a clear screen. A moment after you stop, it slowly grows into full-screen fractal art, rests, then starts to move. It is a toy for turning a scribble into something lovely.

The name is Greek: Thallo was the goddess of spring buds, and her name comes from the word for blooming.

**It is a web app, and only a web app.** It runs in the browser on phones, tablets and computers, and installs to a home screen. Native apps for iPhone, iPad, Mac and Apple Watch were built and then dropped, because the web app was enough. Robert decided that on December 29, 2026. Their last version is at the git tag `apple-apps`.

**What matters most, in order**
1. The drawing stays recognizable in the result.
2. The screen stays clear. Controls are few, translucent and wordless.
3. Growth and motion are smooth and slow enough to watch.
4. It works offline, with no account, server or tracking.

**Not in scope:** accounts, cloud sync, a gallery of other people's art, ads, purchases, sound, editing single points of a line, custom colors, a smoothing control, native apps.

**Price:** free.

## 2. The main sequence

| Step | What happens | Timing |
| --- | --- | --- |
| Empty | Clear screen, a small dot at the center, and a ghost finger tracing a petal | Loops every 3.6 s until the first line |
| Draw | Lines appear under the finger. Any number of lines | Buttons fade to 12% and ignore touches |
| Pause | A ring around the center dot fills up. Another line resets it. A finger held down pauses it | 2 s after the last line |
| Grow | The drawing repeats one round at a time, starting exactly where it was drawn | 9.5 s divided by the number of rounds, held between 0.48 and 1.15 s a round. The first round runs 2.2 times slower. Changing the style or copies, shuffle and reset regrow it 1.7 times faster. A tap regrows it at normal speed |
| Rest | The finished piece holds still | 1.5 s |
| Move | The piece moves until motion is turned off | 0.45 rounds a second, easing in and out |

- A new line after growth has started begins a new drawing. The old one stays reachable through undo.
- Lines added during the pause belong to the same drawing. Undo during the pause removes only the last line. Once it grows, all its lines count as one step.
- A tap on the art grows it again.

## 3. The nine styles

The visible name appears only as a label (section 5). `docs/ENGINE.md` has the math.

| Key | Label | What it does | How it moves |
| --- | --- | --- | --- |
| `bloom` | Rotate and grow (the default) | Copies turn around the center, each round bigger than the last | Zooms and winds outward forever |
| `kaleido` | Kaleidoscope | Mirrored copies of one size, tiled across the screen | Copies turn against their mirrors |
| `shrink` | Shrinking copies | A smaller ring of copies grows from every tip | Every ring turns |
| `edges` | Edge of edges | The longest line, simplified, replaces each of its own pieces, like a Koch snowflake | Turns |
| `disk` | Infinite disk | Equal tiles on a curved plane, shrinking forever toward the rim | Flies from tile to tile |
| `sunflower` | Sunflower | Each copy turns by the golden angle and moves outward | Seeds push out from the middle |
| `whirl` | Two whirlpools | Rows of copies wind out of one point and into another | Flows from one to the other |
| `dragon` | Paper dragon | Copies join end to end along a folded-paper curve | Folds open and close a little, and color runs along it |
| `branches` | Branches | Copies fork outward from the center in every direction | Turns and sways |

**Do not add** ribbon, ripples, bubbles or patchwork. Robert looked at all four and left them out.

**Defaults**
- Size starts on the golden ratio: each bloom round is 1.618 times the last. Shrinking copies are 0.382 of their parent, the smaller golden share, because 0.618 turned into a solid ball.
- 8 copies, medium line, soft rainbow, color by round, dark Slate ground, motion on.

## 4. Controls

### Where the buttons go

Buttons take the **short side** of the screen. The art is often round, so that is where a screen has room to spare. Robert chose this on December 24, 2026.

| Screen | Buttons | Menus open |
| --- | --- | --- |
| Taller than wide, such as a phone held upright | Along the bottom, centered | Upward |
| Wider than tall, such as a phone on its side or a desktop | Down the left side, centered | To the right |

The app checks this again whenever the size changes. All eight buttons fit in one row on every screen: where the short side is under 470 pixels they are 44 pixels wide and move closer together, and below 360 they shrink a little.

### The buttons, in order

| Button | Shape | What it does |
| --- | --- | --- |
| History | Clock with a back arrow | Menu: undo, redo, reset, and a strip of pictures |
| Colors | Three overlapping circles in the current colors | Menu: palettes, how many colors, what changes the color, light or dark |
| Repeat style | The current style's shape | Menu: nine styles, and 3, 4, 5, 6, 8 or 12 copies |
| See every style | Nine small squares | Shows all nine at once (section 6) |
| Line style | A squiggle at the current weight | Menu: thin, medium, bold, filled |
| Motion | A pinwheel that spins while motion is on | Turns motion on or off. Off eases to a stop and holds that frame |
| Shuffle | A fanned hand of cards | Changes everything but the drawing. With no drawing, uses a starter shape |
| Save | Arrow into a tray | Menu: three sizes, a still picture (JPEG, GIF, SVG) and an animation (MP4, GIF, SVG) |

### The title

- "Thallo" and the *awry***Labs** name sit across from the buttons: along the top of a tall screen, in the top right corner of a wide one. The pattern is the header in Tyche.
- awryLabs opens a small page with the website, the privacy policy and an email address. A line can start on "Thallo".
- Both fade with the buttons while someone draws or a piece grows. Neither is ever in a saved picture.

### Rules for menus
- A menu opens beside its own button, and **one outline wraps the button and menu together**.
- Only one menu is open at a time.
- Pressing anything outside the open menu closes it. A tap on the art then does nothing else. A drag on the art closes the menu **and** draws. A pinch leaves it open. A tap on a tile in the all-styles view only closes the menu.
- Choices inside a menu leave it open, so people can keep trying things.
- Buttons fade to 30% while a piece is growing but still work.

### Gestures

| Gesture | Result |
| --- | --- |
| Drag | Draw |
| Tap the art | Grow it again |
| Pinch, on the screen or a trackpad | Move the camera closer, up to 8 times, or back |
| Two fingers on the screen, up close | Move around the piece |
| Scroll, or Shift and scroll | Size, or twist. Up close, it moves around the piece instead |
| Control or Command and scroll | The camera, for a mouse with a wheel |
| Plus, minus and 0 | Closer, back, and the whole piece |
| Drag the ring | Distance is size, angle is twist. The ring shows only while the repeat menu is open, and always sits clear of the menu |
| Arrow keys, with the ring's handle selected | Up and down for size, left and right for twist. Tab reaches the handle after the repeat menu, and dragging it selects it too |
| Arrow keys, in a row of choices | Move along the row. Enter or Space picks |
| Command or Control Z, with Shift to redo | Undo or redo |
| Escape | Close the menu, or leave the all-styles view |

Size and twist are remembered separately for each style.

### The camera

- It stays on the spot between the fingers and never shows past the edge of the screen. Copies too small to see from afar appear as it comes closer.
- It goes back to the whole piece in 0.4 seconds when the piece grows again, and at once when a new drawing starts. Changing colors or lines, or dragging the ring, leaves it where it is.
- **What you see is what you save.** Photos, videos, GIFs and SVGs show the part on screen. The history pictures and the all-styles view always show the whole piece.

## 5. No words on screen

Apart from the title, nothing on the main screen uses words. Names appear only as labels:
- **Mouse or trackpad:** rest on a button for 0.45 s.
- **Touch:** hold for 0.42 s. A hold shows the name and does **not** press the button. The label stays 0.9 s after the finger lifts.
- **Keyboard and screen readers:** every control has a proper name. Focus shows the label, and an outline that stands clear of the art. The buttons do not fade while one has the keyboard's focus. Each row of choices is one Tab stop. A menu opened by keyboard takes the focus, and Escape gives it back to its button.

## 6. See every style

- Shows the current drawing in all nine styles, in a 3 by 3 grid, all moving.
- Each tile is a small copy of the whole screen, in the screen's own proportions. Tapping one **zooms the camera into that tile** in half a second until it fills the screen, with no jump.
- Opening it zooms out from the current style. Pressing the button again, or Escape, zooms back in.
- Lines are drawn twice as heavy in the tiles so they read when small, easing back to normal during the zoom.
- Colors, copies, line style, motion and shuffle all work here and change every tile.
- Choosing a style from the repeat menu flies into it.
- Saving a photo here saves the whole sheet, and so does a still GIF. Animations and SVG are off.
- The button is off until something is drawn.

## 7. Color

Two rainbows and eleven themes from the Awry card system: Blue, Green, Teal, Violet, Rose, Morass, Amber, Scholar, Slate, Neon and Phosphor. All but Neon and Phosphor have a light and a dark version. The whole interface takes on the theme's colors.

- **Soft rainbow** is built from the card system's own accents. **True rainbow** is the bright spectrum, red to violet.
- **How many colors:** one, two, or all of them blended.
- **What changes the color:** each copy, each round, distance from the center, or copy and round together. The last one is newer than the prototype. It sends the hues around the petals and turns them a step with every ring, like the app icon.
- Mix colors in OKLab so blends stay clean.

Exact values are in `web/shared/design.json`: `themes`, `rainbow`, `spectrum`.

## 8. History

- **Undo and redo** walk one line of steps across every drawing, up to 200.
- **The strip** shows a small picture of every look tried on the current drawing, oldest first, up to 80. Tapping one brings it back. Changing an old one never removes newer pictures from the strip.
- **Reset** returns every option to its default and keeps the drawing. It can be undone.
- A new drawing starts its own strip. Undo returns to earlier drawings with their strips intact.
- All of it survives closing the app.

## 9. Saving

| Format | What it holds | Notes |
| --- | --- | --- |
| Photo (JPEG) | What is on screen now, without buttons | Quality 0.94 |
| GIF picture | The same | 256 colors |
| SVG | The current frame | Small and clean: reuse one path where copies allow, join straight runs, drop doubled lines |
| Video (MP4) | Whole cycles of the motion until at least 8 seconds are full, **not** the growth | H.264, 60 frames a second |
| Animated GIF | One full cycle of the motion | 60 ms a frame, 24 to 200 frames |
| Animated SVG | One full cycle of the motion | No scripts. Most styles are 5 to 500 KB. The infinite disk is about 2 to 6 MB from a phone and 4 to 12 MB from a computer, because every copy bends differently at every moment |

**The other four come in three sizes.** Medium is the default and the choice is remembered. The two SVGs have no size, since they stay sharp at any. Long side in pixels, from `web/shared/design.json`:

| | Small | Medium | Large |
| --- | --- | --- | --- |
| JPEG | 1,400 | 2,800 | 4,096 |
| GIF picture | 680 | 1,400 | 2,800 |
| Animated GIF | 480 | 680 | 1,000 |
| MP4 | 1,280 | 1,920 | 2,560 |

- Progress on a GIF or video shows as a fill sweeping around its button.
- Success glows and failure shakes. With Reduce Motion on, the button holds still instead: filled for success, struck through for failure. Announce both to screen readers.
- Prototype GIFs ran from 2 to 8 MB. The rainbow bloom is the largest because its colors take seven rounds to repeat.

On a touch screen, offer the file through the system share sheet when `navigator.canShare({files})` allows it. Everywhere else, download it, because a computer's share sheet may have no way to save a file. If neither works, show the picture full screen to press and hold. If a slow GIF or video outlasts the tap's permission to share, show it, and a tap on it opens the share sheet. Safari has [dropped its save-to-Photos option for images before](https://developer.apple.com/forums/thread/729782), so check this on a real iPhone.

**MP4** is made by the browser's own encoder, so nothing is uploaded and nothing was added. A browser without one does not show the button. Safari claims to support the best H.264 setting and then stops after a few frames, so the app gives up on a setting after 3 silent seconds and tries the next.

## 10. How it is built and published

- **Address:** `thallo.awrylabs.com`, matching `wopr.` and `tyche.` Live since December 24, 2026.
- **Publishing:** GitHub Pages serves only `web/`. `.github/workflows/publish.yml` publishes it after the tests pass.
- **Built with:** plain HTML, CSS and JavaScript modules with no build step, matching awrylabs.com. The only outside code is `gifenc` (MIT), kept in the repository.
- **Offline:** a manifest and service worker, so it installs to a home screen and works with no connection.
- **Browsers:** current Safari on iPhone, iPad and Mac, plus current Chrome, Edge and Firefox.
- **No trackers, analytics, cookies or outside requests.**
- **Privacy page:** https://awrylabs.com/thallo/privacy/. If the app ever stores or sends anything new, change that page first.

**What only worked inside Claude is gone.** The prototype began as a Claude artifact, and calls `window.claude` for saving files and for surviving updates. The app uses section 9 for the first and does not need the second.

## 11. Quality bar

- [x] Copy 0 of round 0 sits exactly on the user's lines when growth begins, in every style.
- [x] Every scene in `fixtures/scenes.json` matches within the tolerance in `docs/ENGINE.md`.
- [x] Every style loops: the frame at one full loop matches the frame at zero. The bloom fades its largest round out so nothing blinks when it goes, which the prototype does not do. Filled kaleidoscope, shrink and branches may differ where copies overlap, and their GIFs and videos melt the last 0.6 seconds into the first to hide it. In kaleidoscope and shrink, colored by copy, crossing lines can also swap which color is on top once a loop. The prototype does the same.
- [ ] 60 frames a second in all nine styles on a phone, and at least 30 in the all-styles view. *Not measured on a real phone yet.*
- [x] Works fully in airplane mode. *Tested with the server off. An app installed on the home screen must be opened once with a connection first, because iOS gives it separate storage.*
- [x] With Reduce Motion on: no growth animation, motion starts off, zooms are instant.
- [ ] Every control works with a keyboard and with VoiceOver. *Keyboard works and every control has a name. VoiceOver itself is not tested yet.*
- [x] Touch targets are at least 44 pixels, except the eight main buttons on screens under 360 pixels wide. At 320 they are 39. The prototype drops to 38 in some side menus.

**Screens to check:** 320 × 568, 390 × 844 upright and on its side, 820 × 1180, 1280 × 800.

## 12. Known limits

- It was tested in Chrome, and in Safari on a simulated iPhone. `docs/SAFARI.md` lists what broke and what still needs a real one.
- SVG files for the infinite disk are large, because every copy is bent differently.
- Edge of edges ignores all but the longest line and is the weakest style. Leave it as it is unless Robert asks.
- The buttons overlap the edge of round styles on a phone. Saved pictures leave the buttons out.
