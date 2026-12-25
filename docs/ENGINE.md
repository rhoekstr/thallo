# How the engine works

The engine is written twice: in JavaScript in `web/engine/`, and in Swift in `ios/ThalloEngine/`. Names in `code` are the JavaScript ones. Most come from `prototype/index.html`, and what is newer than the prototype says so. The engine is pure math: the same drawing, options, screen size and time always give the same scene.

## Units and state

- Drawings are stored in units of **half the shorter screen side**, measured from the screen's center. x runs right and y runs down. `U` is that half side in pixels.
- **P** is growth. 0 is only the drawing, and `N` (the number of rounds) is fully grown.
- **z** is motion. 0 is at rest, and it rises by 0.45 a second. It only moves once P has reached N.
- A **look** is every option except the lines: `mode, n, size, tw, theme, rain, ground, mix, by, pen`. `size` and `tw` (twist) hold one number from 0 to 1 for each style.

## From strokes to a path

1. `clean` spaces points evenly, smooths them, detects closed shapes, and simplifies with Ramer-Douglas-Peucker at 0.012.
2. `pathD` joins the points with curves, and `flat` gives the same curve as plain points.
3. `sketch` measures the result:

| Field | Meaning |
| --- | --- |
| `R`, `tip`, `T` | The farthest point from the center: its distance, angle and position |
| `B` | The closest point to the center |
| `M`, `half` | The middle of the drawing, and its radius around that middle |
| `lines` | Evenly spaced points, used by the styles that bend space |

If any stroke is closed, closed strokes fill and open ones are drawn as veins. If none is closed, every stroke can fill.

## Scenes

`scene(w, h)` returns one of three shapes. Drawing code should need nothing else. In JavaScript, an animated SVG also passes `every`, which keeps copies that are out of sight so each one can be followed through its motion.

| Kind | Styles | Contents |
| --- | --- | --- |
| `put`: copies | bloom, kaleido, shrink, sunflower, dragon, branches | x, y, scale, rotation, flip, opacity, line width, color |
| `curves`: bent lines | disk, whirl | Finished points in pixels, opacity, line width, color |
| `edges`: segments | edges | Start, end, side, part, plus one turn for the whole figure |

A copy's transform is translate, then rotate, then scale, then mirror x when `f` is -1. Draw in list order. Copies outside the screen are already dropped, unless `every` is passed. In a copy, `lw` is in the copy's own units, so multiply it by the scale for pixels.

## The styles

`n` is the number of copies and `A` is a full turn divided by `n`. `size` and `twist` are the 0-to-1 values.

| Style | Key idea |
| --- | --- |
| bloom | Round m has scale U × g^m and turn m × twist × A, where g = 1.16 + 1.5 × size^1.5. The default size gives 1.618 |
| kaleido | n copies and n mirrored ones around each tile center. Tiles sit on a hexagon grid, or a square grid for 4 and 8 copies |
| shrink | A ring of n copies, and at every tip a smaller ring. Ratio = 0.2 + 0.42 × size |
| branches | n copies around the center, then two at every tip, turned by ± twist × 180°. Ratio = 0.35 + 0.4 × size |
| sunflower | Copy i sits at radius c√i and angle i × 137.5°. Twist bends that angle slightly |
| dragon | `body` folds the whole curve so far around its own tip, once a round, up to 256 copies |
| disk | A tiling of the hyperbolic plane in the Poincaré disk. Moves are z → (az + b) / (b*z + a*) |
| whirl | A spiral grid passed through exp, then (ζ − 1) / (ζ + 1), which sends its two ends to two points |
| edges | `motif` simplifies the longest stroke to at most 6 pieces. `build` replaces each piece with the whole motif |

## Motion and loops

`period()` is how far z runs before the shape repeats. `loopLength()` also waits for the colors to repeat, and is what saved animations use.

| Style | Period in z | Why it repeats |
| --- | --- | --- |
| bloom | 1 | Round m lands on round m + 1. The largest round fades out on the way, because lines near the center stay on screen however large they get. The prototype drops it all at once |
| whirl | 1 | Each row lands on the next |
| sunflower | 13 ÷ 3 | After 13 seeds the spiral nearly repeats. A slow turn makes up the difference exactly |
| disk | 1 ÷ 0.22 | It has flown one whole tile |
| dragon | 4 | One full fold and unfold |
| kaleido | A ÷ 0.35 | It has turned by one copy |
| shrink, branches, edges | A ÷ 0.25 | It has turned by one copy |

To keep colors looping, copies in turning styles take the color of the **place** they pass through, not a color of their own (`through`). Bloom colored by round is the exception: rounds keep their colors, so its loop runs 7 rounds for a rainbow, 6 for a theme and 2 for two colors.

**Color by copy and round** (`both`) is newer than the prototype. The hue goes once around the copies (twice for 12) and steps back by one color each round. Like `through`, it colors the place and not the copy, so no loop gets longer. In the bloom, round q also adds its own turn, q × twist, which makes the hue follow the angle on screen. With two colors, copies and rounds alternate like a checkerboard. The dragon has no rounds to step through, so it runs three rainbows along its body.

**Color by distance** draws the art as a mask over one radial gradient.

## The Swift engine

`ios/ThalloEngine/` is the same math as a Swift package with longer names. `P` is `growth`, `z` is `motion`, `scene` is `Engine.scene`, and `mode`, `n`, `size`, `tw`, `rain` and `by` are `style`, `copies`, `sizes`, `twists`, `rainbow` and `colorBy`. A `Look` saves under the web app's short names. `Sketch` is made once for each finished drawing. All bent points sit in one list, so a frame does not make thousands of small ones.

It has two settings of its own:
- `bendsLines: false` leaves out the finished points of disk and whirl, so the graphics chip can bend the lines instead.
- `detail` lowers the most copies that shrink, branches and edge of edges may draw. It is 1 everywhere but on the watch, where it is 0.5.

Run its tests with `swift test --package-path ios/ThalloEngine`. They read `fixtures/` and `web/shared/` directly. Any change to the math goes into both engines.

## A close look

`zoom` tells the engine how close the camera will be. The engine does not move the camera: nothing changes place, and at 1 the output is the same as without it. Drawing code does the moving.

- Bloom adds smaller rounds in the middle, whirl adds rounds toward its two points, and disk keeps copies that would have been too small to see. The extra rounds arrive with the last one, so the number of rounds stays the same.
- The thinnest a line can be is divided by `zoom`.
- In disk and whirl, copies more than 70 pixels across use lines with four times the points, so curves stay smooth.

## Checking a port

`fixtures/scenes.json` holds 60 scenes. The first 36 came from the prototype: nine styles, two screen sizes, and two sets of options. Since then, the opacity of the largest round in moving blooms was changed on purpose. The last 18 cover color by copy and round, which the prototype lacks, so they came from `web/engine/`: nine styles, with all the colors and with two. Each has four moments: `drawn`, `growing`, `grown` and `moving`. The last six have a `zoom` and only the last two moments: bloom, disk and whirl, the three styles that show more up close.

- `strokes` is the input drawing. `sketch` holds the measurements it should give.
- Shared options are at the top of the file: `defaults` for size and twist, Slate, dark ground, true rainbow, medium line. Each scene adds its own style, copies, `colorBy` and `mix`.
- `progress` is P and `z` is z.
- `count` must match exactly. `points` too, for curves.
- `sum` adds up a value over the whole scene, which catches errors the samples miss.
- `sample` lists evenly spaced items, with `i` as the position in the scene's list.
- Copies in the fixtures give `lineWidth` in pixels.

**Tolerance:** 0.01 pixels or 0.01% of the value, whichever is larger, for positions, scales and widths. 0.0002 for angles. For sums, 0.01 times the count. Colors may differ by 1 in any channel.

Rotation can differ by a full turn and still be right, so compare angles modulo 360°.

Counts can shift by one or two if a copy sits exactly on the edge of the screen. If only a count fails, check that before changing the math.
