# Thallo: product requirements

**Status:** December 25, 2026. The web app is live. The iPhone, iPad, Mac and watch apps are built and still need testing on real devices. Section 14 has the details
**Owner:** Robert Hoekstra, Awry Labs
**Working prototype:** `prototype/index.html`. When this document and the prototype disagree on how something looks or moves, the prototype wins, except for what changed after it. When they disagree on what to build, this document wins.

**Changed since the prototype:** the buttons sit on the short side, the title is new, a pinch moves a camera instead of changing size and twist, color by copy and round is new, the bloom's largest round fades out, and saving is new.

Items marked **(default)** were chosen while writing this, not by Robert. Follow them, and change them freely if he says so.

## 1. What it is

You draw something on a clear screen. A moment after you stop, it slowly grows into full-screen fractal art, rests, then starts to move. It is a toy for turning a scribble into something lovely.

The name is Greek: Thallo was the goddess of spring buds, and her name comes from the word for blooming.

**Three apps, built in this order:**
1. A web app. See section 10.
2. An iPhone app, which is also the iPad and Mac app. See sections 11 and 11c.
3. A watch app. See section 11b.

**The iPhone, iPad, Mac and watch apps ship together.** Robert decided this on December 25, 2026.

There is no Android app. Android phones use the web app.

**What matters most, in order**
1. The drawing stays recognizable in the result.
2. The screen stays clear. Controls are few, translucent and wordless.
3. Growth and motion are smooth and slow enough to watch.
4. It works offline, with no account, server or tracking.

**Not in scope:** accounts, cloud sync, a gallery of other people's art, ads, purchases, sound, editing single points of a line, custom colors, a smoothing control, Android.

**Price:** free.

## 2. The main sequence

| Step | What happens | Timing |
| --- | --- | --- |
| Empty | Clear screen, a small dot at the center, and a ghost finger tracing a petal | Loops every 3.6 s until the first line |
| Draw | Lines appear under the finger. Any number of lines | Buttons fade to 12% and ignore touches |
| Pause | A ring around the center dot fills up. Another line resets it. A finger held down pauses it | 2 s after the last line |
| Grow | The drawing repeats one round at a time, starting exactly where it was drawn | 9.5 s divided by the number of rounds, held between 0.48 and 1.15 s a round. The first round runs 2.2 times slower. Replays run 1.7 times faster |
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

This section covers the web, iPhone, iPad and Mac. The watch has its own rules in section 11b.

### Where the buttons go

Buttons take the **short side** of the screen. The art is often round, so that is where a screen has room to spare. Robert chose this on December 24, 2026.

| Screen | Buttons | Menus open |
| --- | --- | --- |
| Taller than wide, such as a phone held upright | Along the bottom, centered | Upward |
| Wider than tall, such as a phone on its side or a desktop | Down the left side, centered | To the right |

The web, iPhone, iPad and Mac all follow this one rule, and check it again whenever the size changes. All eight buttons fit in one row on every screen: where the short side is under 470 points they are 44 points wide and move closer together, and below 360 they shrink a little.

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
| Save | Arrow into a tray | Menu. Web: three sizes, a still picture (JPEG, GIF, SVG) and an animation (MP4, GIF, SVG). iPhone, iPad and Mac: photo and video |

### The title

- "Thallo" and the *awry***Labs** name sit across from the buttons: along the top of a tall screen, in the top right corner of a wide one. The pattern is the header in Tyche.
- awryLabs opens a small page with the website, the privacy policy and an email address. A line can start on "Thallo".
- Both fade with the buttons while someone draws or a piece grows. Neither is ever in a saved picture.

### The splash screen (iPhone, iPad and Mac)

Every app from the studio opens with one, laid out like Morass's: the icon, the name, "Draw a line. Watch it bloom.", and "by awryLabs" at the foot. It lasts 2 seconds, a tap skips it, and the last drawing grows in after it. With Reduce Motion it lasts 1 second and nothing moves.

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
| Scroll, or Shift and scroll (web, iPad, Mac) | Size, or twist. Up close, it moves around the piece instead |
| Control or Command and scroll (web, iPad, Mac) | The camera, for a mouse with a wheel |
| Plus, minus and 0 (web, iPad, Mac) | Closer, back, and the whole piece |
| Drag the ring | Distance is size, angle is twist. The ring shows only while the repeat menu is open, and always sits clear of the menu |
| Command or Control Z, with Shift to redo (web, iPad, Mac) | Undo or redo |
| Escape (web, iPad, Mac) | Close the menu, or leave the all-styles view |

Size and twist are remembered separately for each style.

### The camera

- It stays on the spot between the fingers and never shows past the edge of the screen. Copies too small to see from afar appear as it comes closer.
- It goes back to the whole piece in 0.4 seconds when the piece grows again, and at once when a new drawing starts. Changing colors or lines, or dragging the ring, leaves it where it is.
- **What you see is what you save.** Photos, videos, GIFs and SVGs show the part on screen. The history pictures and the all-styles view always show the whole piece.

## 5. No words on screen

Apart from the title, nothing on the main screen uses words. Names appear only as labels:
- **Mouse or trackpad:** rest on a button for 0.45 s.
- **Touch:** hold for 0.42 s. A hold shows the name and does **not** press the button. The label stays 0.9 s after the finger lifts.
- **Keyboard and screen readers:** every control has a proper name. On the web, focus shows the label.

## 6. See every style

- Shows the current drawing in all nine styles, in a 3 by 3 grid, all moving.
- Each tile is a small copy of the whole screen, in the screen's own proportions. Tapping one **zooms the camera into that tile** in half a second until it fills the screen, with no jump.
- Opening it zooms out from the current style. Pressing the button again, or Escape, zooms back in.
- Lines are drawn twice as heavy in the tiles so they read when small, easing back to normal during the zoom.
- Colors, copies, line style, motion and shuffle all work here and change every tile.
- Choosing a style from the repeat menu flies into it.
- Saving a photo here saves the whole sheet, and so does a still GIF on the web. Animations, video and SVG are off.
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
| GIF picture (web) | The same | 256 colors |
| SVG (web) | The current frame | Small and clean: reuse one path where copies allow, join straight runs, drop doubled lines |
| Video (MP4) | Whole cycles of the motion until at least 8 seconds are full, **not** the growth | H.264, 60 frames a second |
| Animated GIF (web) | One full cycle of the motion | 60 ms a frame, 24 to 200 frames |
| Animated SVG (web) | One full cycle of the motion | No scripts. Most styles are 5 to 500 KB. The infinite disk is 2 to 6 MB, because every copy bends differently at every moment |

**The iPhone and iPad app saves two things, both straight to Photos:** a photo (long side about 2,800 px) and a video (1,920 px). Robert chose this on December 24, 2026. **On a Mac** the same two go to a file, wherever the person chooses. **The watch** sends the drawing to the iPhone instead: see section 11b.

**The web app offers all six, in three sizes.** Medium is the default and the choice is remembered. An SVG has no size, since it stays sharp at any. Long side in pixels, from `web/shared/design.json`:

| | Small | Medium | Large |
| --- | --- | --- | --- |
| JPEG | 1,400 | 2,800 | 4,096 |
| GIF picture | 680 | 1,400 | 2,800 |
| Animated GIF | 480 | 680 | 1,000 |
| MP4 | 1,280 | 1,920 | 2,560 |

- Progress on a GIF or video shows as a fill sweeping around its button.
- Success glows and failure shakes. Announce both to screen readers.
- Prototype GIFs ran from 2 to 8 MB. The rainbow bloom is the largest because its colors take seven rounds to repeat.

**Web:** on a touch screen, offer the file through the system share sheet when `navigator.canShare({files})` allows it. Everywhere else, download it, because a computer's share sheet may have no way to save a file. If neither works, show the picture full screen to press and hold. If a slow GIF or video outlasts the tap's permission to share, show it, and a tap on it opens the share sheet. Safari has [dropped its save-to-Photos option for images before](https://developer.apple.com/forums/thread/729782), so check this on a real iPhone.

**MP4 on the web** is made by the browser's own encoder, so nothing is uploaded and nothing was added. A browser without one does not show the button. Safari claims to support the best H.264 setting and then stops after a few frames, so the app gives up on a setting after 3 silent seconds and tries the next.

**iPhone and iPad:** ask for add-only permission on the first save. After a no, a later press opens the app's page in Settings.

## 10. Web app

- **Address:** `thallo.awrylabs.com`, matching `wopr.` and `tyche.` Live since December 24, 2026.
- **Repository:** `rhoekstr/thallo`, one private repository for every app. GitHub Pages publishes only `web/`, which Robert's GitHub Pro plan allows from a private repository. `.github/workflows/publish.yml` does it after the tests pass.
- **Built with (default):** plain HTML, CSS and JavaScript modules with no build step, matching awrylabs.com. The only outside code is `gifenc` (MIT), kept in the repository.
- **Offline:** a manifest and service worker, so it installs to a home screen and works with no connection.
- **Browsers:** current Safari on iPhone, iPad and Mac, plus current Chrome, Edge and Firefox.
- **No trackers, analytics, cookies or outside requests.**

**What only worked inside Claude is gone.** The prototype calls `window.claude` for saving files and for surviving updates. The web app uses section 9 for the first and does not need the second.

## 11. iPhone app

- **Built with (default):** Swift and SwiftUI, drawing with Metal, no outside packages.
- **iOS version:** iOS 27 or later. Decided December 24, 2026: build for the current release and do not support older ones.
- **iPad and Mac:** the same app, with a trackpad, mouse and keyboard. See section 11c.
- **Feel (default):** a light tap of haptics when growth starts, when a style is chosen, and when a save finishes. A Mac has none.
- **Orientation:** both, with the buttons moving as in section 4.
- **Storage:** on the device only.

### Decision: how the iPhone app gets its engine

**Decided December 24, 2026: option A.** The web app stays JavaScript and is built first, then the engine is ported to native Swift. Share what is not code: `web/shared/` holds the themes, defaults, timing, names and starter shapes for every app, and `fixtures/` holds the expected output.

| Option | For | Against |
| --- | --- | --- |
| **A. Port the engine to Swift (chosen)** | Best feel and speed, no web view, fits the rest of Robert's iPhone work | Two copies of about 300 lines of math, kept in step by the fixtures |
| B. Show the web app inside a native shell | Fastest to ship, one engine | Weaker feel, harder saving, and more risk in App Store review |
| C. One Rust engine for both | Matches the Awry Labs rule for libraries, one source of truth | Most setup, for a small app that is not a library |

If a later app needs the same engine, revisit C.

### Biggest technical risk: drawing speed

**Decided December 24, 2026: Metal.** The test app is `ios/SpeedTest/`. In the simulator, on the four scenes below, Core Graphics managed 11 to 20 frames a second and SwiftUI Canvas 9 to 59, while Metal held 60. The simulator uses the Mac's processor and graphics chip, so **Metal's speed still has to be confirmed on a real iPhone**. Robert expects to be able to do that a few days after this date.

The test, as first planned:

Some scenes draw more than 4,000 copies in every frame. Core Graphics may not keep up. **Test this before building any interface.**

- Draw `shrink`, `branches` and `disk` at 8 copies, and `kaleido` filled with color by distance, on the oldest iPhone available.
- **Pass:** a steady 60 frames a second.
- **If it fails:** use Metal. Six of the nine styles are one line mesh drawn many times in different positions, which suits instancing. `disk` and `whirl` bend each point, which suits a vertex shader. `edges` is one fixed figure that turns.

### App Store
- Uploads currently [need Xcode 26 or later](https://developer.apple.com/news/upcoming-requirements/?id=11092022a). Apple says that from [April 2027 they need the iOS 27 SDK](https://developer.apple.com/ios/submit/). Check both pages before submitting.
- `NSPhotoLibraryAddUsageDescription` is set. Without it the app [crashes when it asks to save](https://developer.apple.com/documentation/photokit/delivering-an-enhanced-privacy-experience-in-your-photos-app).
- The iPhone and watch apps each have a privacy manifest, `PrivacyInfo.xcprivacy`. The watch's declares that it reads the system clock to time its animation. The privacy label should be "Data Not Collected".
- Apple wants the privacy policy and a way to make contact [inside the app](https://developer.apple.com/app-store/review/guidelines/) (5.1.1 and 1.5). The awryLabs name in the title covers both. Robert chose this on December 24, 2026.
- The privacy page is at https://awrylabs.com/thallo/privacy/. It covers the web, iPhone and iPad. **Before submitting, it must also cover the Mac and the watch,** including that Save on the watch sends a drawing to the person's own iPhone.
- The listing, the screenshots and a checklist are in `docs/app-store/`.

## 11b. Watch app

**In scope from December 24, 2026.** Robert's idea: the whole screen is the drawing, and the menu hides under one tiny button in a corner.

- **Menus:** tap the corner button for the base menu, the same eight buttons as the phone. Tap one to open its own menu in its place. The corner button goes back a step, then closes. Shuffle and motion act at once, as on the phone.
- **Drawing:** a finger draws, the 2 second pause runs, and it grows. A tap grows it again. Same engine, themes, timing and names as the phone.
- **Corner (default):** bottom left. The clock sits top right, and the system uses the top left.
- **Touch targets:** the button looks tiny but its touch area is 44 points. Eight buttons fit in a 3 by 3 grid. Longer menus, such as colors, scroll.
- **Drawing speed is the risk. Apple does not offer Metal on the watch,** so the phone's drawing code will not run there. The speed test app is `ios/WatchSpeedTest/`. In the simulator, SpriteKit held 53 to 60 frames a second on all fifteen test pieces, while Canvas and Core Graphics fell below 30 on five or more. So SpriteKit was chosen. Those numbers come from a Mac, and a real watch has the final say.
- **Built December 24, 2026:** `ios/Thallo/Watch/`, target `ThalloWatch`, watchOS 26 or later. It has run only in the simulator.
- **Fewer copies:** shrink, branches and edge of edges draw at most half of the iPhone's most copies. That is one number, `detail` in the watch's `Studio.swift`, to set again after the speed test on a real watch.
- **Menus as built:** the corner button takes the bottom left place of the 3 by 3 grid, and grows while a menu is open. Holding a button shows its name. A choice leaves its menu open, and a tap beside the buttons closes it.
- **For now:** History has undo, redo, reset and a still picture of each look. See every style shows nine still pictures, and a tap opens one.
- **Crown:** it zooms, up to 4 times, toward the middle, since one finger draws and cannot also move the picture. Edge of edges is hollow, so there it heads for the rim at the top. A new drawing or a tap goes back to the whole piece. In a menu the crown scrolls. Robert chose this on December 25, 2026.
- **Save sends the drawing and its look to the iPhone.** It opens there as a step of its own, so undo goes back, and from there it can be saved as a photo or video. If the iPhone is out of reach, the watch keeps it and sends it later. It goes from the watch to the iPhone with Apple's Watch Connectivity, and nowhere else. Robert chose this on December 25, 2026.
- **Sending is not tested end to end.** The simulators cannot tell the watch that the iPhone app is installed, so Apple's part of the trip needs a real iPhone and watch. Both ends were tested by handing the watch's message to the iPhone app as a file.
- **Battery:** nothing redraws while nothing moves, or while the wrist is down.
- **The watch app is inside the iPhone app,** since Apple only lets the two talk that way. They ship together.

Still open: question 7 in section 15.

## 11c. iPad and Mac

**In scope from December 25, 2026.** Both are the iPhone app. The Mac version is made with Mac Catalyst, so there is one app to look after and one App Store record. It needs macOS 27 or later.

- **Trackpad, mouse and keyboard:** as in the web app. See the gestures in section 4. Resting the pointer on a button shows its name.
- **Menu bar:** Save, undo, redo, zoom, and an Art menu, on a Mac and on an iPad with a keyboard. It only repeats what the buttons do.
- **iPad:** one window. The title moves clear of the window's own buttons. While an Apple Pencil draws, fingers are ignored, since they are the hand that holds it.
- **Mac:** the art fills the window, behind the close button. The smallest window is 480 by 560 points.
- **Saving on a Mac (default):** it asks where to put the file, instead of adding it to Photos.
- **The watch app is not in the Mac version.** A drawing sent from the watch opens on the iPhone only.

## 12. Quality bar

**Every app.** The ticks are for the web app. For the others:
- The Swift tests check the first three boxes, except that no test covers colors over a loop.
- Reduce Motion works in the iPhone simulator, and the app never goes online.
- Speed, VoiceOver and touch need real devices.

- [x] Copy 0 of round 0 sits exactly on the user's lines when growth begins, in every style.
- [x] Every scene in `fixtures/scenes.json` matches within the tolerance in `docs/ENGINE.md`.
- [x] Every style loops: the frame at one full loop matches the frame at zero. The bloom fades its largest round out so nothing blinks when it goes, which the prototype does not do. Filled kaleidoscope, shrink and branches may differ where copies overlap, and their GIFs and videos melt the last 0.6 seconds into the first to hide it. In kaleidoscope and shrink, colored by copy, crossing lines can also swap which color is on top once a loop. The prototype does the same.
- [ ] 60 frames a second in all nine styles on the target phone, and at least 30 in the all-styles view. *Needs a real iPhone.*
- [x] Works fully in airplane mode. *Tested with the server off. An app installed on the home screen must be opened once with a connection first, because iOS gives it separate storage.*
- [x] With Reduce Motion on: no growth animation, motion starts off, zooms are instant.
- [ ] Every control works with VoiceOver, and on the web with a keyboard. *Keyboard works and every control has a name. VoiceOver itself is not tested yet.*
- [x] Touch targets are at least 44 points where the screen allows. The prototype drops to 38 px in some side menus. The web app is 44 or more at all four touch sizes below.

**Screens to check:** 320 × 568, 390 × 844 upright and on its side, 820 × 1180, 1280 × 800.

## 13. Known limits of the prototype

- It was tested in Chrome, and in Safari on a simulated iPhone. `docs/SAFARI.md` lists what broke. **Never run on a real iPhone.**
- SVG files for the infinite disk are large, about 180 KB in one test, because every copy is bent differently.
- Edge of edges ignores all but the longest line and is the weakest style. Leave it as it is unless Robert asks.
- The buttons overlap the edge of round styles on a phone. Saved pictures leave the buttons out.

## 14. Build order

Stop after each milestone, show Robert, and wait for his go-ahead.

| # | Milestone | Done when |
| --- | --- | --- |
| W1 | Run the prototype unchanged in Safari and on a real iPhone | A list of what breaks. *Done in the simulator December 24, 2026: `docs/SAFARI.md`. The real iPhone is still to do* |
| W2 | Split it into modules, without changing behavior | The fixtures pass and screens match `reference/`. *Done December 24, 2026. The buttons have moved since* |
| W3 | Replace the Claude-only parts, add saving, offline use and an app icon | Every box in section 12 is ticked for the web. *Done December 24, 2026, but for speed and VoiceOver, which need a real iPhone* |
| W4 | Publish at the web address, and add a project page to awrylabs.com | It is live. *Done December 24, 2026* |
| P1 | Drawing speed test on a real iPhone | Core Graphics or Metal is chosen, with numbers. *Metal chosen from simulator numbers. The iPhone run is still to do* |
| P2 | Port the engine to Swift | The same fixtures pass in Xcode. *Done December 24, 2026: `ios/ThalloEngine/`* |
| P3 | Drawing, growth, motion, gestures and menus | Matches the web app side by side. *Done in the simulator December 24, 2026: `ios/Thallo/`. Still to try on a real iPhone* |
| P4 | All-styles view, history and saving | Every box in section 12 is ticked for iPhone. *Done in the simulator December 24, 2026. Still to try on a real iPhone* |
| P5 | iPad and Mac | Matches section 11c. *Built December 25, 2026. The Mac version ran on a real Mac, the iPad in the simulator only. Still to try by hand: on the Mac, pinch, scroll, names on hover and finishing a save. On a real iPad, a trackpad, an Apple Pencil and a small window* |
| P6 | TestFlight, then App Store, for iPhone, iPad, Mac and watch together. Needs P1 to P5, A1 and A2 on real devices | Submitted |
| A1 | Watch: drawing speed test on a real Apple Watch | SpriteKit or Canvas is chosen, with numbers. *Built December 24, 2026: `ios/WatchSpeedTest/`. SpriteKit leads in the simulator. The Apple Watch run is still to do* |
| A2 | Watch: drawing, growth, motion and the corner menu | Matches section 11b on the smallest and largest current watch. *Built December 24, 2026, and checked in the simulator at 40, 46 and 49 mm. A real watch is still to do* |

**Only Robert can do these:** the App Store Connect record and signing, the web address settings, checking that the name Thallo is free on the App Store, and testing on real devices.

## 15. Open questions for Robert

1. ~~Is option A right for the iPhone engine?~~ Yes.
2. ~~Is `thallo.awrylabs.com` the right address?~~ Yes, and it is live.
3. ~~Should the code be public, like Kindling and WOPR, or private, like Morass?~~ Private.
4. ~~What should the icon be?~~ Eight outlined petals, each its own hue, on the dark Slate ground (`web/icons/icon.svg`).
5. ~~Watch: does it ship with the first iPhone version, or after it?~~ Together, with the iPad and Mac too.
6. ~~Watch: what does the crown do?~~ It zooms.
7. Watch: Save sends to the iPhone. History and See every style have a first version to try, described in 11b.
8. Mac: Save asks where to put the file. Should it add to Photos instead?
