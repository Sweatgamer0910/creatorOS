# CreatorOS iOS: audit, design direction and premium roadmap

December 22, 2026. Based on reading the Swift code on `ios-shell` at commit
`afff358`, not on `CLAUDE.md` or `STATUS.md`. **The app was not built or run
for this audit**, so anything about how a screen looks or performs comes
from the code and earlier notes, and should be confirmed in the Simulator.

- The design rules that came out of this: `DESIGN.md`
- The work, ready to paste into Xcode: `PROMPTS.md`, Part 4 (42 to 63)

## The short version

The engineering is in good shape: typed models, one API protocol, an offline
store with a queue, honest AI labels, tested rules and AA contrast. What
keeps it from feeling premium is mostly not decoration:

1. **The main path is broken.** You can't create a script, put a video in
   the Pipeline, or set a due date on the phone. Home's Next Up, reminders
   and the widget need all three.
2. **Everything is equally loud.** Home can show five or more cards of the
   same weight, each with an amber label. Five title ideas mean five amber
   buttons.
3. **Numbers and advice are dead ends.** Next Up, the health score, channel
   stats and every insight can't be tapped. No chart can be touched.
4. **It uses few recent iOS conventions.** No large titles, search,
   skeletons, sheet detents, zoom transitions or keyboard toolbar.

So the order is: fix the path (P0), set one system, rebuild each screen
around one question (P1), then finish it (P2).

---

# 1. Architecture audit

| #   | Area                  | What the code does                                                                                                                                                                                  |
| --- | --------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | Languages, frameworks | Swift and SwiftUI, iOS 17 target. SwiftData, Swift Charts, AVFoundation, Vision, Speech, Foundation Models, WidgetKit, App Intents, MetricKit. No third-party packages.                             |
| 2   | SwiftUI and UIKit     | SwiftUI throughout. UIKit only for the web view, camera preview, lock window, haptics and share extension host.                                                                                     |
| 3   | Entry point           | `CreatorOSApp` puts the API, local store and team engine in the environment, then `ContentView`. Forced dark, amber tint.                                                                           |
| 4   | Navigation            | `ContentView` holds a five-tab `TabView`. `TabScreen` gives each tab its stack, title and the Settings button. Settings, sign-in and first run are modals.                                          |
| 5   | Screens               | Mapped in section 2.                                                                                                                                                                                |
| 6   | Reusable components   | `Components`, `TeamComponents`, `SyncComponents`, `ScoreRing`, `Sparkline`, `StageChip`, `ConnectChannelCard`.                                                                                      |
| 7   | Tokens                | `Theme`: palette, spacing, radius, font, motion, tint. Well followed. Missing: section titles, a writing font, a glass style, grouped rows.                                                         |
| 8   | State                 | `@Observable` main-actor models per feature, services in the environment, `@AppStorage` for small preferences.                                                                                      |
| 9   | Networking            | `CreatorAPI` protocol: `MockCreatorAPI`, `LiveCreatorAPI`, and `CachedCreatorAPI` in front with a queue of unsent edits.                                                                            |
| 10  | Sign-in, session      | `AuthSession`, `AuthClient`, Keychain `TokenStore`. Native email. Google and Discord through `ASWebAuthenticationSession`. A 401 signs out and keeps unsent work.                                   |
| 11  | Backend               | `/api/v1` on creatoros.onl, on the web repo's `main`. A contract test locks the shapes.                                                                                                             |
| 12  | Data models           | `Models.swift` (1,006 lines) mirrors the server. Rooms, contributions, handoffs and memory included.                                                                                                |
| 13  | Loading, error, empty | Error and empty states are good, with retry. Loading is a bare `ProgressView` (23 uses in 21 files). No skeletons.                                                                                  |
| 14  | Image and video       | Native capture, import from Photos, takes on device, on-device transcription, thumbnail check. No upload.                                                                                           |
| 15  | Animation             | Two motion tokens, Reduce Motion respected. No connected transitions, number transitions or symbol effects.                                                                                         |
| 16  | Accessibility         | A real strength: AX5 layouts, labels, Reduce Transparency, AA contrast on every surface. Missing: audio graphs.                                                                                     |
| 17  | Performance           | Earlier profiling (STATUS.md): cached content first, lists smooth at 400 ideas. Launch under one second still needs a real iPhone. The largest risk in this plan is typing in one long script page. |
| 18  | Technical debt        | Stale docs, a 1,006-line models file, the leftover web shell (`WebShell`, 506 lines) for a few account pages, no UI tests, no privacy manifest yet (prompts 40 and 41).                             |

**Documentation that was wrong.** `CLAUDE.md` still called the app a shell
around the website. `STATUS.md` said the API and tests don't exist. The
Pipeline's empty state says saving an idea starts a card there, and it
doesn't. The two docs are corrected alongside this plan. The empty state is
part of prompt 42.

---

# 2. Every screen

**Home** (`Features/Home`)

- Purpose: tell the creator what matters today.
- Does: standup, ready-to-film count, health score, next up, channel stats, break banner, week-after questions.
- Design: a column of equal cards, each with an amber mono label.
- Depends on: `StandupCard`, `ReadyToFilmCard`, `ScoreRing`, `Sparkline`; pipeline, rooms, scripts, dashboard, health score.
- Problems: no clear first thing. Next Up, health and stats can't be tapped. On a real account, Next Up is always empty because nothing sets due dates. It doesn't know who you are, though `/me` exists.
- Opportunity: one hero video, one button. Prompt 47.

**Ideas** (`Features/IdeaLab`)

- Purpose: capture and organize ideas.
- Does: quick capture, edit sheet, series and episodes, swipe to delete, Open Video Room.
- Depends on: `IdeaRows`, `IdeaEditorSheet`; ideas, series, rooms.
- Problems: no search, sort or filter. You can't see which ideas are in progress. A tap edits, and the room is hidden in a swipe. No way to start a script.
- Opportunity: the fastest capture, and the room as the video's home. Prompts 42 and 54.

**Scripts** (`Features/ScriptStudio/ScriptStudioView`)

- Purpose: find and continue a script.
- Does: lists scripts.
- Depends on: scripts, local store.
- Problems: can't create, search, sort, share or delete. The empty state sends you to the web.
- Opportunity: a library grouped by progress. Prompts 42 and 51.

**Script editor** (`ScriptEditorView`, `Tools`, `WriterMargin`)

- Purpose: write.
- Does: four sections, autosave, complete marks, focus mode, tools, Writer drafts, version history.
- Depends on: `ScriptSectionCard`, `WriterMargin`, `ScriptToolsModel`, `WriterModel`; scripts, contributions, versions on device.
- Problems: four stacked boxes with a toggle and AI controls in each. No keyboard toolbar, undo button or export. The teleprompter button is at the bottom of everything.
- Opportunity: a page, plus one Writer bar. Prompts 52 and 53.

**Teleprompter** (`Features/Teleprompter`)

- Purpose: read the script aloud.
- Does: scroll, speed, size, mirror, keeps the screen awake.
- Depends on: `TeleprompterModel`; the script.
- Problems: controls stay in the way, no time remaining.
- Opportunity: prompt 59.

**Pipeline** (`Features/Pipeline`)

- Purpose: where every video stands.
- Does: five sideways columns, drag, Move to…, links.
- Depends on: `PipelineCard`; pipeline, rooms.
- Problems: one column at a time, so no overview. Can't add, date or remove a card, or pull to refresh. Overdue is amber here and red elsewhere. Three link chips on every card.
- Opportunity: a stage bar and a Schedule view. Prompts 42, 43 and 55.

**Video Room** (`Features/VideoRoom`)

- Purpose: one place per video.
- Does: stage strip, brief, notes, script, packaging, shot list, filming, activity.
- Depends on: `RoomOverview`, `PackagingSection`, `FilmingSection`, `ContributionCard`; room, contributions, handoffs, script, takes.
- Problems: one long scroll of six equal sections. Start Filming is near the bottom. Doesn't say what's next.
- Opportunity: status rows and a next-step bar. Prompt 56.

**Filming** (`Features/Filming`)

- Purpose: record takes while reading.
- Does: camera, prompter band, mic picker, framing, volume and AirPods control.
- Depends on: `CaptureEngine`, `FilmingModel`, `TakeLibrary`.
- Problems: no countdown. Keep, check or retake happens after leaving.
- Opportunity: prompt 59. Needs a real iPhone to test.

**Take Check** (`Features/TakeCheck`)

- Purpose: did I say the script?
- Does: on-device transcript, skipped lines, ad-libs, pace, pauses.
- Depends on: `TakeAlignment`, `TakeTranscriber`; script, take.
- Problems: a long report; the video and findings feel separate.
- Opportunity: one timeline. Prompt 59.

**Coach** (`Features/Coach`; the tab says Coach, the screen says The Analyst)

- Purpose: what's working and what to try.
- Does: published videos, labeled insights.
- Depends on: `InsightCard`, `InsightBadge`; insights, published videos.
- Problems: two names for one place. Insights can't be tapped, have no next step and can't be tracked. No priority.
- Opportunity: advice that leads somewhere. Prompt 48.

**Video analysis** (`VideoAnalysisView`)

- Purpose: how one video did against your own.
- Does: first-7-days comparison, chart, lessons.
- Depends on: `VideoAnalysisModel`, `AnalystTask`; daily captures.
- Problems: a 120 pt static chart and many caption paragraphs. Every lesson has its own amber button.
- Opportunity: prompts 49 and 50.

**Channel analytics**

- Doesn't exist as a screen, only as sparklines on Home. New in prompt 49.

**Channel Memory** (`Features/ChannelMemory`)

- Purpose: what the team knows about the channel.
- Does: list, editor, interview.
- Problems: swipe to delete has no confirmation. It sits inside Settings.
- Opportunity: prompts 45, 57 and 58.

**Settings and sign-in** (`Features/Settings`, `Features/SignIn`)

- Purpose: account and preferences.
- Does: app lock, reminders, break, memory, Labs, account, diagnostics, email and web sign-in.
- Depends on: `AuthSession`, `AppLock`, `Reminders`.
- Problems: the account is near the bottom and doesn't say who is signed in. Long footers.
- Opportunity: prompts 57 and 58.

**First run, lock screen, launch** (`FirstRun`, `AppLock`, `ShellViews`)

- Purpose: a first impression, and privacy.
- Problems: first run describes the app instead of using it.
- Opportunity: type a real idea on page one. Prompt 58.

**Widget, share extension, Siri**

- Purpose: CreatorOS outside the app.
- Problems: Home Screen widgets only, with amber labels. The app icon is soft, has rounded corners baked in, and has no dark or tinted version.
- Opportunity: prompt 60.

---

# 3. What the research says

For each principle: what it is, why it helps, where it belongs, and how.

**Explain the number.** Gentler Streak's team says statistics "are just
numbers. Without knowing how to interpret them, they are meaningless"
([Apple](https://developer.apple.com/news/?id=3m0ht22s)). It compares you
with your own history, and guides instead of pushing.
Where: Home, Growth, channel detail, video analysis.
How: a code-written sentence above each chart, and the creator's own past as the only comparison.

**Hide complexity until it's needed.** Moonlitt aims to simplify complexity
"through a thoughtful interface and spot-on interactions"
([Apple](https://developer.apple.com/news/?id=v1nphz91)). Moises shows a
basic layer first and depth on request
([Apple](https://developer.apple.com/articles/moises/)).
Where: the editor, the Video Room, Settings, method notes.
How: status rows that open, one Writer bar, notes behind an info button.

**Make a powerful tool approachable.** Play won Apple's 2025 design award
for "incredibly approachable prototyping" in a sophisticated tool
([Apple](https://developer.apple.com/design/awards/2025/)).
Where: the path from idea to published.
How: `NextStep`, one tested rule that names the next real action.

**Glass is a layer for controls.** Apple says to keep Liquid Glass out of
the content layer and use custom glass sparingly
([Materials](https://developer.apple.com/design/human-interface-guidelines/materials)).
System bars adopt it by themselves, and custom bar backgrounds should go
([Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)).
Where: system bars, and four floating controls.
How: `studioGlass()`, with a solid version for iOS 17, 18 and Reduce Transparency.

**Charts reveal detail gradually.** Lead with a headline, keep the chart
simple, let people explore, and keep small and large versions consistent
([Charting data](https://developer.apple.com/design/human-interface-guidelines/charting-data)).
Where: Home sparkline to channel detail to one day.
How: `chartXSelection`, plus an audio graph through `accessibilityChartDescriptor`.

**Continuity.** A screen that grows from what you tapped keeps your place.
Where: opening an idea, script, card or video.
How: `matchedTransitionSource` with the zoom transition on iOS 18, a push otherwise.

**Native navigation, sheets and menus.** Large titles, search, detents and
menus that match swipe actions need no learning.
Where: every tab. How: prompt 45.

**Type and layout before boxes.** Fewer surfaces and clearer text sizes do
more than more cards.
Where: every list. How: `SectionHeader`, `RowGroup`, `Theme.Font.writing`.

**Haptics confirm, motion explains.** Where: the table in `DESIGN.md`, rule 8.
How: `sensoryFeedback` fired by the real result, not the tap.

**States are part of the design.** Skeletons shaped like the real layout,
and empty states that offer the action. Where: every loading screen. How: prompt 46.

**Appearance and adaptability.** Dark-only stays, because it is an existing
product rule and the filming tools rely on it. Light is optional prompt 63.
Layouts already adapt to AX5 and must keep doing so.

---

# 4. Design direction: Studio

Dark, quiet, one light on the thing you're working on. Three signatures make
it recognizable without decoration: the **Stage Track**, **one amber
action**, and **two voices** (New York for the creator's words, SF Pro for
the app). Full rules in `DESIGN.md`.

**What the brief asked for that this plan changes, and why**

- **Light appearance:** dark-only is a product rule. Prompt 63 changes it if you want to.
- **Long time ranges:** 30 days at most, because stored YouTube data is deleted after 30 days under YouTube's policy.
- **"Why" in analytics:** YouTube's numbers show what happened, not why. A reason appears only as a labeled Hypothesis.
- **Platform-specific metrics:** YouTube only. No other platform is connected.
- **Conversation history:** replaced by a history of advice you tried, because the Coach isn't a chat.

---

# 5. Roadmap

Type: **V** visual and interaction, **A** architecture or data, **V+A** both.
Complexity: S (one sitting), M, L (expect a few rounds). Paths are under
`CreatorOS/`. Full acceptance criteria are the "Done when" lines in
`PROMPTS.md`; the line here is the short version.

## P0: essential

### 42. Start a video and its script on the phone

**Type:** A · **Complexity:** L

- **Now:** Ideas can be created. Scripts and pipeline cards can't.
- **Proposed:** Create both, offline too, linked to one room.
- **Why:** A new user gets stuck after their first idea.
- **Screens:** Ideas, Scripts, Pipeline, Video Room
- **Files:** Services/CreatorAPI, LiveCreatorAPI, Store/CachedCreatorAPI, Store/LocalStore, Team/TeamDesk, Features/IdeaLab, ScriptStudio, Pipeline, VideoRoom
- **Depends on:** None. The routes are live.
- **Risk:** Duplicate cards, or links lost when a local id becomes a server id.
- **Accepted when:** Idea to script to card works in airplane mode and syncs once.

### 43. Due dates you can set

**Type:** A · **Complexity:** M

- **Now:** Shown in four places, settable in none.
- **Proposed:** One date sheet, used everywhere.
- **Why:** Home, reminders and the widget are empty without dates.
- **Screens:** Home, Pipeline, Video Room, widget
- **Files:** Models, Services/Reminders, WidgetSync, Store, Features/Pipeline, VideoRoom
- **Depends on:** PR 16 merged and deployed; 42.
- **Risk:** Off by a day across time zones; a cleared date not being sent.
- **Accepted when:** Set, change and clear works offline and shows everywhere.

## P1: major visual and interaction work

### 44. The Studio design system

**Type:** V · **Complexity:** M

- **Now:** Good tokens, but an amber label on every section and one card per item.
- **Proposed:** Stage Track, SectionHeader, RowGroup, writing font, studioGlass, quieter badges.
- **Why:** Every later prompt builds on it.
- **Screens:** All
- **Files:** DesignSystem/\*, files that use Eyebrow
- **Depends on:** None
- **Risk:** A wide change; the badge must stay readable.
- **Accepted when:** No screen uses Eyebrow; the gallery shows everything at AX5.

### 45. Navigation and Liquid Glass

**Type:** V · **Complexity:** M

- **Now:** Inline titles, no search, default sheets.
- **Proposed:** Large titles, a tab bar that minimizes, detents, attached dialogs, Growth tab name.
- **Why:** It should feel native before it feels custom.
- **Screens:** All
- **Files:** ContentView, Features/Tabs/\*, sheets
- **Depends on:** 44
- **Risk:** Reminders open tabs by raw value, so the raw value stays.
- **Accepted when:** Text is readable under every bar in every setting.

### 46. Loading, motion and haptics

**Type:** V · **Complexity:** M

- **Now:** 23 spinners, no connected motion.
- **Proposed:** Skeletons, zoom, number transitions, one haptics table.
- **Why:** Continuity and speed people can feel.
- **Screens:** All
- **Files:** DesignSystem, Services/Haptics, list screens
- **Depends on:** 44
- **Risk:** Skeleton flashes; anything that looks like fake data.
- **Accepted when:** No spinner with cached data; Reduce Motion works.

### 47. Home command center

**Type:** V+A · **Complexity:** L

- **Now:** Five or more equal cards.
- **Proposed:** A hero video with its next step, then Today, Ready, Channel, one insight.
- **Why:** It answers what to do next.
- **Screens:** Home
- **Files:** Features/Home/\*, new NextStep, Services/CreatorAPI (/me)
- **Depends on:** 42, 43, 44
- **Risk:** Hiding something useful; a wrong next step.
- **Accepted when:** Hero, button and one Today row fit without scrolling.

### 48. Growth advisor

**Type:** V+A · **Complexity:** L

- **Now:** A feed with nothing to tap.
- **Proposed:** Ordered advice, a next step, and Trying, Done or Not for Me.
- **Why:** Advice matters only if it leads to action.
- **Screens:** Growth
- **Files:** Features/Coach/\*, a small on-device log
- **Depends on:** 44, 45
- **Risk:** Implying that an action caused a result.
- **Accepted when:** Every insight opens; every button does something real.

### 49. Channel detail charts

**Type:** V+A · **Complexity:** M

- **Now:** Sparklines only.
- **Proposed:** Scrub, metrics, 7, 14 and 30 days, publish markers.
- **Why:** See what changed and when.
- **Screens:** New screen, from Home and Growth
- **Files:** Features/Growth/ChannelDetailView, DesignSystem/Sparkline
- **Depends on:** 44
- **Risk:** Few captures on a new account; drawing across gaps.
- **Accepted when:** Only real captures, readable by VoiceOver.

### 50. Video analysis

**Type:** V · **Complexity:** M

- **Now:** A small static chart and long notes.
- **Proposed:** Comparison in words first, two bars, one lesson at a time.
- **Why:** The answer comes before the method.
- **Screens:** Video analysis
- **Files:** Features/Coach/VideoAnalysisView
- **Depends on:** 49
- **Risk:** Dropping a caveat that matters.
- **Accepted when:** Every caveat is still reachable; honesty tests pass.

### 51. Script library

**Type:** V+A · **Complexity:** M

- **Now:** A flat list.
- **Proposed:** Groups, search, sort, share, duplicate, delete.
- **Why:** Finding work gets slow after ten scripts.
- **Screens:** Scripts
- **Files:** Features/ScriptStudio/ScriptStudioView and Model, API layers
- **Depends on:** 42, 44
- **Risk:** Deleting a script that a card links to.
- **Accepted when:** Instant search with 150 scripts.

### 52. The writing page

**Type:** V · **Complexity:** L

- **Now:** Four boxes with controls between.
- **Proposed:** One page, writing font, keyboard bar, undo.
- **Why:** This is where creators spend the most time.
- **Screens:** Script editor
- **Files:** ScriptEditorView, ScriptSectionCard, ScriptEditorModel
- **Depends on:** 44, 47 for NextStep
- **Risk:** Typing lag, cursor jumps, losing text selection.
- **Accepted when:** 3,000 words stay smooth; nothing is lost.

### 53. Writer bar and proposals

**Type:** V · **Complexity:** L

- **Now:** AI controls four times; an amber button per proposal.
- **Proposed:** One bar; drafts in place; one proposal at a time.
- **Why:** AI should feel like a co-writer, not clutter.
- **Screens:** Editor, Packaging, video analysis
- **Files:** WriterMargin, WriterModel, DesignSystem/TeamComponents, PackagingSection
- **Depends on:** 52
- **Risk:** Making a draft look like the creator's text.
- **Accepted when:** Never two amber buttons; nothing changes before Accept.

### 54. Ideas

**Type:** V · **Complexity:** M

- **Now:** Capture and a list.
- **Proposed:** Search, filters, stage, tap to open the room.
- **Why:** Ideas become videos, not a pile.
- **Screens:** Ideas
- **Files:** Features/IdeaLab/\*
- **Depends on:** 42, 44
- **Risk:** People used to tapping to edit.
- **Accepted when:** Saved within two taps of opening the tab.

### 55. Pipeline

**Type:** V · **Complexity:** L

- **Now:** One column at a time.
- **Proposed:** Stage counts, Schedule view, undo, remove.
- **Why:** You can plan only what you can see.
- **Screens:** Pipeline
- **Files:** Features/Pipeline/\*
- **Depends on:** 42, 43, 47 for NextStep
- **Risk:** Drag and paging fighting each other.
- **Accepted when:** All five counts visible; a move takes one gesture.

### 56. Video Room

**Type:** V · **Complexity:** L

- **Now:** Six equal sections in one scroll.
- **Proposed:** Status rows, the current section open, a next-step bar.
- **Why:** The room should say what's next.
- **Screens:** Video Room
- **Files:** Features/VideoRoom/\*
- **Depends on:** 44, 47, 53
- **Risk:** Making a feature harder to find.
- **Accepted when:** The next step is visible in every stage.

### 57. Settings and account

**Type:** V+A · **Complexity:** M

- **Now:** App Lock first, account near last.
- **Proposed:** Account first, with who you are and YouTube status.
- **Why:** It's what people expect from iOS.
- **Screens:** Settings
- **Files:** Features/Settings/\*, AuthSession
- **Depends on:** 47 for /me
- **Risk:** Account deletion must stay easy to reach (Apple requires it).
- **Accepted when:** Deletion in three taps or fewer.

## P2: premium polish

### 58. First run and sign-in

**Type:** V · **Complexity:** M

- **Now:** Four pages that describe the app.
- **Proposed:** Type a real idea on page one.
- **Why:** People believe what they use.
- **Screens:** First run, sign-in, interview
- **Files:** Features/FirstRun, SignIn, ChannelMemory
- **Depends on:** 42, 47
- **Risk:** Losing the idea during sign-in.
- **Accepted when:** Skip in two taps; the idea survives sign-in.

### 59. Filming, Teleprompter, Take Check

**Type:** V · **Complexity:** L

- **Now:** Works, with busy controls.
- **Proposed:** Clear glass, countdown, keep or retake in place, one timeline.
- **Why:** It's the reason to install the app.
- **Screens:** Filming, Teleprompter, Take Check
- **Files:** Features/Filming, Teleprompter, TakeCheck
- **Depends on:** 44
- **Risk:** Can't be fully tested in the Simulator.
- **Accepted when:** Usable at arm's length and over bright scenes.

### 60. Widgets, Lock Screen, app icon

**Type:** V · **Complexity:** M

- **Now:** Two Home Screen sizes and a soft icon.
- **Proposed:** Lock Screen sizes, tinted styles, a proper icon.
- **Why:** It's what people see most often.
- **Screens:** Widget, icon
- **Files:** CreatorOSWidget/\*, Assets
- **Depends on:** 43, 44. The icon needs artwork.
- **Risk:** App Group on a real iPhone with a free account.
- **Accepted when:** Previews for every size and state.

### 61. The premium pass

**Type:** V · **Complexity:** M

- **Now:** Accessibility was audited before this redesign.
- **Proposed:** Check every screen against DESIGN.md, then fix.
- **Why:** Quality is what's left after the last 10 percent.
- **Screens:** All
- **Files:** All
- **Depends on:** 42 to 60
- **Risk:** Scope growth.
- **Accepted when:** An empty list, or a reason for each item left.

## P3: experiments

### 62. Ask the Analyst

**Type:** A · **Complexity:** M

- **Now:** No free questions.
- **Proposed:** One question, one labeled answer.
- **Why:** Useful, if it stays honest.
- **Screens:** Channel detail, video analysis
- **Files:** Services/Team, Labs
- **Depends on:** 49, 50
- **Risk:** A small model sounding surer than the data.
- **Accepted when:** Off by default; says so when the data can't answer.

### 63. Light appearance

**Type:** V · **Complexity:** L

- **Now:** Dark-only by rule.
- **Proposed:** Dynamic colors, and a setting.
- **Why:** Some people need light mode outdoors.
- **Screens:** All
- **Files:** Theme, every preview, widget
- **Depends on:** 61, and your decision
- **Risk:** Doubles visual testing.
- **Accepted when:** Contrast passes in both.

---

# 6. What this plan protects

- Sign-in, sync and every existing route. Nothing is removed from the API.
- Honest labels, real captures only, no custom scores from YouTube data.
- No third-party packages, no paid services.
- iOS 17 keeps working. New effects sit behind availability checks.
- Prompts 1 to 41 are unchanged. 40 and 41 run after 61, because
  screenshots and UI tests depend on the final design.
