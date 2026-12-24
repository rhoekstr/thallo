# What breaks in Safari (milestone W1)

Checked December 24, 2026 in Mobile Safari on a simulated iPhone 17, iOS 26.5. Both the prototype and the split web app were run. **Not yet checked on a real iPhone or in Safari on a Mac.**

## To fix in W3

| # | What happens | Why | Fix |
| --- | --- | --- | --- |
| 1 | A quick tap on a button in a menu that just opened does nothing. Seen in all four tries with the hover rules in place, on Save then GIF | The buttons change color on hover. Safari seems to spend the tap on the hover and never sends the click. Worked out from which change fixed it | Put the `:hover` rules inside `@media (hover: hover)`. Tried in a scratch copy: the quick tap worked both times. `touch-action: manipulation` alone, or removing the menu animation alone, did not help |
| 2 | A pressed button keeps its brighter outline after the finger lifts | Safari leaves hover styling on after a touch | Should go away with fix 1 |
| 3 | The art stops short of the top and bottom of the screen, leaving plain bands behind the status bar and Safari's toolbar. Clearest in the all-styles view, where the bands are a different shade | The canvas fills only the area between Safari's bars | Not worked out yet. Start with `viewport-fit=cover`, and check it again when installed to the home screen, where there is no toolbar |

## Works

- Drawing, the pause ring, growth and motion
- Colors and Save menus, and the outline that joins each to its button
- All nine styles at once, and zooming into one
- Turning the phone: the buttons move to the bottom and back
- Holding a button does not press it
- The drawing comes back after a reload
- Making a photo, and making a GIF, which took 3 to 4 seconds
- Loading the split app's modules and shared JSON files

## Needs a real iPhone

- Pressing and holding a saved picture. No menu appeared in the simulator, but a plain image on a test page had none either, so this says nothing about Thallo.
- Speed. The simulator uses the Mac's processor.
- Pinch and twist, and how drawing feels under a finger.
- Saving to Photos, once W3 adds the share sheet.
