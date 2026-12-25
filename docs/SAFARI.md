# What breaks in Safari (milestone W1)

Checked December 24, 2026 in Mobile Safari on a simulated iPhone 17, iOS 26.5. Both the prototype and the web app were run. **Not yet checked on a real iPhone or in Safari on a Mac.**

MP4 and animated SVG came later. They were made in Safari's engine on a Mac and on the simulated iPhone, and both work. The camera, the title and the move of the buttons to the short side came after that, and were tested only in Chrome.

## Fixed in W3

| # | What happened | Why | Fix |
| --- | --- | --- | --- |
| 1 | A quick tap on a button in a menu that just opened did nothing | Safari reports the press and the release but never sends the click. The fix first suggested here (hover rules inside `@media (hover: hover)`) turned out not to be enough | On touch screens the release presses the button, and Safari's own click is ignored if it comes (`web/app/labels.js`). Four quick taps in one second all worked |
| 2 | A pressed button kept its brighter outline after the finger lifted | Safari leaves hover styling on after a touch | Hover rules only apply where a pointer can really hover |
| 3 | The art stopped short of the top and bottom of the screen | Safari cuts off `position: fixed` at its toolbar | The canvas is `position: absolute` and as tall as the whole screen (`A.bleed` in `web/app/menus.js`). In a Safari tab the page cannot draw behind the status bar, so that strip matches the background color instead |
| 4 | Installed on the home screen, the art sat about 30 points too high | iOS lays the page out 62 points shorter than the screen, though `innerHeight` and `100dvh` are right | Full-height parts use `100dvh`, not `100%` |

## Works

- Drawing, the pause ring, growth and motion
- Colors and Save menus, and the outline that joins each to its button
- All nine styles at once, and zooming into one
- Turning the phone: the buttons move from one side to the other and back
- Holding a button does not press it
- The drawing comes back after a reload
- Making a photo, and making a GIF, which took 3 to 4 seconds
- Loading the split app's modules and shared JSON files
- Sharing a photo and a GIF. Save Image put the photo in Photos
- Installing to the home screen, opening with no server, and picking up a new version on the next opening

## Needs a real iPhone

- Pressing and holding a saved picture. No menu appeared in the simulator, but a plain image on a test page had none either, so this says nothing about Thallo.
- Speed. The simulator uses the Mac's processor.
- Pinching to zoom, moving with two fingers, dragging the ring, and how drawing feels under a finger.
- A slow GIF or video. If it outlasts the tap's permission to share, the picture opens and a tap on it shares. The simulator was too quick to show this, so it was only tested in Chrome with a faked refusal.
- VoiceOver.
