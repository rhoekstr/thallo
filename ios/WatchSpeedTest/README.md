# Watch drawing speed test

PRD milestone A1. Plays Thallo's nine styles and six heavier pieces on an Apple Watch with SwiftUI Canvas, Core Graphics and SpriteKit, and times each one. It is a throwaway app, not part of Thallo. Apple does not offer Metal on the watch.

The engine runs live, because on a watch the math may cost as much as the drawing.

1. On the watch, turn on Developer Mode in Settings, Privacy & Security. Turn Low Power Mode off, and set Settings, Display & Brightness, Wake Duration to 70 seconds.
2. Open `WatchSpeedTest.xcodeproj` in Xcode, choose your watch at the top, and press Run. The first time takes a few minutes.
3. Tap Start and keep the screen awake for about three minutes. Tap it now and then. If it dims, the piece being timed starts over.
4. The numbers appear on the watch and in Xcode's console, under RESULTS READY.

Each line gives frames a second, the time 95% of frames came within, processor time for each frame, and how much of that was the engine, all in milliseconds. ✓ is a steady 60 frames a second, ~ is at least 30, ✗ is less.

Simulator numbers use the Mac's processor and graphics chip. Use them only to compare pictures.

The SpriteKit method keeps one small texture of the drawing that says how far each spot is from the nearest line. Every copy is a sprite of it, and a shader turns the distance into a line of the right weight.
