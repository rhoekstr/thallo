# Drawing speed test

PRD milestone P1. Draws Thallo's heaviest scenes with Core Graphics, SwiftUI Canvas and Metal, and times each one. It is a throwaway app, not part of Thallo.

1. Run `node ios/SpeedTest/export.mjs` from the repository. It writes the scenes, about 48 MB, which are not kept in git.
2. Open `SpeedTest.xcodeproj` in Xcode, choose your iPhone at the top, and press Run.
3. On the phone, turn Low Power Mode off, tap Start, and leave it alone for about three minutes.

A tick means at least 59 frames a second with fewer than 2% missed. `cpu` is processor time for each frame and `gpu` is graphics chip time, where 95% of frames were at or under it. Both must stay under 16.7 ms. The results are also saved as `results.json` in the app's Documents folder.

Simulator numbers use the Mac's processor and graphics chip. Use them only to check that the pictures are right.
