# CreatorOS design system: Studio

The visual and interaction rules for the native app. Read it with
`CLAUDE.md` before any prompt from 42 onward. Where the two differ on looks
or interaction, this file wins. The product rules in `CLAUDE.md` (honest
labels, real data only, zero spend, the team) always apply.

The reasoning, the audit and the roadmap are in `docs/PREMIUM_PLAN.md`.

## The idea

CreatorOS is a studio at night: dark, quiet, and one light on the thing you
are working on. **The video is the hero.** Everything on screen either moves
a video forward or explains how one did.

Three things should make a screenshot recognizable as CreatorOS:

1. **The Stage Track.** Five segments, Idea to Published, drawn the same way
   wherever a video appears: Home, Ideas, Pipeline, the Video Room, the
   widget. It is the app's signature.
2. **One light.** Amber marks the one thing to do next, and nothing else.
3. **Two voices.** The creator's own writing is set in New York (serif). The
   app speaks in SF Pro. You can always tell whose words you're reading.

## Rules

### 1. One hero per screen

Each screen answers one question. The answer comes first and is the largest
thing on screen. Everything else is quieter.

| Screen         | The question it answers             |
| -------------- | ----------------------------------- |
| Home           | What should I do next?              |
| Ideas          | What could I make?                  |
| Scripts        | What am I writing?                  |
| Script editor  | (nothing competes with the words)   |
| Pipeline       | Where is every video?               |
| Video Room     | What does this video need now?      |
| Growth         | What is working, and what do I try? |
| Channel detail | What changed, and when?             |

### 2. Amber means "do this"

- Amber fills one primary button per screen. It also marks the current stage
  on a Stage Track, the selected tab and system controls (through the tint).
- Never use amber for section titles, decoration, icons in empty states,
  overdue dates or insight badges.
- Overdue is always `danger`, everywhere.
- Teal means "went up" or "done". Never decorative.
- Repeated items (proposals, titles, lessons) never each carry an amber
  button. Show one at a time, or use quiet actions.

### 3. Type carries the hierarchy

- Section titles are `SectionHeader`: headline weight, `text` color, title
  case. The old amber mono `Eyebrow` is retired from screens.
- At most three text styles inside one card or row group.
- Numbers use SF Pro with `.monospacedDigit()`. Full monospace is only for
  timecodes and script counts.
- `Theme.Font.writing` (New York, body size and up) is for the creator's own
  words: script text, the brief, and the text of an accepted draft. Never
  for app copy, buttons, numbers or a teammate's unaccepted proposal.
- Explanatory text under a card is one short line, or it moves behind an
  info button. Don't explain a number the reader didn't ask about.

### 4. Cards are objects, not wallpaper

- A card is something you can open, move or decide on. If it can't be
  tapped, it isn't a card: put it straight on the background under a
  `SectionHeader`.
- Never put a card inside a card.
- Group related rows in one surface with hairline separators.
- Outside the hero, at most three card surfaces are visible at once on a
  standard iPhone at the default text size.

### 5. Glass is for controls, never for content

From Apple's guidance: Liquid Glass forms a layer for controls and
navigation that floats above the content.

- The tab bar, navigation bar, toolbars, sheets, menus and alerts get it
  from the system. Don't set backgrounds on them.
- Custom glass is allowed in exactly four places: the Writer bar in the
  script editor, the teleprompter controls, the filming controls, and the
  room's next-step bar. Use the `studioGlass()` modifier from the design
  system, which uses `glassEffect` on iOS 26 and later and a solid surface
  on iOS 17 and 18 and under Reduce Transparency.
- Use `.clear` glass only over the live camera. Use `.regular` elsewhere.
- Never put glass on cards, charts, rows, badges or text blocks. Never stack
  glass on glass. Put neighboring glass controls in one
  `GlassEffectContainer`.

### 6. Every number explains itself

- Lead with a sentence, then the chart, then the detail: "Views are up 1,240
  since December 8", then the line. Code writes the sentence from real
  captures. It never says why unless a labeled insight does.
- Every YouTube number has an "as of" time within reach.
- Charts plot real captures only, with a visible point for each capture.
- Compare the creator with their own past. No industry averages, no
  invented benchmarks, no new ratios or scores.
- Kind wording. A dip is "down 80 since Tuesday", never "poor" or "failing".

### 7. Every insight ends in a step

An insight shows, in this order: what (the message), why (the evidence), and
one next step that does something in the app. If there is no honest next
step, it is shown as context and has no button.

### 8. Motion explains, haptics confirm

| Moment                             | Motion                                        | Haptic                 |
| ---------------------------------- | --------------------------------------------- | ---------------------- |
| Open a video, script or idea       | Zoom from the tapped row (iOS 18+), else push | none                   |
| A stage changes                    | The Stage Track fills to the new stage        | `.selection`           |
| Something is saved, accepted, done | The control settles into its done state       | `.success`             |
| A number refreshes                 | `.contentTransition(.numericText())`          | none                   |
| Scrub a chart                      | The marker follows the finger                 | `.selection` per point |
| Drag a card                        | The card lifts                                | `.impact(.light)`      |
| Something fails                    | No shake. The message fades in                | `.error`               |

- Nothing loops except presence ("Writer is drafting…").
- Nothing animates on first appearance except the hero, once.
- Under Reduce Motion every row becomes a cross-fade. Haptics stay.

### 9. States are designed

- **Loading:** a skeleton with the shape of the real layout, only after
  200 ms, and only when nothing is cached. A spinner is only for a button
  that is working.
- **Empty:** says what goes here and offers the action that fills it. The
  symbol is `textMuted`.
- **Error:** what happened, what is still safe, and Retry. Content that
  already loaded stays.
- **Sample data:** always says "Sample" next to the number.

### 10. Native first

- Standard controls before custom ones. Standard placement before clever.
- Large titles on the five tab roots, inline titles deeper in.
- Search with `.searchable`. Filters in a toolbar menu.
- The first items in a context menu match the row's swipe actions.
- Short tasks open in a sheet with detents. Long work pushes.
- Destructive actions confirm, with the dialog attached to its control.

## Appearance

CreatorOS stays **dark-only**. That's a product decision, not a gap: the
background, the camera tools and the teleprompter are designed for it. Don't
add light variants unless prompt 63 is run on purpose. The other system
settings are fully respected: Dynamic Type to AX5, Bold Text, Increase
Contrast, Reduce Transparency, Reduce Motion, VoiceOver, Voice Control and
the system's Liquid Glass setting.

## Definition of done (every prompt from 42 on)

Report each line honestly: done, not done, or couldn't check here.

1. **Say first** what will change and which files.
2. **Build** with no errors and no new warnings.
3. **Tests:** run the unit tests that cover what changed, and add tests for
   any new rule or data path. If one fails, fix it and re-run only that one
   until it passes. Never weaken a test to make it pass.
4. **Look at it.** Render previews for: loaded, empty, loading, error, no
   channel, and no Apple Intelligence, wherever those states apply.
5. **Accessibility:** previews at default size and AX5, then Reduce Motion,
   Reduce Transparency and Increase Contrast. Check VoiceOver order.
6. **Two systems:** check an iOS 26 or later Simulator, and an iOS 17 or 18
   one if it is installed. If it isn't, say so.
7. **Nothing lost:** sign-in, sync, offline edits, honesty labels and
   existing features still work. If something was removed, say what.
8. **Real data only.** No new sample number can reach a signed-in user.
9. Update `STATUS.md`, commit with a clear message, and stop.
