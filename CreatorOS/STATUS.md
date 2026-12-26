# CreatorOS iOS: where things stand

Written December 11, 2026, and extended as prompts were built.

> **Checked against the code on December 22, 2026.** Prompts 1 to 39 are
> built. Sections 2, 3 and 5 below are out of date where they say the
> `/api/v1` routes, team routes, tests, version history or offline storage
> don't exist: all of them do now. Prompts 40 and 41 are done too. For the
> current problems and the plan, read `docs/PREMIUM_PLAN.md`.

## The short version

- Prompts 1 to 39 are built. The last recorded build had
  no warnings, and every preview rendered.
- Signed in, the app is wired to real data through `/api/v1`, with an
  offline store in front (not yet walked through on a real account). Signed out, it keeps your work on this iPhone.
- Prompt 42 is built: a saved idea gets its pipeline card, and a script can
  be started from an idea, a room or the Scripts tab, offline too.
- Prompt 43 is built: due dates can be set, changed and removed from a
  pipeline card, the Video Room header and Home, offline too.
- Prompt 44 is built: the design system matches DESIGN.md (Stage Track,
  section headers, New York for the creator's words, glass, row groups,
  quiet buttons and badges). Screens haven't been redesigned yet.
- Prompt 45 is built: the app uses the system's Liquid Glass bars and
  sheets instead of working around them. Coach is now **Growth**; tapping
  the current tab again goes back to its root, then to the top.
- Prompt 46 is built: loading shows a skeleton of the real layout (never
  for cached data), videos, scripts and rooms zoom open from their row on
  iOS 18+, numbers roll when they refresh, and every haptic matches the
  table in DESIGN.md.
- Prompt 47 is built: Home answers one question, "What should I do
  next?": the next video with one amber button for its real next step,
  then Today, Ready to Film, the channel and one Growth insight.
- Prompt 48 is built: Growth is prioritized advice that leads somewhere.
  One sentence from real captures, then Try Next (best supported first),
  each insight opening a detail with one real next step, and progress
  (Trying, Done, Not for Me) kept on this iPhone.
- Prompt 49 is built: channel detail, opened from Home's "Your Channel"
  and Growth's chart. Views, Subscribers or Videos over 7, 14 or 30 days
  of real captures, with scrubbing, publish days and a table.
- Prompt 50 is built: the Analyst's read of a video leads with the
  first-7-days comparison in words and two bars on one scale, then the
  captures chart, lessons one at a time, and links to the room and a new
  idea. The method sits behind "How This Is Worked Out".
- Prompt 51 is built: Scripts is a library. It's grouped into Writing,
  Ready and Filmed, searchable across every section with the matching
  line shown, and sorted from a remembered menu. Each row has Open Room,
  Teleprompter, Share (plain text or Markdown), Duplicate and Delete.
- **Ask About This (Labs, off by default):** on a video's analysis and
  on channel detail, three suggested questions that code picks from what
  the numbers can answer, plus a text field. Code works out the answer;
  the on-device Analyst only rewords it. Each answer is one labeled card
  with its evidence, one next step and Save to Memory. When the numbers
  can't answer, it says so and says what would. The last ten questions
  per video (and for the channel) stay on this iPhone.
- Prompt 60 is built: the widgets are rebuilt around the Stage Track:
  the title, when it's due and the next step, the same video Home leads
  with. Tapping opens that video's room. There are Lock Screen widgets
  (rectangular, inline, and a circular ready-to-film gauge), tinted and
  clear Home Screens read without color, and the medium widget has Add
  Idea, which opens quick capture. `docs/APP_ICON.md` lists what the new
  icon needs.
- Prompt 59 is built: the filming screens work at arm's length. The
  camera's controls are clear glass in one container, with a countdown
  (off, 3 or 10 seconds) and Keep, Check or Retake after each take, all
  without leaving the camera. The teleprompter folds to one pause button
  while reading, eases to a stop, and shows an estimated time left. Take
  Check has one timeline of shaped marks under the player.
- Prompt 58 is built: the first minute shows the product. Page one asks
  "What's your next video about?" and saves a real idea whose Stage Track
  draws itself in; page two is sign in or keep going, each saying exactly
  what it means; page three, signed in only, is YouTube. It ends on Home
  with that idea as the hero, and the Channel Memory interview is a row
  there. Skipping everything is two taps.
- Prompt 57 is built: Settings reads like Apple's. The account comes
  first (photo, name and email from `GET /me`, or Sign In), opening an
  Account screen with YouTube's status, Sign Out and Delete Account.
  Then Channel Memory, Notifications (with a reminder time and the next
  three reminders), Break, App Lock and About. Signed out, "Delete Data on
  This iPhone" replaces the old Delete Account web button.
- Prompt 56 is built: the Video Room answers "what does this video need
  now?". A header with the title, Stage Track and due date; one line when
  a teammate is waiting on you; six section rows with real statuses, the
  stage's own section open in place; and the next step in a glass bar at
  the bottom, the room's one amber button, in every stage.
- Prompt 55 is built: the Pipeline shows the whole picture. A stage bar
  on top has all five stages with their counts, follows the board as it
  pages, and jumps to a stage on tap. A Schedule layout lists every video
  still to come by date (Overdue, This Week, Next Week, Later, No Date).
  Cards open their room and say what's missing ("Needs an intro"). Moves
  can be undone for 5 seconds, and Remove from Pipeline keeps the idea,
  script and room.
- Prompt 54 is built: Ideas is the fastest way to save a video idea.
  The capture bar sits at the bottom and Return saves and keeps the
  cursor. A pasted link becomes a research note on the video's room, not
  the title. Rows show one line of notes, the series and episode, and a
  Stage Track once the video has started. Search, filters, sorts and
  series screens with progress are in, and tapping an idea opens its
  Video Room.
- Prompt 53 is built: reviewing proposals. One Writer bar in glass at
  the bottom of the script page replaces the per-section menus. Drafts sit
  in place under their section, and only the first one waiting is amber.
  A shared `ProposalDeck` shows hooks, titles, thumbnail briefs and
  lessons one at a time, with Compare. Every Accept, Got It, Dismiss and
  Skip can be undone for 5 seconds, and the "why" opens in full on tap.
- Prompt 52 is built: the script editor is one continuous page to write
  on (no cards). While typing, everything but the words steps back and
  the keyboard bar carries previous/next section, Undo, Redo, Tools and
  Done. Saving is silent unless something needs attention, and a
  finished script ends with its video's next step.
- The native screens (Home, Ideas, Scripts, Pipeline, Growth and the Video
  Room) are the default for everyone. Settings → Labs only holds
  experimental features.
- Tabs, the Video Room, the script editor and two sheets were tapped
  through in the iOS 27.3 Simulator for prompt 45. Everything else was
  checked with builds, previews and scripted logic tests.

---

## 1. What's built

### The shell (prompts 1–4)

- iPhone-only, dark-only, amber tint.
- A native tab bar (Home, Ideas, Scripts, Pipeline, Coach), every tab a
  native screen. The website (in `WebShell`) only fills in what isn't
  native yet, such as Settings → Account.
- `WebShell` decides where every link goes: it stays in the app, opens a
  Safari sheet, or hands off to Mail or Phone. Google sign-in is sent out of
  the embedded web view, because Google blocks it there.
- A branded launch overlay, progress bar and offline screen.
- Face ID / passcode app lock, with a privacy shield when the app goes to
  the background.
- Design system: `Theme` tokens, `cardSurface()`, button styles, `Eyebrow`,
  `InsightBadge`, `EmptyStateView`, `ScoreRing`, `Sparkline`, `StageChip`
  and the team components.

### Native screens on mock data (prompts 5–9)

- **API layer:** a `CreatorAPI` protocol, plus `MockCreatorAPI` (sample
  data, kept in memory) and `LiveCreatorAPI` (real network calls).
- **Idea Lab:** list, quick capture, edit sheet, series with episode
  numbers, swipe to delete, and "Open Video Room".
- **Script Studio:** script list and an editor with Hook, Intro, Body and
  Outro sections; autosave; word count; estimated read time; per-section
  "mark complete"; focus mode; and "Open Room". (Version history isn't
  built yet.)
- **Teleprompter:** full screen, auto-scrolls, adjustable speed and text
  size (remembered), mirror mode, and keeps the screen awake.
- **Pipeline board:** five stage columns paged sideways. Drag cards between
  stages with haptics, or use "Move to…" (also offered to VoiceOver).
  Overdue due dates show in `danger` red, as everywhere else. Cards link to their room, idea and
  script. A move shows straight away and goes back if the save fails.
- **Home:** channel stats with sparklines, the Health Score ring (labeled),
  the "next up" card, and the Producer's standup at the top.
- **Coach / Analyst:** see the team section below.

### Native-only features (prompts 10–13)

- **Local reminders** for filming and publish due dates, worded by the
  Producer. Tapping one opens that video's room.
- **Share Extension:** "Save to CreatorOS Idea Lab" from YouTube or Safari.
  It saves through an App Group inbox that the app picks up.
- **Widgets:** "Next video" (small, medium, Lock Screen rectangular and
  inline) and "Ready to film" (Lock Screen circular). See prompt 60.
- **Siri / App Intents:** "Add a video idea".

### Live data and sign-in (prompts 14–15), written but with nothing to talk to

- `LiveCreatorAPI`: URLSession, ISO-8601 JSON, `Authorization: Bearer`, and
  the token kept in the Keychain. A 401 signs the user out safely.
- **Native sign-in:** email and password. Google and Discord go through
  `ASWebAuthenticationSession` and come back through a custom URL scheme.
- **Account section** in Settings, with Delete Account (Apple requires it in
  the app).

### The AI team (prompts 16–27)

- **Team data layer:** video rooms, contributions, handoffs, Channel Memory.
- **Team engine:** Apple Foundation Models on device, behind iOS 26 and
  availability checks. It fits each prompt into the model's context window,
  runs honesty checks (a Fact with no evidence becomes a Hypothesis at
  Exploratory confidence, and the model can't invent numbers), and has a
  mock engine for previews. Without Apple Intelligence,
  `TeamUnavailableView` appears and everything rules-based keeps working.
- **Contribution cards and presence pills** ("Writer is drafting…"), with
  text that streams in. Accept, edit or dismiss; nothing changes the
  creator's own text until they accept it.
- **Channel Memory:** a list, an editor, and a first-run interview.
- **Video Room:** a stage strip that stays in sync both ways with the
  Pipeline card, then Brief → Research notes → Script → Packaging → Shot
  list and filming → Activity. It opens the same way from Home, Ideas,
  Scripts, Pipeline and reminders.
- **Writer:** works in the margin of the script editor. It drafts one beat
  at a time and offers alternative hooks.
- **Researcher:** writes the brief and summarizes research notes.
- **Packager:** title and thumbnail options, plus a thumbnail check.
- **Director:** shot list and filming plan.
- **Producer:** the Home standup. It lists what's due, what's stuck (no
  change in 7 days) and what the team drafted since the last visit. Code
  builds the list; the model only phrases it.
- **Analyst** (replaced the Coach): YouTube's own numbers with an "as of"
  date. Compares views in the first 7 days with the user's average for
  their last 10 videos, using simple math only. Charts only plot real
  captures. Writes 1–3 labeled lessons the user can save to Channel Memory.
- **Filming:** the Director's "Start Filming" opens a native camera with the
  script as a translucent band under the front camera. It has a front/back
  switch, a microphone picker (built-in, wired, Bluetooth, USB-C) with a live
  level, a framing grid, and a blur/smudge hint before recording (a Vision
  check, labeled Hypothesis · Exploratory). Volume buttons and AirPods stem
  presses start and stop a take (iOS 17.2+). Takes are saved to the room
  with their length, and the user can import one from Photos. Only the
  "not available" state can be checked in the Simulator, because it has no
  camera. Recording needs a real iPhone.
- **Take Check:** tap a take to watch it and check it against the script.
  On iOS 26+ it's transcribed on this iPhone with `SpeechTranscriber`, then
  compared word by word in plain code (an edit-distance alignment, not the
  language model). It shows skipped lines, ad-libs, words per minute per
  section and pauses of 2 s or more, and every timestamp jumps the video
  there. You can mark the best take per section, and the Director can post
  a summary to the room as a Fact (Medium confidence, because transcripts
  mishear). The summary has counts, times and the script's own lines only.
  What was said, the transcript and the video stay on the iPhone; the
  transcript is cached next to the take. Older iOS versions and unsupported
  iPhones say that Take Check isn't available. The Simulator has no speech
  model, so only that state can be checked there.
- **Ready to film and Break mode:**
  - Home counts the videos that are ready to film against a target you set (1 to 10, kept on this iPhone). A video is ready when its room hasn't moved past Filming, its script has text with every written section marked complete, and the room has a shot list.
  - Rooms have no "shot list done" flag, so "has a shot list" is the signal used. A `shotListDone` field on rooms would make this exact.
  - Under target, the Producer adds one forward-looking line labeled Recommendation · Medium. It names the closest video and what finishing it would bring the count to.
  - Break mode (Settings > Break, 1 to 30 days, kept on this iPhone) skips reminders for break days, holds the standup's Due and Stuck rows, and quiets the buffer line.
  - While on a break, Home shows "On a break until…". The break ends on its own. There are no streaks and no guilt wording, and a test checks the copy.
- **The Producer's week-after questions:**
  - Seven days after a video moves to Published, Home shows a card from the Producer with three questions: what worked, what you'd change next time, and how filming felt.
  - The questions are fixed text, so they work on every iPhone with no model call.
  - Each answer is saved word for word to Channel Memory as your own note (source "You", category Lesson). Blank answers are skipped.
  - "Not This One" means the Producer never asks about that video again. The card waits out a break.
  - It only asks 7 to 30 days after publishing, one video at a time, so videos published before the app was installed don't flood Home.
- **Without a YouTube channel:**
  - On Home, the health score and stats become one "Connect your channel to see this" card. Home now loads even if the health score or dashboard fails; only the Pipeline is required.
  - The Analyst shows the same kind of card instead of its videos and insights.
  - Ideas, scripts, rooms, filming and Take Check don't touch YouTube and work the same. Tests cover a mock account with no channel.
  - The connect button opens creatoros.onl in Safari, because Google blocks its sign-in inside the app's web view.
- **First run:**
  - After the launch screen, a first-time visitor sees four skippable pages: what CreatorOS does; Sign In or Continue Without an Account; connect YouTube (optional, opens creatoros.onl in Safari, and only offered when signed in); and the Channel Memory interview offer.
  - Starting the interview goes straight to its first question.
  - The offer shares its flag with the sign-in sheet, so the interview is offered only once.
  - People already signed in when this version arrives skip the first run.
  - Pages slide with Theme's premiumOut, or cross-fade under Reduce Motion.
  - The first run asks for no permissions. Notifications are requested from the Settings reminders toggle, and camera and microphone when Filming first starts.
- **Private Cloud Compute:** written, but switched off by a build flag (see
  section 4).

### Script Studio tools (December 2026)

Everything is under the editor's Tools menu (the wand). Each tool works
without AI, and the Writer adds to it when Apple Intelligence is ready.
Every rewrite is a proposal: the creator's text changes only on Accept.

- **Beat Outline:** every paragraph is a beat under its section. Drag to
  reorder, within a section or across sections. The text is rearranged in
  code and never reworded. VoiceOver users get Move Up and Move Down.
- **Flag Generic Lines:** rules find stock phrases, filler openers and
  repeated words, labeled Fact · High. "Cut the Opener" is a rules fix,
  and "Ask the Writer" proposes a rewrite of that line (`WriterTask.fixLine`).
- **Tighten This:** select text (iOS 18 and later). "Cut Filler (Rules)"
  removes filler words and wordy phrases with no AI, and "Ask the Writer"
  proposes a shorter version. On iOS 17, the Writer's "Tighten a
  Paragraph" menu is still there.
- **Match My Style:** code compares a section with the creator's past
  scripts (sentence length, contractions, "you", questions), labeled
  Fact · High. The Writer rewrites the section using excerpts from the two
  most recently edited past scripts: about 600 characters each at full
  size, less at smaller prompt levels. The examples guide voice only; a
  number copied from them still counts as made up. With fewer than two
  past scripts, the sheet explains what's needed.
- **Version History:** every save keeps a version on this iPhone, newest 50
  per script, saved off the main thread. Tap one to preview it, then
  Restore. The current text is kept as a version first. The account's
  versions are deleted on sign-out.

### Accessibility and performance pass (December 2026)

- **Accessibility audit, every screen:**
  - Dynamic Type checked at AX 5. Headers and badge rows stack instead of
    squeezing (`AdaptiveHStack`), and `InsightBadge` goes to two lines.
  - Contrast checked against the Theme palette (WCAG AA):
    - Tinted label fills went from 0.12 to `Theme.Tint.labelFill` (0.08).
    - Dismissed cards no longer dim to 0.6.
    - Teleprompter controls stay full strength under Increase Contrast.
  - Reduce Transparency gives solid backdrops in Filming and Pipeline.
  - Reduce Motion: buttons only dim (no scale), and banners fade.
- **Launch:** Home shows the creator's work from the local store first,
  then fills in channel numbers. It no longer waits for the network (or
  the 350 ms sample delay when signed out). `PerformanceMarks` puts a
  "Launch to first content" signpost in Instruments and MetricKit.
- **Profiled in the Simulator** (iPhone 17e, Release, xctrace):
  - Init to first content takes 0.26 to 2.2 s, and the system's part of
    launch before init takes 1.2 to 2.5 s. Both swing with load on the
    Mac. The app's own main-thread work is small. The biggest single
    item is opening the SwiftData store (`LocalStore.init`, about 33 to
    48 ms).
  - Scrolling, using a build with 400 ideas, 150 scripts and 200 cards
    (`PERF_SEED`, never in normal builds):
    - Scripts and Pipeline: no dropped frames.
    - Ideas: 1 long frame out of 1,165, worst 33 ms. A first run after
      install had 13, from cold caches.
  - Simulator numbers aren't device numbers, and the Hitches instrument
    doesn't run in the Simulator. The under-one-second launch goal still
    needs checking on a real iPhone: Instruments App Launch and Animation
    Hitches, plus MetricKit's daily launch histogram.
- **MetricKit:** `DiagnosticsLog` saves hang, crash and daily metric
  reports as JSON on the iPhone (newest 30) and logs a summary. Settings ›
  Diagnostics lists them, and each can be shared. No third-party
  analytics, and nothing is uploaded. Works on a device without the paid
  program. To test, use Xcode › Debug › Simulate MetricKit Payloads on a
  device.

### Start a video and its script (prompt 42)

- **Data:** `createScript(title:ideaID:)` (`POST /scripts`),
  `createContentItem(title:ideaID:scriptID:)` (`POST /pipeline`) and
  `linkContentItem(id:ideaID:scriptID:)` (`PATCH /pipeline/{id}` with
  `{link: {ideaId, scriptId}}`, both keys always sent, null to unlink) on
  `CreatorAPI` and all its implementations.
- **One place makes cards and scripts:** `TeamDesk+Videos.swift`. Saving an
  idea (Idea Lab, share sheet, Siri) opens its room through
  `TeamDesk.openRoom`, which also makes the card in the Idea stage and links
  it to the room. An idea never gets a second card or a second script: code
  looks for one linked to the idea or its room first, and two requests at
  the same moment share one.
- **Screens:** Start Script in the Video Room's script section and in an
  idea's context menu (Open Script once it has one), and a + in the Scripts
  tab with From an Idea or Blank Script. The editor opens with the cursor in
  the hook. Older ideas without a card get Add to Pipeline in their context
  menu. The Scripts empty state no longer sends people to the web.
- **Offline:** both creates use local ids and the outgoing queue. The queue
  now sends parents first (ideas, scripts, cards, rooms, then a room's
  contributions and handoffs), and a record whose link still points at an
  unsent local id waits for the next pass. When a local id becomes a server
  id, every link follows, including a room's `contentItemId` (missed
  before). A link to something deleted before it synced is dropped. Saves
  from a screen that still holds a local id land on the server record, and
  an open editor switches to the server id (its version history moves too).
  Scripts and cards made signed out join "Upload what you made".
- **Tests:** `VideoStartTests` (16): the airplane-mode walkthrough syncing
  once with no duplicates, id re-linking, sync order, waiting children,
  dropped links, the one-card and one-script rules, upload, and what the
  three requests send.
- **Not checked here:** the walkthrough by hand in the Simulator, and the
  routes against the real server.

### Due dates (prompt 43)

- **Data:** `setDueDate(id:to:)` in `CreatorAPI`, the mock, live and
  offline store. `PATCH /pipeline/{id}` with `{"dueDate": …}`; removing
  sends `"dueDate": null` explicitly (a custom `encode(to:)`, since
  synthesized Codable drops nil keys and the server would keep the old
  date). The queued update for a card now sends status and due date
  together in one PATCH (`updateContentItem(id:status:dueDate:)`), and a
  card made offline sends its date right after it's created. Last write
  wins: an edit queued on this phone overwrites a date changed on another
  device in the meantime.
- **Noon rule:** the chosen calendar day is stored at 12:00 in the
  creator's time zone (`DueDate.storedDate`), so it stays the same day
  across daylight-saving changes and nearby time zones.
- **One sheet:** `DueDateSheet`. Quick choices (Tomorrow, This Weekend,
  Next Week, each showing its day) above a graphical calendar, then
  Remove Date. Medium detent, large at accessibility text sizes. Next
  Week is the first working day after the coming weekend, whichever day
  the region starts its week on. Opened from the pipeline card (tap the
  date, or Set/Change Due Date in the context menu and VoiceOver
  actions), the Video Room header, and Home's Next Up (which offers the
  newest undated video when nothing is scheduled).
- **After a change** (`DueDateChange.apply`): a success haptic, reminders
  rescheduled, widget refreshed. The widget keeps its last health score
  when refreshed offline. If reminders are off, the sheet offers them
  once ever, inline; notification permission is asked only if that offer
  is tapped.
- **Overdue** is `danger` on the card, the room and Home (it was amber on
  the Pipeline).
- **Tests:** `DueDateTests` (19): noon on both 2026 change days, a
  47-hour gap that is still two days, nearby time zones, the quick
  choices, the 9 AM reminder on the stored day, the explicit null, the
  ISO date sent, one PATCH carrying status and date, offline set, clear
  and create syncing, and Home and the widget reading the new date.
- **Not checked here:** a walkthrough by hand, the route against the real
  server, a reminder actually firing, the widget on a Home Screen, and
  iOS 17/18 (no simulators installed).

### Studio design system (prompt 44)

- **StageTrack** (`DesignSystem/StageChip.swift`, shared with the widget):
  five segments, done teal, current amber, upcoming `border`. A published
  video is all teal (nothing left to do, so no amber). Compact, regular
  (with the stage name) and interactive (44 pt segments, named when they
  fit; VoiceOver reads "Stage: Filming, 3 of 5" and offers "Move to …"
  actions). The fill animates on a stage change; a cross-fade under
  Reduce Motion. It replaces the room's old `StageStrip`, which is gone.
- **SectionHeader** (`Components.swift`): headline, `text` color, title
  case, optional quiet trailing action (read as "Edit Shot List"); the
  action moves under the title at accessibility sizes. Every `Eyebrow` on
  app screens was replaced, except "Video room" in the room header and
  "CreatorOS" on sign-in, which were removed, and the Channel Memory
  interview's "Question 2 of 6", which is now a plain muted line (it's
  progress, not a section). `Eyebrow` was deleted in prompt 60, when the
  widget stopped using it.
- **Type:** `Theme.Font.writing` and `writingLarge` (New York via
  `design: .serif`). `metric` and `metricSmall` are SF Pro with
  monospaced digits. Not yet applied to the script editor or brief.
- **studioGlass(\_:in:interactive:)** (`DesignSystem/Studio.swift`):
  `glassEffect` on iOS 26+, solid `surfaceRaised` with a hairline on iOS
  17/18 and under Reduce Transparency; `.clear` for over the camera. Not
  yet used by any screen.
- **RowGroup** (`Studio.swift`): one surface, hairline separators. Not yet
  used by any screen.
- **Buttons:** `.creatorQuiet` (text only, 44 pt) added and used for the
  hand-built Dismiss buttons (contribution cards, the Analyst's lessons)
  and the reminder offer's Not Now. All three styles have a disabled look:
  primary loses its amber.
- **InsightBadge:** muted text and a symbol per kind, no box, no amber or
  teal; reads "Pattern · Medium confidence". `textMuted` is 5.0:1 on
  `surfaceRaised` and 5.6:1 on `surface`.
- **EmptyStateView:** the symbol is `textMuted`.
- **Checked:** the Design Gallery at default size and AX5, the component
  previews at AX5, the sheet at Increase Contrast, Home and the Video
  Room. 253 tests pass.
- **Not checked here:** Reduce Transparency (no preview variant), VoiceOver
  by hand, iOS 17/18 (no simulators installed).

### Liquid Glass chrome (prompt 45)

- **Bars:** large titles on the five tab roots, inline on everything
  pushed. No screen draws a background behind a bar; content scrolls under
  the system bars and their scroll edge effect keeps titles readable.
- **Tabs** (`Features/Tabs/TabRouter.swift`): each tab keeps its own
  navigation path while you switch. Tapping the current tab again pops to
  its root; tapping again scrolls it to the top. Screens that push with
  `navigationDestination(item:)` use `tabDestination(item:)` so they pop
  too. The tab bar shrinks while scrolling down on iOS 26
  (`tabBarMinimizeBehavior(.onScrollDown)`).
- **Growth:** the Coach tab is now "Growth" with
  `chart.line.uptrend.xyaxis`. Its raw value is still `coach`, so saved
  reminders and links still open it. The Analyst still lives inside it.
- **Titles that name the thing:** the script editor's title becomes the
  script's title, and the Video Room's the video's, once the header scrolls
  under the bar (`DesignSystem/ScrollingTitle.swift`; works on iOS 17 too).
- **Sheets:** every sheet uses `studioSheet(.half)` or `.full`
  (`Studio.swift`): detents that fit the task, a drag indicator, full
  height at accessibility text sizes, and the system's sheet background (a
  solid app background before iOS 26). No sheet draws its own background.
- **Confirmations** sit on the control that opened them (sign out, delete
  account, delete reports, delete an idea or take, delete or close in
  Channel Memory, restore a version). Deleting a Channel Memory entry from
  the list now asks first; before, a swipe deleted it at once. The upload
  offer after sign-in has no control, so it stays on the root.
- **Toolbars:** the profile button is its own group, and Cancel and Edit in
  the filming editors are split by `ToolbarSpacer` on iOS 26.
- **Bottom bars:** the Beat Outline's footnote and Version History's
  Restore button use `studioBottomBar`: `safeAreaBar` on iOS 26 (scroll
  edge effect), `safeAreaInset` on the app background before.
- **Checked in the iOS 27.3 Simulator:** large titles, glass tab bar
  shrinking on scroll, pop to root on re-tap, scroll to top on re-tap, a
  tab keeping its pushed editor and scroll position across a switch, both
  title switches, the Beat Outline at half height and Settings at full
  height. 258 tests pass (5 new for the tab router).
- **Known gap:** re-tapping a tab scrolls to the top with the large title
  still collapsed; a pull down (or a status bar tap) brings it back.
  SwiftUI's programmatic scrolling stops at the collapsed position.
  `ScrollPosition.scrollTo(edge: .top)` and a negative offset were tried
  and behave the same.
- **Not checked here:** Reduce Transparency and the Liquid Glass "Clear /
  Tinted" setting (the Simulator tools can't switch them, so readability
  at both ends is unverified by hand), VoiceOver by hand, iOS 17/18 (no
  simulators installed).

### Loading, transitions and haptics (prompt 46)

- **Skeletons** (`DesignSystem/Skeleton.swift`): `.skeleton(cachedIn:)`
  redacts the screen's real layout filled with `SkeletonData`. It shows
  only after 200 ms (`Theme.Motion.skeletonDelay`), and never when the
  local store already holds that kind, so cached launches show nothing.
  No shimmer or pulse, so Reduce Motion needs nothing extra; it fades in.
  VoiceOver hears one "Loading" element. Used on Home (and its channel
  numbers and standup), Ideas, Scripts, Pipeline, Growth, the Video Room
  and Channel Memory. Placeholders hold no digits, no real titles, no due
  dates or links, and no chart: `SkeletonCard` stands in for cards with
  charts or scores, and the Stage Track draws all `border` while
  redacted. The launch overlay's spinner is gone.
- **Spinners left on purpose:** buttons that are working (save, sign in,
  delete account, the interview), and work in progress inside a tool:
  Take Check's transcribing, the camera starting, Match My Style reading
  past scripts, Version History, and "Measuring…" on a thumbnail.
- **Zoom** (`DesignSystem/Motion.swift`): `zoomSource` / `zoomDestination`
  wrap `matchedTransitionSource` and `.navigationTransition(.zoom)` on
  iOS 18+; a normal push on iOS 17 and under Reduce Motion. Used for an
  idea's room (Ideas), a script (Scripts), a Pipeline card's room or
  script, and a published video (Growth).
- **Numbers:** `numericChange` (numeric text, a cross-fade under Reduce
  Motion) on Home's channel stats, the health score, Ready to Film's
  count, Pipeline column counts and the script's word and section counts.
- **Haptics now follow the table:**
  - `.selection` only for a stage change, after the move saves (the
    room's Stage Track used to buzz on the tap, and again on a revert).
  - `.success` when something is really saved, accepted or done: a script
    section or checklist item marked done, a best take marked, a take
    saved. Undoing those is silent.
  - `.impact(.light)` only when a Pipeline card is lifted to drag.
  - Removed: tab switches, Settings toggles, interview and first-run
    steps, teleprompter play and mirror, filming grid and script
    toggles, record start and stop, seeking a take, beat reordering, a
    dismissed contribution, and the Edit tap on a contribution.
  - No chart can be scrubbed yet, so that row of the table isn't used.
- **Decorative motion removed:** the launch logo's zoom, the lock
  shield's scale, and the sign-in error sliding in (it fades in now).
- **Checked:** build with no new warnings, 265 tests pass (7 new for the
  skeleton rules and placeholder content), the skeleton preview, and in
  the iOS 27.3 Simulator a launch with cached data (no spinner, no
  skeleton), Growth, and the zoom from a published video and from a
  Pipeline card.
- **Not checked here:** Reduce Motion in the Simulator (the tools can't
  switch it; the code paths fall back to a push and cross-fades),
  haptics on a real iPhone (the Simulator has none), a slow uncached
  launch on a signed-in account, and iOS 17/18.

### Home, rebuilt around one answer (prompt 47)

- **Title:** today's date in words as the large title ("Tuesday,
  December 22", or "Tuesday, Dec 22" when it won't fit on one line), and
  "Tue, Dec 22" in the bar once scrolled. Above it, "Good evening, Sam"
  when `GET /me` has a name (`HomeGreeting`). The custom large title uses
  the `.largeTitle` toolbar placement, so on iOS 17/18 it's the date
  alone, with no greeting.
- **The name:** `AuthClient.currentUser(token:)` now returns `{id, name}`.
  The name is cached on the account's `LocalStore` (`displayName`, kept in
  its defaults). It's saved at sign-in and refreshed once per launch, and
  `wipe()` clears it, so signing out or deleting the account forgets it.
  An expired session keeps it with the rest of the account's data.
- **The hero** (`HomeHero.swift`, rule in `Services/Team/NextStep.swift`):
  - **Which video:** the overdue or soonest dated one (the widget's), else
    the one changed most recently across the card, room and script.
    Videos are Pipeline cards, rooms without a card, and ideas not yet
    made into either.
  - **The step:** no script → Start Script; not final → "Finish the
    Intro" (the first open section); no shot list → Plan the Shots;
    ready → Start Filming; Filming with takes → Move to Editing; Editing
    → Mark as Published. "Final" and "shot list" reuse FilmingBuffer's
    rules, so the hero and Ready to Film always agree.
  - **Tapping:** the video opens its room (zoom on iOS 18+). The button
    goes straight to the step: Start Script creates the script and opens
    the editor, Finish opens the editor at that section with the cursor
    in it, Plan the Shots opens the room at its shot list, Start Filming
    opens the camera, and the stage moves happen in place, with
    `.selection` after the save. A small calendar button sets or changes
    the due date.
  - **Nothing in progress:** quick capture ("What's your next video
    about?"), which saves to Idea Lab and becomes the hero.
- **Notices, one line each, above Today:** sync errors with Retry, the
  break with End, and the week-after question with Answer and an ×. The
  retro's old amber Answer button is now quiet, so Home has one amber
  button.
- **Today:** the Producer's sentence and badge, then at most three rows in
  one group, with Show All (a full screen by section) once there are
  more. How the rows are counted is behind the info button.
- **Ready to Film:** one row with the count and meter. It opens the full
  screen with the target picker (in the toolbar), the ready videos, the
  Producer's nudge and the closest videos.
- **Your Channel:** subscribers and views side by side with sparklines of
  real captures only, the "as of" time ("· Sample" when signed out), and
  the health score as a row with its badge. Tapping opens Growth until
  channel detail exists (prompt 49). Without a channel it's one row that
  opens the web settings in Safari.
- **From Growth:** the top insight, if there is one.
- **Kept:** ProducerStandup, FilmingBuffer, ProducerRetro and BreakMode,
  unchanged. FilmingBuffer's script check was split out
  (`scriptMissing`, `hasShotList`) so NextStep can share it.
- **Removed:** `NextUpCard`, `HealthScoreCard` and the card versions of the
  standup, buffer and channel stats.
- **Also changed:** `ScriptEditorView(startSection:)`,
  `RoomScreen(focus: .shots)`, `TeamDesk.startScript(forCard:)` for a card
  with no idea or room, `TabRouter.requestedTab`, and `MockCreatorAPI`
  can start empty for previews.
- **Checked:**
  - The build has no new warnings, and 286 tests pass (21 new for
    NextStep at every stage, the video choice and the greeting).
  - Previews: loaded, no channel, nothing made yet, loading, AX5, the
    channel section, the buffer screen and Today.
  - In the iOS 27.3 Simulator on iPhone 17e, at the default size, the
    hero, its button and three Today rows show above the tab bar. "Finish
    the Body" opens the editor at the Body with the cursor in it, the
    hero opens the room, Ready to Film opens its screen, and the channel
    row opens Growth.
- **Not checked here:**
  - The greeting with a real account. Previews and signed-out use have no
    name, so no greeting shows.
  - Start Filming, Move to Editing and Mark as Published tapped in the
    Simulator. They run through the same code as the room, but the sample
    hero was at Finish the Body.
  - VoiceOver, Reduce Motion and Reduce Transparency in the Simulator,
    and iOS 17/18.
  - There's no error preview: no failing mock API exists. The error
    state is the unchanged `EmptyStateView` with Try Again.

### Growth, advice that leads somewhere (prompt 48)

- **Rules in code** (`Services/Growth/GrowthAdvice.swift`, pure and
  tested):
  - **The lead sentence** comes from the first and last channel capture:
    "Views are up 6,220 since December 16." With one capture it says a
    trend appears after a second day. With none it says YouTube hasn't
    reported yet. The views chart below it marks each real capture with a
    dot (DESIGN.md rule 6). It doesn't open anything yet (prompt 49).
  - **Try Next** is recommendations before hypotheses, then High before
    Medium before Exploratory, then the server's order. Marked advice
    leaves it. Home's "From Growth" uses the same rule (`top`).
  - **One next step per insight id** (`GrowthStep`):
    `recommendation-consistency` → Set a Due Date (the next video by
    Home's rule, among Pipeline cards; with no card it opens Pipeline),
    `recommendation-momentum` → Start an Idea (a one-line sheet that saves
    to Idea Lab), `hypothesis-decline-reason` → Compare Recent Videos (the
    Analyst's comparison for the newest video; hidden with no videos).
    Any other id shows no button.
- **The screen:** the lead, Try Next (the first in full with its amber
  step, the rest as rows), What You've Tried, Published Videos (a row
  group sortable by Newest or Most Views), and What the Numbers Say
  (facts and patterns as quiet rows). Every insight opens
  `InsightDetailSheet`: the badge, message, evidence, the chart only when
  `trendData` exists, the step, and for advice, progress. There is no
  chat box.
- **Progress** (`InsightProgressLog`): Trying, Done or Not for Me, with
  the date first marked and last changed, in UserDefaults per owner (this
  iPhone, or the account) like PublishLog. Tapping the current status
  again clears it. Signing out wipes the account's log. It keeps a copy
  of each marked insight, so What You've Tried still reads right after
  the server stops sending it. The screen says that marking records what
  you did and that Growth can't tell whether it changed your numbers.
- **"What happened?"** appears after Done. It's optional, and the answer
  is saved word for word to Channel Memory as a lesson from you:
  `Tried "a steadier upload schedule". What happened: <your words>`.
- **Teaching states:** no channel shows the connect card (and What You've
  Tried if anything is marked). No insights explains that advice appears
  after a few days of reports. With everything marked, or nothing to try,
  Try Next says so.
- **Also changed:** `SampleData.insights` uses the server's real ids.
  `Sparkline(showsPoints:)` and the `Theme.Size.sparklinePoint` token are
  new. The Analyst header and the old card list are gone.
- **Checked:**
  - The build has no new warnings, and 313 tests pass (27 new: ordering,
    the id mapping including unknown ids, the lead sentence, video sorting,
    the lesson text kept word for word with no causal claim, and progress
    marking, dates, persistence, owners, wipe and unmarking).
  - Previews: loaded, no channel, loading, AX5, the sections (including
    no captures and no insights), the detail sheet for advice and for a
    pattern, and the idea sheet.
  - In the iOS 27.3 Simulator on iPhone 17e: tapped a recommendation and
    marked it Done. Its date showed, it moved to What You've Tried, and
    the answer to "What happened?" appeared in Channel Memory word for
    word. Set a Due Date opened the date sheet for the next video. Start
    an Idea saved an idea that showed in Idea Lab. Sorting by Most Views
    reordered the videos. The pattern row opened its detail with the
    chart and no step.
- **Not checked here:**
  - Compare Recent Videos in the Simulator: the sample insights have no
    `hypothesis-decline-reason`. It pushes onto the tab's path, the same
    way Home's steps do.
  - The too-little-data state with a live account, which the previews
    cover.
  - VoiceOver, Reduce Motion and Reduce Transparency in the Simulator,
    and iOS 17/18.
  - There's no error preview, because no failing mock API exists.

### Channel detail (prompt 49)

- **Rules** (`Services/Growth/ChannelSeries.swift`, pure and tested):
  - **Ranges:** 7 days always. 14 only with a capture more than 7 days
    before the latest, and 30 only with one more than 14 days before. They
    count back from the latest capture, not from today. There's never 90
    days or a year: YouTube's policy means older data isn't kept.
  - **Gaps:** points are oldest first. The line breaks when two captures
    are more than two days apart, so one missing day is drawn across and
    three or more aren't.
  - **The sentence:** the first and last capture in the range, e.g. "Views
    are up 6,220 since December 16.", "Subscribers are down 11…" or
    "Published videos haven't changed since…". It never gives a cause.
    Growth's lead sentence now uses the same code.
- **The screen** (`Features/Growth/ChannelDetailView.swift`,
  `ChannelChart.swift`, `ChannelDetailModel.swift`):
  - Metric and range pickers. The range picker only shows when there's
    more than one range to offer.
  - The value in large type with its "as of" time, then the sentence,
    then the chart. The chart uses the sparkline's line, colors and
    gradient (now shared from `Sparkline`), with a dot on every capture,
    y-axis labels and about four dates (two at accessibility sizes).
  - **Scrubbing** (`chartXSelection`): a rule and a larger dot snap to the
    nearest capture, the header shows that capture, and there's one
    `.selection` haptic per new point. Letting go returns to the latest.
  - **Publish days** from `listPublishedVideos` sit along the bottom of the
    plot as small marks. Tapping one shows "Published on this day,
    December 19" with the titles, and each title opens the Analyst's read
    of that video.
  - **The table** (toolbar button): each capture, newest first, with its
    change from the one before.
  - **Accessibility:** `accessibilityChartDescriptor` for Audio Graphs, a
    summary label on the chart, and VoiceOver can reach each point (date
    and value) and each publish mark.
  - **One capture:** the number, its "as of" time, and when the trend
    appears. No chart.
  - **No captures:** a teaching empty state.
- **Wiring:** Home's channel rows push `HomeRoute.channel`. Growth's lead
  is a button with a chevron that pushes `ChannelRoute.detail`.
  `MockCreatorAPI` takes an optional `dashboard` for previews.
- **Checked:**
  - The build has no new warnings, and 335 tests pass (22 new: ranges,
    gaps, the sentence rising, falling, flat and over a range, the
    summary, scrubbing and publish days).
  - Previews: 7 days, 30 days with gaps (line breaks shown), one capture,
    AX5 (dates were overlapping; fixed), and the chart alone.
  - In the iOS 27.3 Simulator on iPhone 17e: Home's channel row and
    Growth's chart both open it. Every point shows in the accessibility
    tree with its date and value. A publish mark lists the video, which
    opens its read. The table shows each capture. A bug where the chart's
    label hid the publish mark's label is fixed.
- **Not checked here:**
  - Scrubbing by finger in the Simulator. The tool can't capture the
    screen mid-drag; the snapping rule is tested.
  - Frame rate with Instruments at 30 points. Thirty points render
    without visible delay in the preview, but that isn't a measurement.
  - Audio Graphs, Reduce Motion and Reduce Transparency, and iOS 17/18.

### Video analysis, rebuilt (prompt 50)

- **Words and placement** (`Services/Growth/VideoReadout.swift`, pure and
  tested). `VideoComparison`'s math and minimums are unchanged.
  - **The sentence:** "12,400 views in the first 7 days. Your last 10
    averaged 9,800." Without an average it says how many earlier videos
    have a day-7 number and that an average needs 3.
  - **Bars:** both lengths on one scale (the longer fills the width).
    Lengths only: no percentages, ratios or scores anywhere.
  - **Likes and comments rows:** each one is compared, hidden (YouTube
    hides it), the latest count "as of" its capture, or not reported yet.
  - **The chart** uses prompt 49's `ChannelChart` and scrubbing.
    `ChannelSeries.segmented` is now shared, so the line breaks at gaps of
    more than two days here too.
- **The screen** (`Features/Coach/VideoAnalysisView.swift`,
  `VideoAnalysisSections.swift` and `LessonPager.swift`):
  - The hero: the title, the publish date, and views with "as of".
  - The comparison comes first, then the rows, then the chart.
  - The lessons pager: "Lesson 1 of 3" with quiet previous and next, one
    amber Save to Memory, and Edit and Skip as quiet buttons. A saved
    lesson shows "Saved to Channel Memory", holds for
    `Theme.Motion.doneHold`, then moves on. When every lesson has been
    seen, a summary says how many were saved and offers New Lessons.
  - The links: Open the Video Room (only when a room shares the video's
    Pipeline card) and Start an Idea from This Video. The idea is saved to
    Idea Lab with a note naming the source video.
  - "How This Is Worked Out" opens a sheet with every fact the old method
    notes had, plus the day-7 slack, the minimum of 3 and the 30-day
    retention.
  - Designed states:
    - Too new: says the date its comparison appears.
    - No day-7 capture.
    - Hidden likes and comments.
    - Gated lessons: no comparison yet, so nothing to learn from.
    - No Apple Intelligence: `TeamUnavailableView`.
    - One capture: no chart, just when it appears.
- **Checked:**
  - The build has no new warnings.
  - 348 tests pass, including the Analyst honesty tests. 13 of them are
    new: the sentence, the singular, no percent words, bars, rows and
    chart points.
  - Previews: loaded, too new without Apple Intelligence, hidden likes,
    no day-7 capture, and AX5.
  - In the iOS 27.3 Simulator on iPhone 17e, I tapped through Growth, a
    video, Ask the Analyst, Save (the done state, then lesson 2), Skip
    twice (the summary), the method sheet, and Start an Idea (saved, and
    the sheet closes).
- **Not checked here:**
  - Open the Video Room in the app. No sample room shares a published
    video's card, so the room link only shows in the Loaded preview.
  - Scrubbing mid-drag, because the tool can't capture it. It's the same
    component as prompt 49.
  - Reduce Motion, Reduce Transparency, VoiceOver by ear, and iOS 17/18.

### Scripts library (prompt 51)

- **Rules** (`Services/Scripts/ScriptLibrary.swift`, pure and tested):
  - **Groups:**
    - **Filmed:** the script's card is in Editing or Published.
    - **Ready:** at least one section has writing, and every section with
      writing is marked complete. Empty sections don't hold it back.
    - **Writing:** everything else.
    - Empty groups are hidden, and the order is always Writing, Ready,
      Filmed.
  - **A script's card:** the card linked to the script, else its room's
    card, else the card for the same idea. A script with no card shows at
    Scripted on the Stage Track.
  - **Sort:** Last Edited (newest first), Due Date (from the card, soonest
    first, then undated by last edit), or Title. It's remembered in
    `@AppStorage("scripts.sort")`.
  - **Search:** titles and all four sections. Case, accents and width
    don't matter. The text is folded once per load, so a keystroke is a
    plain scan. A section match shows its section name and the matching
    line, shortened around the match, with the match in full text color.
- **Export** (`Services/Scripts/ScriptExport.swift`): plain text, and
  Markdown (`# Title`, `## Hook`) as a `.md` file through `Transferable`,
  with text as a fallback. Only the title and the sections that have
  writing go out.
- **The screen** (`ScriptStudioView`, `ScriptLibraryRow` and
  `ScriptActions`):
  - Each row has the title, the hook's first line in New York, a compact
    Stage Track, the read time, and "Edited 2 hours ago".
  - `.searchable`, with a search empty state, and a sort menu in the
    toolbar.
  - **Swipe:** leading is Room and Teleprompter. Trailing is Delete,
    Duplicate and Share; Share opens a short sheet with Plain Text,
    Markdown and Copy. Delete is tinted `danger` but doesn't use the
    `.destructive` role, which would remove the row before you confirm.
  - **Context menu:** the same actions in the same order, with Share as a
    submenu (Plain Text, Markdown, Copy Text).
  - Delete confirms with a dialog on the row. When there's a room, it
    says the room and card stay.
  - The old `ScriptRow` and `SectionProgress` moved to
    `ScriptLibraryRow.swift` unchanged; the Video Room and the editor
    still use them.
- **Delete through every layer:** `deleteScript(id:)` is in the protocol,
  the mock, live (`DELETE /scripts/{id}`, 204) and the cached store.
  - Offline, the cached store hides the script and queues the delete. It
    also clears the link on its card and room, and queues those updates.
    The sync sends the delete (a 404 counts as done).
  - A script made and deleted offline sends nothing.
  - **Duplicate** creates "Title (Copy)" without the idea, so it doesn't
    claim the same video, then saves the text and completion marks.
- **For project Claude:** please confirm that `DELETE /scripts/{id}` sets
  the card's `scriptId` and the room's `scriptID` to null rather than
  deleting them. The app also sends the unlink itself, but the room PATCH
  only changes the fields the server treats as editable.
- **Checked:**
  - The build has no new warnings. All 377 tests pass, and 29 of them are
    new: groups, card links, sorts, search, excerpts, export, the mock and
    offline delete, duplicate, and the live 204.
  - Search timing test: 150 scripts the size PERF_SEED makes (about 2,500
    words each). The worst keystroke, including the matching lines for a
    screenful, is under 16 ms in a Debug build.
  - Previews: loaded, empty, AX5, the rows (with a search match) and the
    share sheet.
  - Release PERF_SEED build in the iOS 27.3 Simulator on iPhone 17e:
    - Typing "front of" across 150 scripts kept up with every character,
      and each row showed its matching hook line.
    - A query with no match shows the search empty state.
    - The context menu and the Share submenu work.
    - Delete asked first, then removed the row.
    - The Title sort survived a relaunch.
- **Not checked here:**
  - The share sheet's targets, such as saving the `.md` file to Files.
  - The swipe actions by finger.
  - Duplicate in the Simulator (it's tested in code).
  - Reduce Motion, Reduce Transparency and VoiceOver by ear, and iOS
    17/18.

---

### The script page (prompt 52)

- **The page** (`ScriptEditorView`, `ScriptPageSection`,
  `ScriptEditorChrome`):
  - No cards. The title, then each section as a small heading (name, word
    count, focus toggle, completion circle) and its text, with
    `Theme.Page` margins, a readable width and extra line spacing.
  - The creator's text and title are in New York by default. Tools → Text
    Style switches to Sans, remembered in
    `@AppStorage("scriptEditor.textStyle")`.
  - The completion circle is the old "Mark complete". It's a labeled
    toggle for VoiceOver, with a success haptic.
  - The tab bar is hidden in the editor, so the keyboard bar never sits
    on it (it did with a hardware keyboard).
- **While typing** (`ScriptPage.Quiet`, tested):
  - From the first keystroke, headings, the Writer's margin, the tool
    panels, the end of the page and the toolbar step back. Only the text
    and the keyboard bar stay.
  - Everything comes back when the keyboard goes away, text is selected,
    or a tool or the Writer starts.
  - Under Reduce Transparency it steps back less (`Emphasis.disabled`).
- **Keyboard bar:**
  - Previous and next section (title, hook, intro, body, outro). In focus
    mode, the focus moves with the cursor.
  - Undo and Redo go through the text view's own undo manager
    (`TextUndo`), the one ⌘Z uses. SwiftUI's environment undo manager
    didn't undo typing.
  - The Tools menu, and Done.
- **No jumps:**
  - Sections are `TextEditor`s with scrolling off, so they grow instead
    of scrolling inside. A vertical `TextField` showed the old jump:
    Return on an empty last line scrolled its text up a line for a moment.
  - Each section keeps its own text while typing and hands it to the
    script a quarter second after typing pauses (`Motion.typingSettle`).
    It also hands it over at once when the cursor leaves, text is
    selected, or the page closes. Autosave still waits its 1 s after
    that.
  - Before this, a fast burst into the 3,000-word body sent the cursor to
    the end of the section mid-word, and the rest of the burst landed
    there.
- **Save status** (`ScriptPage.notice`, tested): nothing while autosave
  works.
  - "Add a title to save" and "Couldn't save · Retry" show at once and
    stay through retries without flickering. Failures are announced to
    VoiceOver.
  - "Saved" shows for a moment only after a problem is fixed, or after a
    save that wasn't mid-typing (an accepted proposal, a restored version,
    a section marked complete).
  - It shows as a small glass capsule over the page, so nothing moves.
- **Toolbar:**
  - The word count. Behind it: the length, the read time, "Estimate at
    150 words per minute", and the sections complete.
  - Teleprompter and Share (Plain Text, Markdown, Copy; `ScriptShareMenu`
    is now shared with the library).
  - Tools: Beat Outline, Flag Generic Lines, Match My Style, Text Style
    and Version History.
  - "Show All" in focus mode.
- **The end of the page** (`ScriptPage.nextStep`, `ScriptNextStepModel`,
  tested):
  - When every written section is complete, one amber button: the
    video's `NextStep` (Plan the Shots, Start Filming, Move to Editing or
    Mark as Published). It uses the same rule as Home's hero, applied to
    the page as it is now.
  - It's taken the same way as on Home: the room at its shot list, the
    camera, or a stage move with reminders rescheduled.
  - A script with no card, room or idea simply ends.
  - The old amber "Start Teleprompter" at the bottom moved to the
    toolbar.
- **Also fixed:** the shared scrolling title (`ScrollingTitle.swift`)
  counted the nav bar twice, so the Video Room and the editor could show
  the title in the bar while the header was still on screen. It now
  measures the top of the safe area, and checks again whenever either
  edge moves.
- **Faster word count:** `Script.wordCount` counts Unicode scalars
  without making substrings. The test counts a 3,000-word script 20 times
  in well under 200 ms.
- **PERF_SEED** also adds "A 3,000-word script" for typing checks.
- **Checked:**
  - Build: no warnings. Tests: all 401 pass, and 24 of them are new (save
    status, stepping back, text style, the next step, word count).
  - Previews: the editor, just started, finished with its next step, AX5,
    the section states and the save notices.
  - Release PERF_SEED build in the iOS 27.3 Simulator on iPhone 17e, typed
    through the hardware keyboard path (no software keyboard on screen):
    - A 100-character burst in the middle of the 3,000-word body landed
      intact at the cursor.
    - Return twice on an empty last line: no jump.
    - Next Section moved the cursor to the intro, kept above the keyboard
      bar.
    - Undo, Redo and Done work, and stepping back and coming back look
      right.
    - The word count menu, Text Style (Sans applies to the title and
      text), the completion circles, "Saved" after marking a section
      complete, and Start Filming at the end all work.
  - VoiceOver order, from the accessibility tree: the toolbar, the title,
    then each section's heading, count, focus button, completion toggle,
    text and Writer margin, then the next step.
- **Not checked here:**
  - Dictation (the Simulator can't dictate). It goes through the same
    text input path as typing.
  - VoiceOver by ear, and Reduce Motion with the setting actually on.
  - A physical keyboard on a device.
  - iOS 17 and 18 (not installed). On iOS 17 the sections use a plain
    `TextEditor` without "Tighten this".
  - Undo granularity follows iOS: one tap undoes the last typing group,
    not the whole burst.

### End-to-end tests and the QA checklist (prompt 41)

- **UI test target `CreatorOSUITests`** (XCUIAutomation with Swift
  Testing, iPhone, iOS 17+), seven tests on sample data:
  1. first run: type the first idea, Continue Without an Account, and it's
     Home's next video and in Idea Lab;
  2. adding an idea from the capture bar;
  3. opening its Video Room;
  4. writing the hook, then Next Beat, then accepting the Writer's draft.
     It checks the draft is labeled (who, Sample, a confidence) and the
     hook doesn't change until Accept;
  5. moving the video Idea → Scripted → Filming → Editing → Published,
     and Idea Lab showing Published;
  6. opening filming from the room. The Simulator has no camera, so it
     checks the screen opens, says so, and closes;
  7. deleting the account: Settings › account › Delete Account › confirm,
     then signed out.
- **How the app starts for them:** `Services/Diagnostics/UITestMode.swift`,
  **debug builds only** (a Release build was checked: none of it is in the
  binary).
  - `-uiTesting` wipes the app's settings, stores, takes, App Group files
    and token. It also uses the sample teammates, answering at once.
  - `-uiTestSkipFirstRun` skips the first run.
  - `-uiTestSignedIn` is a pretend account. Its data stays on the device,
    and `/me`, sign-out and `DELETE /account` are answered by a local
    `URLProtocol`, so no test touches the network or a real account.
- Tests find controls by their accessibility labels, the same words
  VoiceOver reads. When something doesn't appear, the screen's tree is
  attached to the result.
- **`docs/QA_CHECKLIST.md`:** the manual pass on a real iPhone before each
  TestFlight build (about 40 minutes):
  - sign-in with email, Google and Discord;
  - sync, and offline with resync;
  - the team with and without Apple Intelligence;
  - filming with AirPods, Take Check, widgets, the Share Extension;
  - Face ID lock, reminders and account deletion;
  - a last VoiceOver, text-size and Reduce Motion look.
- **Known flake, not fixed:** on this Mac's Simulators, now and then the
  test runner loses the app right after a tap.
  - It shows up as one or two of the seven tests failing per run, at a
    different step each time.
  - Every query then returns nothing at once, the app is still running
    (state 4), terminating fails with pid 0, and there's no crash report.
  - The same happened on the 17e and 18 Pro Max (iOS 27.3) and on the 17e
    (iOS 27.2). Every flow passed several times across about 15 runs.
  - Tried without success: instant teammate answers, and switching off
    UIKit animations (reverted). A tap-and-wait helper retries taps that
    land mid-transition, but it can't bring back a lost connection.
  - Until it's understood, rerun a failed UI test before looking for a
    bug. Xcode's test plan "Retry on failure" would also hide it, but the
    scheme lives in `xcuserdata` and isn't committed.
- **Tests:** 595 of 595 unit tests pass. UI tests: see the flake above.
  Also fixed a warning in `HonestyTests.swift` (a main-actor mock built in
  a default argument) left by the Ask About This work.

### App Store compliance (prompt 40)

- **Privacy manifests:** `PrivacyInfo.xcprivacy` for the app, the widget
  and the share extension. Each ends up in its own bundle (checked in the
  built app).
  - No tracking anywhere.
  - The app declares name, email, user ID and other user content, all
    linked to the account and used only for app functionality.
  - Required-reason APIs: the app uses UserDefaults for its own settings
    (CA92.1). The extensions share files in the App Group, not defaults, so
    they declare none. No target reads file timestamps, boot time, disk
    space or keyboards.
- **`docs/APP_STORE.md`** has:
  - the nutrition label answers, age rating (4+) and App Review notes;
  - a demo-account table for you to fill in (never put the password in
    the repo);
  - both deletion paths: Settings › account › Delete Account, or Delete
    Data on This iPhone when signed out;
  - the usage strings, an eight-shot screenshot list, and a checklist of
    what to do once the paid program is in place.
- **Usage strings:** camera, microphone, photos and Face ID were re-read.
  They already say what each is for and where the data goes. None changed.
- **Sign in with Apple:** built behind
  `FeatureFlags.signInWithAppleBuildEnabled`, which is **off**.
  - When it's on, Apple's own button appears above Google and Discord. It
    sends Apple's identity token and a raw nonce (Apple gets the SHA-256)
    to Better Auth.
  - It must be on before the first submission (guideline 4.8). That needs
    the **paid Apple Developer Program** (the Sign in with Apple
    capability) and the server change below.
  - Checked with the flag on: the preview renders, then the flag went
    back off.
- **App Group:** `group.ayaan.kumar.CreatorOS` is in the app's, the
  widget's and the share extension's entitlements.
- **Tests:** 5 new (flag off, nonce, SHA-256, the request body, a rejected
  token). 595 of 595 pass.
- **Needs from the web repo (for project Claude):** configure Better
  Auth's Apple provider so `POST /api/auth/sign-in/social` with
  `{"provider":"apple","idToken":{"token","nonce"}}` creates or finds the
  user and returns the session in `set-auth-token`, like email sign-in.
  It needs Apple's Services ID and key, which come with the paid program.
- **Not checked:** whether Take Check's on-device `SpeechTranscriber`
  asks for speech permission on a real iPhone. The app has no
  `NSSpeechRecognitionUsageDescription`. `docs/APP_STORE.md` has a line
  ready if it does.

### Premium review (prompt 61)

- **The list:** `docs/PREMIUM_REVIEW.md` has 27 rows, each now marked
  fixed (with its commit) or open (with the reason). 23 are fixed. Open:
  - 6: Settings and Sign In on the system glass sheet. That was prompt
    45's choice.
  - 13 and 15 were your calls. Both are now fixed: every idea row shows its
    Stage Track, and the teleprompter reads in New York.
  - 14: needs the Producer's count to change.
  - 24: the NavigationRequestObserver fault. It's narrowed to Home's
    two value destinations, but the fix changes zoom behavior.
- **Dead code:** `ScoreRing`, `StageChip`'s chip, `Tint.columnFill` and
  two size tokens are deleted.
- **Profiling** (Release with `PERF_SEED`, iPhone 17e, iOS 27.3, xctrace):
  - Launch, app init to first content: 2.25 to 2.9 s across seven runs.
    That's above the 0.26 to 2.2 s recorded before. But in that window the
    app used only about 0.5 s of CPU across all threads, and its own code
    about 95 ms of it (68 ms is opening the SwiftData store). The rest is
    waiting, not working. The Mac's load average was 6.4 with two
    simulators booted, and one run took 14.6 s. These numbers can't show
    whether anything regressed. Measure launch on a real iPhone.
  - Growth auto-scroll: 33 frames, 2 long, worst 43 ms. The page is short.
  - Home and Ideas auto-scroll: no result. The driver starts 3 s after
    init and found no list yet, because first content came at 7 to 15 s on
    the loaded Mac. Home may also be too short for the driver, which needs
    content more than twice the screen.
  - The 3,000-word script and the 30-point chart weren't profiled again
    this time. The word-count timing test still passes.

### Ask About This (Labs, December 2026)

- **Where:** Settings → Labs → Ask About This (`FeatureFlags.askAboutThisKey`,
  off by default). When it's on, a section appears on a video's analysis
  (after the lessons) and on channel detail (after the chart or table).
- **Code answers, the model words it.** `AskRules` (in
  `Services/Growth/AskAboutThis.swift`) answers each question from
  YouTube's daily captures, reusing `VideoComparison` (first 7 days against
  the last videos, at least 3) and `ChannelSeries`. It returns the
  evidence lines, a plain sentence, the label, and one next step (Start an
  Idea, or open the video). The Analyst (`AskTask`, `OnDeviceAsk`) gets
  only those lines and rewords them. `AskHonesty` throws the wording out
  if it's over 400 characters, names a metric CreatorOS doesn't have,
  scores, predicts, compares with other channels, or uses a number the
  evidence doesn't contain. When the wording is thrown out, or Apple
  Intelligence isn't here, code's own sentence is the answer and the card
  says "From your numbers".
- **Suggestions:** the first three questions that resolve to an answer for
  this video or the channel (first week, likes and comments, growth, best
  day, latest; or views change, around uploads, subscribers, best day).
  Questions that can't be answered yet aren't suggested.
- **Typed questions** go through `AskRouter`, which uses keywords. Click-through rate,
  impressions, watch time, retention, revenue, traffic and demographics
  get "CreatorOS doesn't have that" and point to YouTube Studio. Asking
  for a score, a prediction, or a comparison with other channels gets a
  plain refusal with what CreatorOS can tell instead. A question it
  doesn't recognize lists what it can answer.
- **Why:** the numbers show what happened, not why. Asking why gets code's
  answer plus that sentence. A possible reason only appears labeled
  Hypothesis · Exploratory, and a reason is never allowed in an answer
  that didn't ask why.
- **Can't answer:** not a card. It's the reason ("This video is 3 days
  old; its first week ends Dec 28.") and "What would: …".
- **No running chat:** one answer shows at a time. Asking again replaces
  it, and earlier questions sit under "Earlier Questions (n)".
- **History:** `AskHistory` keeps the last 10 per video and 10 for the
  channel, per owner, in UserDefaults on this iPhone. It's wiped on sign
  out, on account change and by Delete Data on This iPhone.
- **Save to Memory** saves a lesson ("Asked about …: question, answer",
  with "(A hypothesis, not proven.)" when it is one), credited to you when
  code worded it and to the Analyst otherwise.
- **Tests:** 30 new test functions (some with arguments) across `AskRulesTests`, `AskRouterTests`,
  `AskHonestyTests`, `AskHistoryTests` (including Labs off by default) and
  `AskModelTests`. 590 of 590 pass on the iPhone 17e (iOS 27.3).
- **Previews:** video, channel, answered, asked why, can't answer, no
  Apple Intelligence, no channel, and AX5. All of them render.
- **Not checked:** VoiceOver reading order on a device; iOS 17 and 18
  (no simulators installed for them); and the real on-device model's
  wording. Previews use the sample engine.
- **Needs the paid program:** nothing.

### Widgets and the app icon (prompt 60)

- **Next video** (small and medium): the title, the Stage Track, when it's
  due ("Due tomorrow", "2 days overdue" in red words with an icon, "No due
  date") and the next step ("Plan the Shots"). It's the same video Home
  leads with (`FirstRun.hero`, `NextStep`), so they never disagree. The
  medium size puts the next step on the right, above **Add Idea**.
  Signed out it shows an iPhone mark; the gallery's example says
  "Sample".
- **Tapping:** `creatoros://room/<id>` opens that video's room on Home; an
  idea without a room opens its idea; with nothing in progress, the widget
  opens quick capture. The app now registers the `creatoros` URL scheme
  (Info.plist). It hadn't before, so these links would have gone nowhere.
  `WidgetLink` builds and reads the links in one place. The sign-in
  callback shares the scheme and is left alone.
- **Add Idea** is a `Link` to `creatoros://capture`, which opens the quick
  capture sheet. It isn't an App Intent button: an intent that opens the
  app needs `openAppWhenRun` (deprecated, and Apple's docs say it errors
  when run from an extension) or `supportedModes` (iOS 26 only). A link
  works the same on iOS 17.
- **Lock Screen:** rectangular (title, a thin track, due), inline ("Due
  tomorrow · title") and circular (a gauge of videos ready to film against
  the target from Settings, the same count as Home's row).
- **Tinted and clear Home Screens:** without color the track shows done
  stages solid, the current stage solid, taller and in the accent group
  (`widgetAccentable`), and stages to come faint. Add Idea becomes an
  outline, and overdue says "overdue" in words. Every size has previews
  for dated, undated, overdue, sample and signed-out states, plus
  no-color versions of the small and medium widgets.
- **Removed:** the health score from the medium widget, which is now about
  the next video. The score is still on Home and Growth. `Eyebrow` is
  deleted.
- **App icon:** not changed. `docs/APP_ICON.md` lists exactly what Icon
  Composer needs from the logo source: three SVG layers (back of the ring,
  the C, front of the ring) on one 1024 canvas, flat colors, and no mask,
  blur, shadow or background. It also covers the colors to decide for
  default, dark and mono, and how it gets wired up (an `AppIcon.icon`
  file in `CreatorOS/CreatorOS/`, then delete the old appiconset).
- **Tests:** 18 new (due wording, inline line, link round trips, where a
  tap goes, the snapshot matching Home). 547 of 547 pass.
- **Checked on the Simulator:** `creatoros://capture` opens New Idea, and
  `creatoros://room/r1` opens that room.
- **Not checked:** the Lock Screen widgets, which Xcode's preview renderer
  draws empty (it does that for any accessory widget). Their layout was
  checked in code only; adding them to the Simulator's Lock Screen is
  next.
- **Needs the paid program:** nothing new. The widget still reads the
  App Group, which device builds don't have until the paid program, so on
  a real iPhone it says "Not on this iPhone yet". It works in the
  Simulator.

### The filming screens (prompt 59)

- **Filming:** every control is clear `studioGlass` in one
  `GlassEffectContainer`, with a dark layer under the glass so white icons
  read over a bright picture. Controls are 60 pt and the record button
  88 pt. Text (take number, timer, countdown number) sits on a dark
  backdrop, never on glass. Under Reduce Transparency the controls are
  solid. The controls stop growing at XXX Large, like the Camera app, and
  show the Large Content Viewer on a long press.
- **Countdown:** off, 3 or 10 seconds (3 by default, remembered), one
  button that cycles. A medium tap each second and a heavy one as
  recording starts; VoiceOver announces each number. Pressing record or a
  volume button during the countdown cancels it.
- **After a take:** "Take 3 saved · 2:14" with Keep, Check and Retake.
  Check opens Take Check in a sheet over the camera; it can send its
  summary to the room when Filming was opened from the room. Retake asks
  first, deletes that take and starts the countdown again.
- **Teleprompter:** while reading, the controls fold to one glass pause
  button; a tap on the text brings them back for 4 seconds (adjusting
  speed or size keeps them). With VoiceOver on they never hide. Pause
  eases the text to a stop over 0.6 s (at once with Reduce Motion). The
  panel shows "About 1:20 left at this speed", rounded to 5 seconds and
  read as an estimate.
- **Take Check:** one timeline under the player, with a lane each for
  skipped lines (triangles), ad-libs (circles) and pauses (squares), a
  divider where each section starts, and the playhead. Drag to scrub; tap
  near a mark to play from just before it. VoiceOver swipes up and down
  between marks. Below, each section's findings are one line each with
  the same shape, in the order they happen.
- **Tests:** 16 new (countdown, easing and time left, timeline marks).
  529 of 529 pass, including every Take Check test.
- **Needs a real iPhone** (the Simulator has no camera):
  - Recording, the countdown into a recording, and Keep, Check and
    Retake on a real take.
  - The volume buttons and AirPods stem presses (capture buttons).
  - Feeling the countdown haptics.
  - Clear glass over a live, moving, bright camera picture.
  - Take Check transcribing a real take (iOS 26 speech), and the
    timeline following real playback.
  - Importing a real video from Photos (code unchanged this prompt).
  - iOS 17 and 18 (not installed): without glass, the controls use the
    solid fallback.

### The first minute (prompt 58)

- **Page one:** "What's your next video about?" with a field in New York.
  Continue saves a real idea through the session's API (Idea Lab, this
  iPhone's store when signed out), the button settles into "Saved", and
  the idea's Stage Track draws itself in left to right (a fade under
  Reduce Motion). Then the account page. Skip goes straight there.
- **Page two:** Sign In ("…moves to your account and syncs with
  creatoros.onl. The sample videos stay behind.") or Continue Without an
  Account ("Everything stays on this iPhone, next to sample videos.
  Nothing is sent anywhere."). Signing in from here uploads what was made
  on this iPhone without asking a second time
  (`AuthSession.uploadsWithoutAsking`); elsewhere the upload offer works
  as before.
- **Page three:** Connect in Safari, only when signed in. Coming back
  reads `/me` again, and the page shows Connected.
- **Home:** the first-run idea is the hero for a week
  (`FirstRun.hero`), unless another video is overdue or the idea is
  published or deleted. The pin follows the idea to the server's id after
  upload. The Channel Memory interview is one row ("Start" or Not Now),
  shown while memory holds nothing of the creator's own. The full-screen
  interview after sign-in is gone; it's in Settings › Channel Memory too.
- **Skip:** Skip, then Skip (or Continue Without an Account): two taps to
  Home. No permissions are asked for.
- **Shared page style:** `OnboardingPage` for the first run and the
  interview. Interview answers are typed in New York (`WritingField`). At
  accessibility sizes the buttons scroll with the page.
- **Sign-in:** email and password with AutoFill, Google and Discord. The
  working button says "Signing In…" or "Waiting for Google…". A server
  error shows in place in `danger`, is announced to VoiceOver, and clears
  when either field changes.
- **Seen in the Simulator:** typed an idea, watched the track draw, kept
  going without an account, and Home led with the idea and the interview
  row (after Delete Data on This iPhone, so the samples were fresh).
- **Not checked here:** signing in for real from page two against the
  server (the upload path is covered by a test with a stub server);
  VoiceOver by ear; Increase Contrast and Reduce Transparency with the
  settings on; iOS 17 and 18 (not installed).
- **Noticed, not changed:** with the mock team engine (no Apple
  Intelligence), the Producer's line under each Today row repeats the
  row's facts.

### Settings, like Apple's (prompt 57)

- **Account first:** the photo, name and email from `GET /me` (only an
  https photo is loaded; initials otherwise). Signed out, the row is Sign
  In. The profile is kept with the account's store and wiped on sign-out.
- **Account screen:** YouTube Connected, Not Connected or Unknown (when
  `/me` leaves `youtubeConnected` out). "Connect on creatoros.onl" says
  first that it opens Safari. `/me` is read again every time the app
  becomes active, so this screen, Home and Coach update without a
  restart. Then Name and Photo (the web profile page), Sign Out and
  Delete Account, each confirmed. A 401 from `/me` signs out as usual.
- **Deleting an account in three taps:** profile button › account row ›
  Delete Account, then the confirmation.
- **Signed out:** "Delete Data on This iPhone" (confirmed; deletes the
  device store, takes, insight progress and script versions, then brings
  the samples back, so signing in offers no upload), and a link to delete
  an account on the web.
- **Notifications:** due-date reminders, a time picker (9 AM by default),
  and the next three reminders as they'd be scheduled now. The
  explanation moved from the footer to its own section.
- **Break** and **About** (version, privacy policy, support email,
  Diagnostics) are their own screens. Every footer is one line.
- **Not checked here:** VoiceOver by ear; Reduce Motion, Reduce
  Transparency and Increase Contrast with the settings on; AX5 renders;
  iOS 17 and 18 (not installed); a real `/me` and YouTube connect against
  the live server.

### The Video Room, one next step (prompt 56)

- **Header:** the title (tap to rename), the interactive Stage Track, then
  the due date (tap to set or change it).
- **Waiting on you:** one line under the header when a teammate's
  proposals need a decision ("The Packager has 5 titles for you"). The
  current section's decision comes first, then brief, titles, thumbnail
  brief and shots. Tapping it opens a `ProposalDeck` in a sheet: use or
  keep, Edit, Skip with Undo, Compare. Take checks, note summaries and
  the Writer's script drafts aren't decisions here; they stay in their
  sections and in the script editor.
- **Sections as rows** (`RoomOutlineViews.swift`, rules in
  `Services/Team/RoomOutline.swift`). Each row has a status read from the
  room's real data:
  - Brief: "Accepted", "1 to review" or "Not yet".
  - Script: "Not started", "Not written yet", "3 of 4 sections", or
    "Final" when every written section is complete (FilmingBuffer's rule).
  - Packaging: "2 titles kept", "· thumbnail brief", or "No titles yet".
  - Shots: "8 shots". Takes: "3 takes" (on this iPhone). Notes: "2 notes".

  The stage's own section opens in place: Idea → Brief, Scripted →
  Script, Filming → Shots (Takes once there are takes), Editing →
  Packaging, Published → none. The others open on tap; once you open or
  close one, your choice stays while you're in the room.

- **Next-step bar:** `NextStep` for the room's video (the same rule as
  Home's hero), in `studioGlass` along the bottom, always on screen:
  - Start Script creates the script and opens it.
  - Finish the Intro opens the script at the intro.
  - Plan the Shots opens Shots and scrolls to it.
  - Start Filming opens the camera.
  - Move to Editing and Mark as Published move the stage.

  Published shows a quiet "Published. Nothing left to do here."

- **Activity** is behind a toolbar button with a dot when something
  happened since you last opened it. When you last looked is kept on this
  iPhone (`RoomActivitySeen`), only for the dot.
- **The accepted brief** is set in `Theme.Font.writing` (New York).
- **Team off:** one quiet row at the end of the room ("The team is off on
  this iPhone", why, and Open Settings when Apple Intelligence is off),
  instead of the big card at the top. An empty brief says the Researcher
  drafts one when the team is on.
- **One amber:** the bar. "Ask the Researcher for a Brief" and the
  Packaging decks inside the sections are now secondary. Start Filming
  moved to the bar; Takes keeps "Film a Take" (secondary) and
  "Teleprompter Only", so filming is reachable at any stage.
- **Nothing removed:** rename, Stage Track moves, due date, brief
  proposals (accept, edit, dismiss, undo), note summaries, script, titles,
  thumbnail brief, thumbnail check, shot list and the Director, the
  checklist and its editor, takes, Take Check, import from Photos, the
  camera, the teleprompter, the activity, and Home's "Plan the Shots"
  opening the room at Shots. The old `FilmingSection` became
  `ShotsSection` and `TakesSection`; `RoomSectionTitle` and the
  in-scroll Activity section are gone. No new API fields.
- **Tests:** `RoomOutlineTests.swift`, 15 tests:
  - every status, including whitespace-only text and a final script with
    an empty outro;
  - each stage's section;
  - the waiting line's wording, order, and what never waits;
  - the next step at every stage, and the room's video taking the card's
    date;
  - the activity dot, which stays cleared across reopening;
  - a skipped proposal leaving the line at once, and Undo bringing it back.

  All 490 tests pass.

- **Checked:**
  - Previews (iPhone 18 Pro, iOS 27.3): Filming room, Idea room, Editing
    room, team off, and AX5. At AX5 the waiting line now stacks its glyph
    above the words.
  - Simulator (iPhone 17e, iOS 27.3), on an idea's room: the waiting line
    opened the brief deck; the Activity dot cleared after opening the
    activity; Brief collapsed on tap; the bar sat above the tab bar with
    Start Script.
- **Not checked:** VoiceOver by ear, Reduce Motion, Reduce Transparency
  and Increase Contrast with the settings on, the room's loading and error
  states after this change, and iOS 17 and 18 (not installed).

---

### The Pipeline, all at once (prompt 55)

- **Stage bar** (`PipelineStageBar.swift`): five segments drawn like the
  Stage Track, each with its stage name and count. The stage on screen is
  amber, and the bar follows as the board pages. Tapping a segment pages
  the board there, or switches back from the Schedule to that stage. At
  accessibility sizes the counts stay and only the stage on screen is
  named, so all five counts are always visible. Each segment is a 44 pt
  button that VoiceOver reads as "Editing, 3 videos".
- **Schedule** (`PipelineScheduleView.swift`, rules in
  `Services/Pipeline/PipelineSchedule.swift`) lists every video still to
  come in date order. The groups are:
  - Overdue: a day before today. Today is never overdue, at any hour.
  - This Week: to the end of the calendar week, which starts on the
    creator's own first weekday.
  - Next Week and Later.
  - No Date, sorted by title.

  Published videos stay on the Board. Each row shows the due date (danger
  when overdue), what's missing and a compact Stage Track. The toolbar's
  layout menu switches between Board and Schedule and remembers the choice
  (`pipeline.layout`).

- **Cards** (`PipelineCard.swift`) show the title, the due date and what's
  missing in a few words from `NextStep`: "Needs a script", "Needs an
  intro", "Needs a shot list", "Ready to film", "Filmed, ready to edit"
  or "Ready to publish". Tapping a card opens its room, or its script if
  it has no room. The Room, Idea and Script chips are gone (`LinkChip`
  was removed).
- **Context menu**, shared by cards and Schedule rows: Open Room, Open
  Script, Edit Idea, Move to the next stage (one tap), Move Elsewhere…,
  Set/Change Due Date, then Remove from Pipeline. VoiceOver gets the same
  actions, with every stage under Move.
- **Moving:**
  - Drag a card to a column. Holding it near a column's side, or over the
    peeking next column, for 450 ms (`Theme.Motion.dragEdgeDwell`, within
    `Theme.Size.dragEdge`) pages the board that way.
  - iOS also scrolls the board itself during a drag, which could leave it
    stuck between two pages. The board now settles onto the column the
    card landed in, or back onto the current page if the drag was
    cancelled.
  - After any move, "“Title” moved to Editing. Undo" stays for 5 seconds
    (`Theme.Motion.undoWindow`). Undoing moves the card back and isn't
    itself offered for undo. The Move menu and the VoiceOver actions are
    kept.
- **Remove from Pipeline** asks first, in a dialog attached to the card:
  "Its idea, script and room stay." The new `deleteContentItem` (`DELETE
/pipeline/{id}`, 204) is in the protocol, the mock, the live API and
  the offline store. Offline, the delete is queued and a room linked to
  the card loses the link (also queued). If the delete fails, the card
  comes back and the error shows.
- **Pull to refresh** inside each Board column and on the Schedule.
- **Found and fixed:** `PipelineStatus.id` is its raw `String`, so a
  scroll position bound to the stage never matched the columns. The bar
  couldn't page the board, and paging couldn't move the bar. The columns
  are now identified by the stage itself.
- **Tests:** `PipelineScheduleTests.swift`, 22 tests. They cover:
  - midnight: a minute after it, a second before it, and today at a late
    hour;
  - week boundaries for Monday-first and Sunday-first weeks, a next week
    that crosses New Year, late on a week's last day, and the March clock
    change;
  - section order and sorting, and published videos left out;
  - counts, the missing words and the edge-paging rule;
  - move and Undo, counts following a move, removing (the idea, script
    and room stay), and a failed remove bringing the card back;
  - an offline remove queued then sent, and the live DELETE accepting
    a 204.

  All 475 tests pass.

- **Checked in the Simulator (iPhone 17e, iOS 27.3, PERF_SEED data):**
  - all five counts visible at once;
  - tapping Editing in the bar paged there, and swiping back moved the
    bar to Filming;
  - long-press, then Move to Editing (one tap) moved the card, updated
    the counts and showed Undo, and Undo brought it back;
  - Remove asked first, and removing dropped the count;
  - the layout menu switched to Schedule, and the choice survived a
    relaunch;
  - pull to refresh on the Schedule, and tapping a stage in the bar went
    back to the Board;
  - dragging a card to the right edge paged to Scripted, dropped it there
    and settled on that page, in one gesture;
  - previews: Pipeline, Schedule, and the stage bar at default size and
    AX5.
- **Not checked:** VoiceOver by ear, Reduce Motion and Reduce Transparency
  with the settings actually on, and iOS 17 and 18 (not installed). On
  iOS 17 the board uses the same `scrollPosition(id:)` and
  `ScrollViewReader`, which exist there, but that wasn't run.
- **Open question:** opening a room from Ideas for an idea whose card was
  removed makes a new card (`TeamDesk.openRoom`). That puts the video back
  on the Pipeline, which seems right, but it hasn't been decided.

---

### Ideas, capture first (prompt 54)

- **Capture bar** (`CaptureBar` in `IdeaRows.swift`) sits at the bottom of
  Ideas, above the keyboard, through `studioBottomBar`. It's a surface,
  not glass. Return saves, clears the field and keeps the cursor for the
  next idea. Saving takes two taps from the tab: the tab, then the field.
- **Pasted links** (`CaptureText` in `Services/Ideas/IdeaBoard.swift`):
  the first web link comes out of the text and shows as a chip
  ("youtube.com ✕"). The words left over are the title, with any stray
  dash or colon removed. On save, the link becomes the first research
  note of the room that's made for the idea (`TeamDesk.openRoom(notes:)`).
  A link alone isn't saved until it has a name.
  - A link is taken when the field has held still for 450 ms
    (`CaptureText.settle`), when a space follows it, or on Return. In the
    Simulator, taking it on every keystroke saved "https://yout" and
    dropped the rest, so it now waits.
- **Rows** (`IdeaRow`): the title, the first line of notes, the series and
  episode ("30-Day Challenges · Ep 3"), and a compact Stage Track once the
  video is past Idea. The stage comes from the idea's card, then its room,
  then Idea. VoiceOver reads "Not started" or "Stage: Filming".
- **Search, filters and sort** (`IdeaBoard`): `.searchable` over titles,
  notes and series names, ignoring case and accents. The toolbar menu has
  Sort By (Newest or Title, remembered), Show (All Ideas, Not Started or
  In Progress) and Series (Any, each series, or Not in a Series), plus
  Clear Filters. The icon fills while a filter is on. "No ideas match" has
  Clear Filters.
- **Tap opens the Video Room.** Editing moved to the context menu and to
  the room's title. Tapping the title opens "Rename Video", which renames
  the room and the linked idea (`TeamDesk.rename`).
- **Series:** ideas outside any series come first. Then each series gets a
  section headed by its name and progress ("4 of 10 published", counted
  over the whole series even while filtered). The header opens
  `SeriesView`: progress in words with a teal bar, the description and
  cadence, then every episode in order (by number, then unnumbered ones
  oldest first), each with its Stage Track.
- **Context menu:** Open Room, Start Script (or Open Script), Edit, Move to
  Series (each series with a checkmark, plus Take Out of Series), then
  Delete, which asks first. Moving makes the idea the series' next
  episode. The leading swipe actions are Open Room and Script, matching
  the menu's first items. The trailing swipe is Delete.
- **Removed:** the "Add to Pipeline" item. Opening the room makes the
  card for older ideas that don't have one.
- **Tests:** `IdeaBoardTests.swift`, 31 tests. They cover:
  - stage from the card, else the room;
  - search over titles, notes, series names, case and accents;
  - Not Started, In Progress, one series, no series, filters combined with
    search, and both sorts;
  - section order, series progress (also while filtered, and for an
    empty series) and episode order;
  - link splitting and the chip label;
  - a link being typed waits, then is taken whole;
  - Return saves and clears, a pasted link becomes the room's research
    note, and Move to Series gives the next episode.

  All 453 tests pass.

- **Checked in the Simulator (iPhone 17e, iOS 27.3, PERF_SEED data):**
  - Ideas tab → field → type → Return saved the idea, and the cursor
    stayed.
  - A link became the "youtube.com" chip, and the next Return saved the
    idea with the link as research.
  - Tapping a row opened its room. Renaming the room's title renamed the
    idea in the list.
  - The context menu and its Move to Series submenu worked.
  - Searching "challenges" showed the series section, "0 of 82
    published". Its header opened the series screen with Stage Tracks.
  - The In Progress filter worked and the filter icon filled.
  - Previews: Ideas, Empty (after loading), Rows at default size and AX5,
    and Series.
- **Not checked:** swipe actions by hand (they're built like Scripts'),
  VoiceOver by ear, Reduce Motion and Reduce Transparency with the
  settings actually on, a real paste from the system menu (simulated
  with typing), and iOS 17 and 18 (not installed).

---

### Reviewing proposals (prompt 53)

- **One Writer bar** (`WriterBar.swift`) floats at the bottom of the
  script page in `studioGlass`. It acts on the section the cursor was last
  in, or on the selection: Next Beat, Tighten, Hooks (in the hook only),
  Pacing and More (Outline Beats, the payoff check in the outro, Match My
  Style). With text selected it offers Tighten (Writer), Cut Filler (rules,
  no AI) and Close. While the Writer works, it becomes the presence line
  with Stop. It floats over the page, so swapping what it shows moves
  nothing, and it steps away while the creator types. The per-section
  "Ask the Writer" menus and `WriterMargin.swift` are gone.
- **Drafts sit where they'd go** (`InlineDrafts.swift`). Under the
  section's text they show in SF Pro with the Writer's tint line, the
  author, the badge, where the draft goes ("Adds to the end of the body",
  "Replaces your hook", "Replaces “…”"), and the "why". Accept puts the
  text into the page in the creator's style. Tighten and line rewrites
  can't sit inside the text editor itself, so they appear under the
  section and quote the passage they replace.
- **One amber button on the page** (`ScriptReview.amber`). Only the first
  waiting draft, in page order, gets an amber Accept. The page's next step
  is amber only when nothing is waiting. Every other Accept is secondary,
  and notes are never amber.
- **`ProposalDeck`** (`DesignSystem/ProposalDeck.swift`) shows one
  proposal at a time with "2 of 5", previous and next, one primary action,
  and quiet Edit and Skip buttons. Compare opens a sheet listing every
  proposal as plain text to pick from. VoiceOver can swipe up and down on
  the counter to page. At accessibility sizes the header stacks. The deck
  is used for:
  - the alternate hooks ("Use This Hook");
  - Packaging titles ("Keep") and thumbnail briefs ("Use This Brief"). The
    brief's deck is amber only when no titles are waiting;
  - the Analyst's lessons (`LessonPager` rebuilt on it).
- **Undo for a few seconds** (`Theme.Motion.undoWindow`, 5 s):
  - Writer Accept, Got It and Dismiss. Using one hook sets the others
    aside, and Undo brings them all back. The room is told only once the
    window closes, or right away when the next decision comes or the
    screen closes.
  - Undoing an Accept takes the text back out only if it hasn't been
    changed since. Otherwise it says why and points to the keyboard's Undo.
  - Rules rewrites, room brief dismissals, Packaging skips and lesson
    skips.
- **"Why" in full:** `EvidenceLine` shows one line, and a tap opens every
  piece of evidence in full. It's used on every `ContributionCard`, draft,
  deck page and lesson.
- **Margin notes:** pacing and payoff notes have only "Got It". It changes
  nothing and can be undone.
- **Cards repeat, so they're never amber:** `ContributionCard`'s Accept is
  secondary everywhere now, and Edit is quiet.
- **Tests:** `ReviewingTests.swift`, 21 tests. They cover page order,
  hooks sharing one deck, notes never amber, one amber at a time, the next
  step only when nothing waits, placement text, Undo refusing after
  typing, deck paging, nothing changing before Accept, authors and labels,
  Accept/Undo, Dismiss/Undo, the window closing, hooks set aside and
  restored, Got It, rules Undo and lesson Undo. All 422 tests pass,
  including the honesty suites.
- **Checked in the Simulator (iPhone 17e, iOS 27.3):**
  - The bar acts on the hook. It steps away while typing and comes back
    after Done.
  - Hooks turns the bar into "Writer is writing three alternate hooks…"
    with Stop, and the draft starts streaming under the hook with the tint
    line.
  - Previews cover the drafts with one amber, the bar in all four states,
    the deck at default size and AX5, Packaging, and the editor at default
    size and AX5.
- **Found, not fixed (not part of this prompt):** in the Simulator, the
  real on-device model answered the Writer's alternate hooks with
  `TeamError.tooLong` ("That's too much for the Writer to read at once"),
  even on a 13-word script. The model reports an 8,192-token window and
  normal token counts, so the cause is probably in how the Writer's
  prompt or schema is counted (`PromptBudget`, `WriterPrompt`). Because of
  this, Accept and Undo were checked in tests and previews, not with a
  real model's draft.
- **Not checked:** VoiceOver by ear, Reduce Motion and Reduce Transparency
  with the settings actually on, and iOS 17 and 18 (not installed).

---

## 2. What's broken (or will break the moment it touches real data)

These aren't crashes. Each one shows an honest error state instead.

| Area                                                                       | What happens                                                   | Why                                                                                                      |
| -------------------------------------------------------------------------- | -------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------- |
| Signed-in Ideas, Scripts, Series, Pipeline, Home, Health Score, Coach      | "Couldn't load"                                                | The app calls `/api/v1/...` routes that don't exist in the web repo yet                                  |
| Signed-in Rooms, contributions, handoffs, Channel Memory, published videos | "This part of CreatorOS isn't available for your account yet." | Deliberate: no backend routes have been defined for them, and `LiveCreatorAPI` throws until they are     |
| Native email sign-in                                                       | Likely signs in, then every request fails                      | Better Auth's `bearer()` plugin isn't installed on the web app, so the token can't be used for API calls |
| Native Google / Discord sign-in                                            | Fails                                                          | `/api/v1/auth/mobile/{provider}` doesn't exist on the web app                                            |
| Native Delete Account (signed in)                                          | Fails                                                          | `DELETE /api/v1/account` doesn't exist. Signed out, it correctly opens the website instead               |
| Anything changed in the native screens while signed out                    | Lost when the app quits                                        | The mock API keeps data in memory only                                                                   |

## 3. What's missing

- **Hands-on testing.** Nobody has tapped through the app in the Simulator
  or on a phone yet: drag and drop, reminders firing, the widget on the
  Home Screen, the Share Extension from YouTube, Siri, app lock, VoiceOver
  and the largest text sizes.
- **Automated tests.** There's no unit test or UI test target. The team's
  honesty rules, the Analyst's math, Producer rows and stage sync are only
  checked by one-off scripts.
- **Backend routes** (web repo, not Xcode):
  - Bearer auth (`bearer()` plugin), mobile OAuth start and callback, and
    account deletion.
  - `/api/v1` for ideas, series, scripts, pipeline, dashboard, health score
    and coach.
  - Routes for video rooms, contributions, handoffs and Channel Memory.
  - `GET /videos/published` with dated view, like and comment captures for
    each video. This also needs a server job that snapshots YouTube numbers
    regularly; without one, the Analyst has nothing real to compare.
- **Pull to refresh on the Pipeline board.** The side-scrolling layout
  doesn't support it, so the board only reloads when you open the tab.
- **Contribution target `"takes"`.** Take Check summaries are posted with
  `target: "takes"`. If the server only accepts the older targets, it will
  reject them with a 400 and the room will show the summary as failed to
  sync. The server needs to add `"takes"` to the allowed targets in
  `/rooms/{id}/contributions` (no other fields change).
- **Takes are on this iPhone only.** The API has no route or field for
  takes, so they live in Application Support, one folder per account. They
  are re-keyed when a room gets its server id, deleted with the room, wiped
  on sign-out, and moved to the account when local data is uploaded. To sync
  them, the server would need `GET/POST/DELETE /rooms/{id}/takes` returning
  `{id, roomId, durationSeconds, source: "recorded"|"imported", createdAt,
videoUrl}`, plus file upload (signed upload URLs) and storage. That costs
  money, so it waits until there is revenue.
- **When a video was published.** Pipeline items have no `publishedAt`, so
  the app records the day on this iPhone. It uses YouTube's publish date
  when the video is linked, otherwise the day it was moved in the app, and
  otherwise the card's `updatedAt` the first time the app sees it in
  Published. A `publishedAt` field on `/pipeline` items (set when status
  becomes `"published"`) would make the Producer's week-after questions
  exact on every device.
- **Connecting YouTube natively.** Connecting happens on creatoros.onl in
  Safari. A mobile flow like sign-in would keep it in the app:
  `/api/v1/youtube/connect?state=<uuid>` opened in `ASWebAuthenticationSession`,
  returning to `creatoros://youtube-callback?state=…` (or `error=`).
- **Native Free Health Check.** Optional; it can stay on the web.
- **Localization.** English only.
- **App Store materials:** privacy policy link, privacy "nutrition labels",
  screenshots, description, review notes and a demo account for the
  reviewer.

## 4. Deliberately switched off

- **Private Cloud Compute:** `FeatureFlags.privateCloudComputeBuildEnabled
= false`. It needs the paid Apple Developer Program ($99/yr), the App
  Store Small Business Program and the Private Cloud Compute entitlement.
  It won't be turned on without your OK.

- **Ask About This:** a Labs toggle, off until the creator turns it on.
  It's free; it only needs Apple Intelligence to reword answers.

---

## 5. What to do next (in this order)

1. **A Simulator walkthrough.** Test each tab,
   drag and drop, reminders, the widget, sharing from Safari, Siri, app
   lock, VoiceOver and the largest Dynamic Type size. Fix whatever turns
   up.
2. **Request the backend work** in the project chat (web repo):
   - Install Better Auth's `bearer()` plugin.
   - Add `/api/v1` for ideas, series, scripts, pipeline, dashboard, health
     score and coach. The Swift side for these already exists and expects
     ISO-8601 JSON shaped like `Models.swift`.
   - Add `DELETE /api/v1/account` and the mobile OAuth routes.
3. **Test signing in for real** against those routes, and confirm a 401
   signs the user out cleanly.
4. **Add a test target** using Swift Testing. Cover the honesty rules
   (`TeamHonesty`, `StandupHonesty`, `AnalystHonesty`), `VideoComparison`,
   `ProducerStandup.rows`, `ProducerSchedule` and pipeline/room stage sync.
5. ~~**Team data routes:**~~ Done: rooms, contributions, handoffs and
   Channel Memory sync with `/api/v1` through the local store.
6. **Once real data loads reliably,** switch the main native screens on by
   default (Home, Ideas, Scripts, Pipeline, Coach). That's what gets the app
   past Guideline 4.2.

## 6. Long term

- **YouTube numbers for the Analyst:** a server job that stores dated
  captures of each published video. Check YouTube's API Services policies
  on how long stored statistics may be kept and how often they must be
  refreshed, and never derive a custom score from them.
- **Paid Apple Developer Program ($99/yr)** when you're ready to ship. You
  need it for TestFlight and App Store submission. It's also needed for
  push notifications, Sign in with Apple and Private Cloud Compute.
  - Apple's guideline 4.8 generally requires an equivalent privacy-focused
    login, such as Sign in with Apple, when an app offers Google or Discord
    sign-in. Plan for Sign in with Apple at the same time.
  - Check whether App Groups (used by the widget and the Share Extension)
    work on a real device under a free account. They work in the
    Simulator.
- **Private Cloud Compute**, once the paid program, Small Business Program
  and entitlement are in place. Then flip the build flag.
- **Offline support:** cache the last loaded data so the native screens open
  without a network, and queue edits to sync later.
- **Push notifications** (paid program): for example, when the Analyst has
  new numbers.
- **More widgets, and Live Activities:** for example, a filming-day
  countdown.
- **Teleprompter camera overlay:** record while reading.
- **iPad layout:** not needed for version 1.
- **Localization** before launch, and a VoiceOver run on a real device.
