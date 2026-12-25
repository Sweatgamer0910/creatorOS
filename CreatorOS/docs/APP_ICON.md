# The app icon

## The problem with today's icon

The icon is one flattened PNG
(`CreatorOS/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png`):

- **It's soft.** It was scaled up or compressed, so the edges of the C and
  the ring are blurry at 1024 px.
- **It has a rounded corner and its own shading baked in.** iOS applies its
  own mask and Liquid Glass lighting on top, so the corner gets clipped
  twice and the highlights fight the system's.
- **It has no dark or tinted version.** The asset catalog has empty dark and
  tinted slots, so iOS has to guess. A dark ring on a dark Home Screen
  disappears.

The fix is a layered Icon Composer file. That file has to be built from the
original logo artwork. Nobody redraws the logo from this PNG, and that
includes me.

## What Icon Composer needs from the logo source

Export these from the original design file (Figma, Illustrator, Sketch or
Affinity). Use **one 1024 × 1024 canvas** for every file, with each layer
in its final position, so they stack exactly.

| File               | What's in it                                                              |
| ------------------ | ------------------------------------------------------------------------- |
| `1-ring-back.svg`  | Only the part of the ring that passes **behind** the C (the top arc).     |
| `2-letter.svg`     | The C on its own.                                                         |
| `3-ring-front.svg` | Only the part of the ring that passes **in front of** the C (the bottom). |

The numbers give the order from back to front, which is how Icon Composer
stacks the layers.

Every layer must be:

- **Vector.** SVG is best; PDF also works. Outline any strokes, and convert
  any text to outlines.
- **One flat color per shape.** No gradients, highlights, glow or "3D" shine
  baked in. Icon Composer adds the glass, specular and depth.
- **Free of masks, blur, shadows and effects.** That includes the soft
  shadow under the C and the inner shading on the ring.
- **Transparent around the shape.** No background color or rectangle, and
  no rounded-square mask. Don't export the canvas mask.
- **Crisp-edged.** No feathered edges.
- **Inside Apple's icon grid**, from the iOS app icon template in
  [Apple Design Resources](https://developer.apple.com/design/resources/).
  Today the ring nearly touches the left and right edges, which the
  system's mask may clip.

**No background file.** Icon Composer makes the background as a solid
color or gradient, which reacts better to system lighting than an image.

### Colors to decide

These come from the brand, so they're the logo owner's call. Write them
here as hex values:

| Appearance            | Background              | C                   | Ring                                    |
| --------------------- | ----------------------- | ------------------- | --------------------------------------- |
| Default (light)       | amber gradient, `#____` | orange, `#____`     | near-black, `#____`                     |
| Dark                  | near-black, `#____`     | orange, `#____`     | light, `#____` (dark would vanish)      |
| Tinted / clear (mono) | set by the system       | white, full opacity | white, lower opacity, so it stays apart |

The app's own amber is `#F5A623`, and its dark background is `#0E1116`.
Use them if they suit the logo, but don't feel bound to.

## Making the `.icon` file

1. In Xcode: **Xcode › Open Developer Tool › Icon Composer**.
2. Drag the three SVGs into the sidebar. Put the C and the front ring in one
   group, and the back ring in a group behind it. Icon Composer allows four
   groups at most.
3. Set the background fill (Gradient) and the per-appearance colors from the
   table, for Default, Dark and Mono.
4. Preview Default, Dark, Clear and Tinted at small sizes. The C must still
   read at 29 pt.
5. Save the file as **`AppIcon.icon`**. The name matters; see below.

## Where to put it

Drop `AppIcon.icon` into `CreatorOS/CreatorOS/`, next to `Assets.xcassets`.
That folder is synchronized, so the app target picks the file up without
any project edits. Keep the source SVGs in `CreatorOS/design/AppIcon/` so
the icon can be rebuilt later.

## Wiring it up (I'll do this when the file is in)

- The app target's `ASSETCATALOG_COMPILER_APPICON_NAME` is already
  `AppIcon`. Xcode uses an Icon Composer file whose name matches it in
  place of the asset catalog's `AppIcon` set.
- Delete `Assets.xcassets/AppIcon.appiconset`, so there's only one icon
  called `AppIcon` and nothing ambiguous.
- The deployment target is iOS 17. Xcode generates flat icon images for
  iOS 17 and 18 from the `.icon` file at build time, so nothing extra is
  needed for those releases.
- Check that it builds, then look at the icon on the Simulator's Home
  Screen in default, dark, clear and tinted (Edit Home Screen ›
  Customize).
- The widget extension and the Share Extension don't have their own
  icons; they show the app's.

None of this needs the paid Apple Developer Program. Icon Composer is free
with Xcode, and the icon shows in the Simulator and on a personal-team
device build.
