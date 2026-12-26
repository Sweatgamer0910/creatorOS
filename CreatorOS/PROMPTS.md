# Prompts for building the native app in Xcode

Paste these into Xcode's coding assistant one at a time, in order. Each one
is a single focused step. After each step, run the app in the Simulator,
check it, and commit before starting the next. The assistant reads
`CLAUDE.md` for the rules, so the prompts stay short.

---

## Phase 1: Native foundation (no backend changes needed)

**1. iPhone-only and project hygiene**

> Read CLAUDE.md. Make the CreatorOS target iPhone-only (TARGETED_DEVICE_FAMILY = 1) for Debug and Release, and set the deployment target to iOS 17.0 if it isn't already. Don't change the bundle identifier. Build to confirm.

**2. Native tab bar around the web app**

> Read CLAUDE.md. Replace the single web view with a native TabView that has five tabs: Home (/dashboard), Ideas (/ideas), Scripts (/scripts), Pipeline (/pipeline) and Coach (/coach). Use SF Symbols, Theme colors and the amber tint. For now, each tab shows that route of the live site in its own WebShell, and every web view shares the default WKWebsiteDataStore so the user stays signed in across tabs. Keep the launch overlay, progress bar and offline screen working. Add a profile button in the top bar that opens /settings in a sheet. Hide the website's own bottom navigation when it's running inside the app by injecting a small CSS user script that hides the site's mobile nav bar (find its selector in ../src/components/NotchNav.tsx). Add haptic feedback on tab change.

**3. Face ID app lock**

> Read CLAUDE.md. Add an optional app lock using LocalAuthentication (Face ID, Touch ID or the device passcode as a fallback). Add a native Settings screen, reached from the profile button, with an "App Lock" toggle saved in AppStorage. When the lock is on, show a branded lock screen (Theme background, logo, "Unlock CreatorOS" primary button) when the app launches and when it returns from the background after 60 seconds or more. Add NSFaceIDUsageDescription to Info.plist. Respect Reduce Motion.

**4. Design polish pass on the shell**

> Read CLAUDE.md. Review ContentView, ShellViews and the new tab shell against the design system in Theme.swift and Components.swift. Replace the old Brand colors with Theme tokens, make sure every control has an accessibility label, check Dynamic Type at the largest accessibility size, and fix anything that looks off. Don't change behavior.

## Phase 2: Native screens on mock data (no backend needed yet)

**5. API layer with a mock**

> Read CLAUDE.md, "Talking to the backend". Create Services/CreatorAPI.swift with a `CreatorAPI` protocol for: listIdeas, createIdea, updateIdea, deleteIdea, listScripts, getScript, updateScript, listPipeline, moveContentItem(id, to status), dashboardSnapshot, coachInsights and healthScore, using the types in Models.swift. Add MockCreatorAPI, backed by in-memory SampleData with a short simulated delay, and inject it through the SwiftUI environment so it can be swapped for a live client later.

**6. Native Idea Lab**

> Read CLAUDE.md. Build Features/IdeaLab: a native list of ideas from CreatorAPI with pull to refresh, a quick-capture field at the top (Return saves), swipe to delete with confirmation, tap to edit title and notes in a sheet, and an EmptyStateView that teaches. Optional series and episode number on each idea. Add success haptics on save. Use an @Observable IdeaLabModel. Show it in the Ideas tab behind a "Native (beta)" toggle in Settings, so the web version stays the default until the API is live.

**7. Native Script Studio and Teleprompter**

> Read CLAUDE.md. Build Features/ScriptStudio: a list of scripts and an editor with four sections (Hook, Intro, Body, Outro), each with its own word count, a "mark complete" toggle and focus mode (expand one section, collapse the others). Show the total estimated read time at about 150 wpm, labeled as an estimate. Then build Features/Teleprompter: a full-screen, auto-scrolling view of the combined script with play/pause, a speed slider, an optional mirrored mode, large adjustable text, and the screen kept awake while it's playing. Use mock data through CreatorAPI.

**8. Native Pipeline board**

> Read CLAUDE.md. Build Features/Pipeline: the five PipelineStatus stages as horizontally paged columns of cards (title, due date, links to the idea or script). Support drag and drop between stages with an impact haptic on pick-up and a selection haptic on drop, plus a context menu with "Move to…". Show overdue dates in amber. Use mock data through CreatorAPI.

**9. Native Home and Growth Coach**

> Read CLAUDE.md. Build Features/Home: a Health Score ring card (score, label, summary, InsightBadge), key channel stats with Swift Charts sparklines that only plot real trendData, and a "Next up" card showing the nearest pipeline due date. Build Features/Coach: a feed of CoachInsight cards, each with an InsightBadge, the message, the optional evidence, and a sparkline when trendData exists. Every insight must show its label. Use mock data.

## Phase 3: Native-only features

**10. Local reminders for due dates**

> Read CLAUDE.md. Add Services/Reminders.swift using UserNotifications to schedule local notifications for pipeline items with due dates ("Filming day: <title>" at 9 AM on the due date). Ask for permission only the first time the user turns on reminders from Settings, never at launch. Tapping a notification opens the Pipeline tab. No push notifications.

**11. Share Extension: save to Idea Lab**

> Read CLAUDE.md. Add a Share Extension target, "Save to CreatorOS", that accepts a URL or text (for example a YouTube link shared from the YouTube app), shows a small native sheet with an editable title, and saves the idea. Until the live API exists, queue it in a shared App Group container and have the main app import queued ideas on launch. Tell me if this capability needs the paid developer account before enabling it.

**12. Home screen widget**

> Read CLAUDE.md. Add a WidgetKit extension with a small widget ("Next video due": title, stage, days left) and a medium widget (that plus the Health Score), styled with Theme. Read from the shared App Group snapshot the app writes when it refreshes. Tell me if any capability needs the paid developer account.

**13. Siri / App Intents**

> Read CLAUDE.md. Add an App Intent, "Add a video idea to CreatorOS", that takes a title and saves it the same way the Share Extension does, plus an App Shortcut phrase so it works from Siri and Spotlight.

## Phase 4: Live data (needs backend work first)

**14. Live API client** (only after the web repo has `/api/v1` and bearer auth)

> Read CLAUDE.md. Implement LiveCreatorAPI against https://www.creatoros.onl/api/v1 using URLSession, JSON with ISO-8601 dates, and `Authorization: Bearer <token>`, with the token stored in the Keychain. Map 401 to a signed-out state. Switch the native screens from MockCreatorAPI to LiveCreatorAPI when a token exists.

**15. Native sign-in**

> Read CLAUDE.md. Build a native sign-in screen: email and password with validation, plus "Continue with Google" through ASWebAuthenticationSession returning to a custom URL scheme. Save the bearer token in the Keychain. Add sign out and a "Delete account" entry in Settings.

---

# Part 2: The team

Prompts 1 to 15 build the app's tools. Prompts 16 onward turn those tools
into a team: six AI teammates (the Writer, Researcher, Packager, Director,
Producer and Analyst) who share one memory of the channel, work inside one
room per video, and hand work to each other. Read "The team" in CLAUDE.md
before starting. Run these only after 1 to 15 are done.

The AI is Apple's Foundation Models framework: on-device, free, private, no
API key. It needs iOS 26 or later and an Apple Intelligence device, so every
AI feature checks availability and falls back gracefully. The app's
deployment target stays at iOS 17.

## Phase 5: Team foundation

**16. Team data layer**

> Read CLAUDE.md, "The team". Add three model types to Models.swift: `VideoRoom` (id, title, stage as PipelineStatus, optional ideaID, scriptID and contentItemID, brief, titleOptions, shotList, createdAt, updatedAt), `Contribution` (id, roomID, author as a `Teammate` enum with writer, researcher, packager, director, producer, analyst; kind as InsightKind; confidence as InsightConfidence; evidence as [String]; body; target such as a script section or "brief"; status: proposed, accepted, edited or dismissed; createdAt) and `ChannelMemoryEntry` (id, category: voice, audience, format, lesson or avoid; text; source: you or a teammate; createdAt). Add list, create, update and delete methods for all three to the CreatorAPI protocol and MockCreatorAPI, with SampleData for a believable channel, and stub them in LiveCreatorAPI with a clear TODO (the backend routes come from project Claude). Give each Teammate a display name ("the Writer"), an SF Symbol and a Theme tint token. No UI yet.

**17. Team engine**

> Read CLAUDE.md, "The team". Create Services/Team/: a `TeamEngine` that wraps Apple's Foundation Models framework behind `if #available(iOS 26, *)` and exposes `availability` (ready, deviceNotEligible, appleIntelligenceOff, modelNotReady, unsupportedOS). Define a `TeammateRole` protocol with `instructions`, a list of read-only `Tool`s, and a typed response. Make a `@Generable` `DraftContribution` struct (kind, confidence, evidence, body) so every model answer arrives already labeled, then convert it to `Contribution` in code: cap confidence at Exploratory when evidence is empty, and turn any Fact without evidence into a Hypothesis. Add read-only tools: readChannelMemory, readRoom, readScriptSection and listPastTitles. Stream partial output so text can appear as it is written. Add `MockTeamEngine` with canned answers for previews, the Simulator without Apple Intelligence and older iPhones. Inject it through the environment like CreatorAPI.

**18. Contribution card and presence**

> Read CLAUDE.md, "The team". Build DesignSystem/TeamComponents.swift: a `ContributionCard` (teammate glyph and name, InsightBadge, the body, a one-line "why" from the evidence, and Accept, Edit and Dismiss actions with haptics), a `TeammatePresence` pill ("Writer is drafting the hook…" with a soft shimmer that becomes a plain fade under Reduce Motion), and `StreamingText`, which reveals streamed text line by line with a gentle ink-settle. Add a `TeamUnavailableView` that explains honestly why drafting is off and what still works. Add all of them to the Design Gallery with previews.

**19. Channel Memory and onboarding interview**

> Read CLAUDE.md, "The team". Build Features/ChannelMemory: a screen in Settings listing memory entries by category, each editable and deletable, with an explanation that every teammate reads this. Add a five-question onboarding interview (who your viewers are, how you talk, your format, what you never do, a video you're proud of and why), one question per screen with large type, that saves answers as entries. Offer it after sign-in and from the empty state. Nothing in memory is ever hidden from the user.

**20. The Video Room**

> Read CLAUDE.md, "The team". Build Features/VideoRoom: one screen per video that links its idea, script, pipeline item and team work. At the top: the title and a stage strip (Idea → Scripted → Filming → Editing → Published) you can tap to move stages. Below: sections for Brief, Script, Packaging and Shot list, each opening its existing editor or teammate, and an Activity feed of contributions and handoffs ("Researcher finished the brief and handed it to the Writer"). Add "Open room" to ideas, scripts and pipeline cards, and create a room automatically when an idea is saved. Keep the existing tabs; the room ties them together.

## Phase 6: The Writer

**21. The Writer in Script Studio**

> Read CLAUDE.md, "The team". Add the Writer to the Script Studio editor. With the brief and Channel Memory as context it can: draft an outline of beats for each section; "draft the next beat" in the user's voice; offer three alternate hooks; tighten a selected paragraph; and leave margin notes on pacing and on whether the outro pays off the hook. Drafts stream into the margin as ContributionCards with StreamingText and never change the user's text until they tap Accept; Edit pulls the draft into the page for changes. Keep each request small (one beat or one section) so it fits the on-device context window, and count tokens before sending. Show TeamUnavailableView in place of the Writer's controls when the engine isn't ready.

## Phase 7: The rest of the crew

**22. The Researcher**

> Read CLAUDE.md, "The team". Add the Researcher. When a room is created from an idea, it drafts a brief: the angle, the viewer's question, what the user's past videos already covered (from listPastTitles), three to five talking points, and open questions for the user. Links and text saved through the Share Extension go to the room's research notes and the Researcher summarizes them. It never browses the web. When the user accepts the brief, post a handoff to the Writer in the room's activity.

**23. The Packager**

> Read CLAUDE.md, "The team". Add the Packager to the room's Packaging section: five title options in the user's style, each with a one-line reason and a label; a text-only thumbnail brief (subject, emotion, at most four words of text, colors); and a thumbnail check on an image the user picks from Photos, run on device with Vision, that reports text size and contrast as plain measured Facts. No image generation and no claims about click-through rate.

**24. The Director**

> Read CLAUDE.md, "The team". Add the Director. From the final script it builds a shot list (A-roll, B-roll and screen recordings per beat) and a filming checklist, both editable, then offers "Start filming", which opens the Teleprompter with that script. The checklist part is rules-based and works on every device; only the shot suggestions need the engine.

## Phase 8: Producer and Analyst

**25. The Producer's standup**

> Read CLAUDE.md, "The team". Put the Producer at the top of Home: a short daily standup with what is due, what is stuck (a room with no change in 7 days), and what the team drafted since the last visit, each row opening its room. Build the list in code; the engine only phrases it, and with no engine show the same rows without phrasing. Route due-date reminders and the widget's "next video" through the Producer.

**26. The Analyst**

> Read CLAUDE.md, "The team". Turn the Coach into the Analyst. For a published video, show YouTube's own numbers with an "as of" date, compared with the user's previous videos using simple math only (for example "views in the first 7 days, versus your average of the last 10"). Then let the Analyst write one to three labeled lessons the user can save to Channel Memory. Never invent a score from YouTube data, and never plot data that isn't real.

## Phase 9: After the $99 account

**27. Private Cloud Compute**

> Read CLAUDE.md, "The team". Behind a feature flag that defaults to off, let the Writer and Researcher use `PrivateCloudComputeLanguageModel` on iOS 27+ for longer drafts, with the on-device model as fallback when offline or out of quota. Show the user's daily usage quietly in the Writer's panel using the framework's quota status. Tell me before enabling it, because it needs the paid developer account, the App Store Small Business Program and the Private Cloud Compute entitlement.

---

# Part 3: Ready for users (prompts 28 to 41)

Parts 1 and 2 built every screen on mock data. Part 3 makes the app real,
adds the filming tools that set it apart from YouTube Studio, and gets it
through App Review. Same routine as before: one prompt at a time, run it in
the Simulator (and on your iPhone where the prompt says so), commit, then
move on.

The JSON API now lives on `main` of the web repo under `/api/v1`. Its shape
is locked by `src/app/api/v1/contract.test.ts`, so if the app and the server
ever disagree, that test file is the source of truth (the team routes are
in `team.contract.test.ts` next to it). The team routes and
`/videos/published` are on `main` too.

## Phase 10: Make it real

**28. Live data**

> Read CLAUDE.md, "Talking to the backend". Point LiveCreatorAPI at the live API and make it the default when the user is signed in (keep MockCreatorAPI for previews and signed-out demo mode). For every endpoint it calls, check that decoding works against the real JSON: responses can include extra keys (for example `series`, `workspaceId`, `isEstimate`) that the models should ignore, list endpoints return bare arrays, and `dashboard.history` currently has only one point, so the stats card must look right with a single capture and show no trend line until there are two. Dates are ISO-8601 with fractional seconds. Map 401 to signing the user out, and show a calm inline error with Retry for network failures, never a blank screen. Also wire `listPublishedVideos` to `GET /videos/published`. Leave the team methods throwing `notAvailableYet` until prompt 32.

**29. A test target**

> Read CLAUDE.md. Add a unit test target using Swift Testing (`import Testing`). Cover the rules that must never break: the honesty checks for the team, the standup and the Analyst (no invented numbers, every contribution labeled); the video comparison math; ProducerStandup rows and ProducerSchedule; stage sync between ideas, scripts and pipeline; and decoding of every API response, using a URLProtocol stub that serves sample JSON copied from the web repo's contract test. Tests must run without network or the on-device model. Make `Cmd+U` pass.

**30. Offline-first storage**

> Read CLAUDE.md. Add a local store with SwiftData (iOS 17) that caches ideas, scripts, series, pipeline items, rooms, contributions and Channel Memory. Screens read from the store first, so the app opens instantly and works with no signal. Edits save locally at once and go into an outgoing queue that syncs when the network returns, with last-write-wins on `updatedAt` and a small "Waiting to sync" marker on unsynced items. Signed-out users keep their data on device across launches instead of in memory. When a signed-out user signs in, offer to upload what they made. Sign-out and account deletion wipe the store.

**31. Native screens on by default**

> Read CLAUDE.md. Make the native Home, Ideas, Scripts, Pipeline, Coach and Video Room screens the default for everyone and remove their Labs toggles. Keep Settings > Labs only for features that are still experimental (and the web view fallback for screens that aren't native yet). Remove dead code paths that only existed to switch between web and native for these screens.

**32. Team on the live backend**

> Read CLAUDE.md, "The team" and "Talking to the backend". Wire rooms, contributions, handoffs and Channel Memory in LiveCreatorAPI to `/api/v1/rooms`, `/api/v1/rooms/{id}`, `/api/v1/rooms/{id}/contributions`, `/api/v1/contributions/{id}`, `/api/v1/rooms/{id}/handoffs`, `/api/v1/memory` and `/api/v1/memory/{id}`, through the offline store from prompt 30. Methods: rooms GET and POST; a room GET, PATCH (send the whole VideoRoom) and DELETE; contributions GET and POST under the room, then PATCH (whole Contribution; only body and status change) and DELETE at `/contributions/{id}`; handoffs GET and POST under the room; memory GET and POST, then PATCH (whole entry; category and text change) and DELETE at `/memory/{id}`. POSTs return 201 with the saved record and DELETEs return 204. The server re-applies the evidence rule, so a Fact without evidence comes back as an exploratory Hypothesis. Remove the matching `notAvailableYet` throws. Add decoding tests for each.

## Phase 11: Filming (the reason to install the app)

**33. Filming Mode**

> Read CLAUDE.md. Build Features/Filming: record video with AVFoundation while the Teleprompter runs as a translucent overlay near the front camera. Include a front/back camera switch, a mic picker (built-in, wired, Bluetooth, USB-C mics) with a live level meter, a framing grid, and a warning when the picture looks blurry before recording (a quick Vision sharpness check, labeled as a hint). On iOS 17.2+ let AirPods stem presses and volume buttons start and stop recording with `onCameraCaptureEvent`. Save each take to the room with its duration, and let the user also import an existing take from Photos. Add the camera, microphone and photo library usage strings to Info.plist in plain words. The Director's "Start filming" opens this screen.

**34. Take Check**

> Read CLAUDE.md. Build Take Check for any recorded or imported take. On iOS 26+ transcribe it on device with `SpeechTranscriber` (gate with #available; on older systems show the feature as unavailable). Align the transcript to the script in plain code (word-level sequence alignment, not the language model) and show: lines skipped, lines added (ad-libs), words per minute for each section, and long pauses, with tappable timestamps that seek the video. Let the user mark the best take per section and send the summary to the room as a Fact contribution from the Director. Nothing leaves the device.

## Phase 12: Creator habits

**35. Ready-to-film buffer and Break mode**

> Read CLAUDE.md, "The team". On Home, show how many videos are ready to film (script final, shot list done) against a target the user sets, with the Producer nudging gently when the buffer is low. Add Break mode in Settings: it pauses reminders and standup nudges for a chosen number of days and shows a quiet "On a break until…" banner. No streaks, no guilt copy.

**36. Script tools and version history**

> Read CLAUDE.md, "The team". In the Script Studio editor add: a beat outline sidebar you can reorder; "flag generic lines" (rules first: clichés, filler openers, repeated words; the Writer adds suggestions where the engine is available); "tighten this" on a selection; and "match my style" that uses two of the user's past scripts as examples within the token budget. Every tool has a non-AI fallback or a clear unavailable state. Add version history: keep a snapshot on each save (stored locally, newest 50), with a list to preview and restore.

**37. Light retrospective and no-channel mode**

> Read CLAUDE.md, "The team". Seven days after a video moves to Published, the Producer asks three short questions (what worked, what to change, how filming felt) and saves the answers to Channel Memory as the user's own notes. Then make the whole app useful without a connected YouTube channel: Home, the Analyst and the health score show friendly "Connect your channel to see this" states, and ideas, scripts, rooms, filming and Take Check work fully.

## Phase 13: Launch readiness

**38. First-run onboarding**

> Read CLAUDE.md. Build a short first-run flow (three or four screens, skippable): what CreatorOS does, sign in or continue without an account, connect a YouTube channel (optional), and a quick Channel Memory interview offer. Ask for notification, camera and microphone permission only at the moment a feature first needs them, never on launch. Use Theme motion, and respect Reduce Motion.

**39. Accessibility and performance**

> Read CLAUDE.md. Audit every screen: VoiceOver labels and order, Dynamic Type up to the largest accessibility sizes without clipping, 44pt touch targets, color contrast against Theme backgrounds, and Reduce Motion and Reduce Transparency. Then profile with Instruments: cold launch under one second to first content from the offline store, smooth scrolling on long lists, and no main-thread work over 16ms. Add MetricKit to log hangs and crashes on device (no third-party analytics). List what you changed.

**40. App Store compliance**

> Read CLAUDE.md. Prepare for App Review. Add `PrivacyInfo.xcprivacy` to the app, widget and share extension with the required-reason APIs they use (UserDefaults, file timestamps and so on). Check every Info.plist usage string reads like a person wrote it. Write `docs/APP_STORE.md` with: the privacy nutrition labels (what's collected, linked to the user, used for tracking: none), age rating answers, the App Review notes and a demo-account section for Ayaan to fill in, the in-app account deletion path (Settings > Account > Delete account), and a screenshot shot list. Because the app offers Google sign-in, add Sign in with Apple behind a flag that defaults to off, with a note that it needs the paid developer account and must be turned on before submission (guideline 4.8). Confirm the App Group is shared by the app, widget and share extension.

**41. End-to-end tests and a QA script**

> Read CLAUDE.md. Add a UI test target with XCUITest covering the core flows on mock data: first run, add an idea, open its room, write a script section, accept a Writer draft, move the video through the stages, start filming (Simulator: check the screen opens), and delete the account. Then write `docs/QA_CHECKLIST.md`: a manual pass on a real iPhone covering sign-in with email, Google and Discord, offline use and resync, filming with AirPods, Take Check, widget, Share Extension, Face ID lock and account deletion. Ayaan runs it before every TestFlight build.

---

# Part 4: Premium (prompts 42 to 63)

Parts 1 to 3 made every feature exist. Part 4 makes the app feel like one
product: fewer things on screen, a clear next step everywhere, real charts,
and iOS 26 and 27 done properly. The rules are in `DESIGN.md`. The audit and
the reason for each prompt are in `docs/PREMIUM_PLAN.md`.

**Order:** run 42 to 61 first, then go back to 40 and 41. App Store
screenshots and UI tests should be made from the finished design. 62 and 63
are optional experiments.

**Before you start:** merge PR 16 (due dates) in the web repo. Prompt 43
needs it live.

**Every prompt ends the same way:** the assistant works through "Definition
of done" in `DESIGN.md`, tells you what it couldn't check, commits, and
stops. Run the app yourself before the next one. If a screen looks wrong,
say what's wrong in plain words and let it fix that before you move on.

| Phase                 | Prompts  | Priority |
| --------------------- | -------- | -------- |
| 14. Close the loop    | 42 to 43 | P0       |
| 15. The design system | 44 to 46 | P1       |
| 16. The screens       | 47 to 57 | P1       |
| 17. The finish        | 58 to 61 | P2       |
| 18. Experiments       | 62 to 63 | P3       |

## Phase 14: Close the loop (P0)

Today you can't start a script, put a video in the Pipeline or set a due
date on the phone. Home, reminders and the widget depend on all three.

**42. Start a video and its script on the phone**

> Read CLAUDE.md and DESIGN.md. The app can't create a script or a pipeline card, so a new user can save an idea and then gets stuck. Fix the whole path.
>
> 1. Data: add `createScript(title:ideaID:)` (`POST /scripts` with `{title, ideaId?}`, returns 201 and the Script), `createContentItem(title:ideaID:scriptID:)` (`POST /pipeline` with `{title, ideaId?, scriptId?}`, returns 201 and the ContentItem) and `linkContentItem(id:ideaID:scriptID:)` (`PATCH /pipeline/{id}` with `{link: {ideaId, scriptId}}`, where both keys are always sent and a missing link is an explicit JSON null) to `CreatorAPI`, `MockCreatorAPI`, `LiveCreatorAPI` and `CachedCreatorAPI`.
> 2. Offline: both creates must work with no signal, using local ids and the outgoing queue like ideas do. When a local id becomes a server id, every link to it (the script's idea, the card's idea and script, the room's idea, script and card) must follow, and a parent must sync before its children. Include locally made scripts and cards in the "Upload what you made" flow.
> 3. One place creates cards: when an idea is saved (Idea Lab, share sheet or Siri), `TeamDesk.openRoom` also creates its pipeline card in the Idea stage and links it to the room. Never create a second card for an idea that already has one.
> 4. Screens: add "Start Script" to the Video Room's script section, the idea's context menu, and a + button in the Scripts tab that offers "From an idea" or "Blank script". It creates the script, links it to the room and card, and opens the editor with the hook focused. Older ideas with no card get "Add to Pipeline" in their context menu.
> 5. Copy: remove the text that tells people to start a script on the web, and check that the Pipeline's empty state ("Save an idea in Idea Lab and it starts here") is now true.
>
> Done when: starting in airplane mode with an empty account, I can save an idea, start its script, write a hook, see the card on the Pipeline, go back online, and everything syncs once with no duplicates. Add tests for the id re-linking, the sync order and the no-duplicate rule.

**43. Due dates you can set**

> Read CLAUDE.md and DESIGN.md. Nothing in the app can set a due date, yet Home, reminders and the widget all read one. The server now accepts `dueDate` on `PATCH /pipeline/{id}` (an ISO-8601 date-time, or null to clear it; leaving the key out keeps it) and on `POST /pipeline`.
>
> 1. Add `setDueDate(id:to:)` through `CreatorAPI`, mock, live and the offline store. Encode null explicitly when clearing: Swift's synthesized Codable drops nil keys, which would silently keep the old date. The queued update for a card currently sends only its status, so make it send status and due date together. Store the chosen calendar day at 12:00 in the creator's time zone.
> 2. Build one `DueDateSheet`: a graphical DatePicker, quick choices (Tomorrow, This weekend, Next week), and Remove Date. Medium detent, large at accessibility text sizes. Open it from the pipeline card (tap the date, or "Set Due Date" in the context menu), the Video Room header and the Home hero.
> 3. After a change, reschedule reminders and refresh the widget. If reminders are off, offer them once, inline, in the sheet. Ask for permission only if the creator taps that offer.
> 4. Make overdue look the same everywhere: `danger`. The Pipeline currently shows it in amber.
>
> Done when: setting, changing and clearing a date works offline and online, and shows on Home, the card, the room, the reminder and the widget. Add tests for encoding null, for the noon rule across a daylight-saving change, and for the queued update.

## Phase 15: The design system (P1)

**44. Design system: Studio**

> Read CLAUDE.md and DESIGN.md. Bring the design system in line with DESIGN.md before touching any screen. Work only in `DesignSystem/`, `Theme.swift` and the Design Gallery, except for replacing `Eyebrow` as described.
>
> 1. `StageTrack`: five segments from Idea to Published. Done segments are teal, the current one is amber, upcoming ones are `border`. Sizes: compact (a thin line for rows), regular (with the current stage's name) and interactive (tap a stage to move, replacing `StageStrip`, with 44pt targets). Filling animates when the stage changes. VoiceOver reads "Stage: Filming, 3 of 5" and the interactive size offers each stage as an action.
> 2. `SectionHeader`: a title in title case, with an optional trailing action. Replace every `Eyebrow` on app screens with it, or delete the eyebrow where the content is obvious. Keep `Eyebrow` only if the widget still needs it.
> 3. `Theme.Font.writing` and `writingLarge`: New York through `design: .serif` on Dynamic Type styles. Change `metric` and `metricSmall` to SF Pro with monospaced digits.
> 4. `studioGlass(in:interactive:)`: `glassEffect` on iOS 26 and later, a solid `surfaceRaised` with a hairline border on iOS 17 and 18 and under Reduce Transparency. Include a clear variant for the camera.
> 5. `RowGroup`: one surface holding rows with hairline separators, so screens stop stacking a card per item.
> 6. Buttons: keep `.creatorPrimary` and `.creatorSecondary`, add `.creatorQuiet` (text only, 44pt target) and use it for every hand-built "Dismiss"-style button. Give all three a clear disabled look.
> 7. `InsightBadge`: quieter. Plain muted text with a small symbol per kind, no tinted box, and no amber or teal. The kind and confidence are always readable. Make sure it still meets 4.5:1 contrast.
> 8. `EmptyStateView`: the symbol becomes `textMuted`.
>
> Show everything in the Design Gallery at default size and AX5. Done when no screen file uses `Eyebrow`, no raw values were added outside `Theme`, and the app builds and looks intact.

**45. Navigation and Liquid Glass**

> Read CLAUDE.md and DESIGN.md, rules 5 and 10. The app is built with Xcode 27, so system bars and sheets already use Liquid Glass on iOS 26 and later. Make the app work with that instead of around it. Keep iOS 17 working, with `#available` checks.
>
> 1. Large titles on the five tab roots, inline deeper in. Remove any custom background sitting behind a bar, and let content scroll under the bars.
> 2. `tabBarMinimizeBehavior(.onScrollDown)` on iOS 26. Tapping the current tab again returns to its root, then scrolls to the top. Keep each tab's navigation path when switching.
> 3. Rename the Coach tab to "Growth" with the symbol `chart.line.uptrend.xyaxis`. Keep the raw value `coach`, so saved reminders and links still open it. The Analyst stays the teammate inside it.
> 4. Rename the Scripts editor's title from "Script" to the script's own title once the header scrolls away. Do the same for the Video Room.
> 5. Sheets: detents that fit the task, a drag indicator, and no custom background. Attach every confirmation dialog to the control that opened it, and add the missing one when deleting a Channel Memory entry.
> 6. Group toolbar buttons by job and use `ToolbarSpacer` on iOS 26. Never mix text and icon buttons in one group.
> 7. Give custom bottom bars `safeAreaBar` on iOS 26 and `safeAreaInset` before that, so the scroll edge effect works.
>
> Done when: text stays readable under every bar while scrolling, at both ends of the system's Liquid Glass setting and with Reduce Transparency on.

**46. Loading, motion and haptics**

> Read CLAUDE.md and DESIGN.md, rules 8 and 9. The app has 23 bare spinners, no skeletons and no connected transitions. Fix that centrally.
>
> 1. A `Skeleton` modifier that uses `.redacted(reason: .placeholder)` on the real layout, appears only after 200 ms and only when nothing is cached, and holds still under Reduce Motion. VoiceOver hears "Loading" once. Use it on Home, Ideas, Scripts, Pipeline, Growth, the Video Room and Channel Memory. Placeholder shapes must never show numbers or titles that could be read as real.
> 2. A `zoomTransition` helper around `matchedTransitionSource` and `.navigationTransition(.zoom)` for iOS 18 and later, a normal push on iOS 17 and under Reduce Motion. Use it when opening an idea's room, a script, a pipeline card and a published video.
> 3. `.contentTransition(.numericText())` on counts and stats that refresh in place.
> 4. Go through every `sensoryFeedback` and `Haptics` call and match the table in DESIGN.md. Haptics follow the real result, not the tap. Remove any that don't match.
> 5. Remove decorative motion that the table doesn't list.
>
> Done when: launching with cached data shows no spinner and no skeleton flash, and every row in the table works with Reduce Motion on and off.

## Phase 16: The screens (P1)

**47. Home: what should I do next?**

> Read CLAUDE.md and DESIGN.md. Home stacks five or more equal cards today, each with an amber label, and the most useful one, Next Up, can't be tapped. Rebuild it around one answer. Keep every existing data rule (ProducerStandup, FilmingBuffer, ProducerRetro, BreakMode).
>
> From the top:
>
> 1. Large title: today's date in words. If `GET /me` returns a name, add a short "Good evening" with their first name above it. Its shape is `{user: {id, name, email, image}, workspace, youtubeConnected}`. Cache the name in the local store and clear it on sign-out.
> 2. **The hero:** the next video. Title in large type, its Stage Track, when it's due, and one amber button with the next real step. Put that rule in a pure, tested `NextStep` type: no script → Start Script; script unfinished → "Finish the intro" (the first incomplete section); script done and no shot list → Plan the Shots; ready → Start Filming; filming with takes → Move to Editing; editing → Mark as Published. Choose the overdue or soonest dated video, then the one changed most recently. The hero opens the room, and the button goes straight to the step.
> 3. **Today:** the standup as one `RowGroup`, at most three rows, then "Show All". The Producer's sentence sits on top with its badge. Move the counting explanation behind an info button.
> 4. **Ready to film:** one row with the count and meter. Tapping it opens the full buffer screen with the target and the closest videos.
> 5. **Your channel:** subscribers and views side by side with sparklines, "as of" time, and the health score as a row. Tapping opens channel detail. Prompt 49 builds that screen, so until then open the Growth tab.
> 6. **One insight:** the top one from Growth, if there is any.
>
> The break banner, the week-after question and sync errors stay, above Today, one line each. With no channel, section 5 is one row that connects it. With nothing made yet, the hero is quick capture: "What's your next video about?"
>
> Done when: at the default size on a standard iPhone, the hero, its button and at least one Today row show without scrolling, there is one amber button, and `NextStep` is tested for every stage.

**48. Growth: an advisor, not a feed**

> Read CLAUDE.md, "The team", and DESIGN.md, rules 6 and 7. Today the Growth tab (the old Coach) is a list of cards with nothing to tap. Turn it into prioritized advice that leads somewhere.
>
> 1. Lead with one sentence that code writes from real captures, then the main chart in small form. Prompt 49 makes it open channel detail.
> 2. **Try next:** the open recommendations, best supported first. Order them in code: recommendations before hypotheses, then confidence, then server order. Show the first in full and the rest as rows.
> 3. Every insight opens a detail sheet: the message, the badge, the evidence, the chart if `trendData` exists, and one next step mapped in code from the insight's stable id (for example `recommendation-consistency` → set a due date for the next video; `recommendation-momentum` → start an idea; `hypothesis-decline-reason` → compare recent videos). Unknown ids show no button.
> 4. **Progress:** the creator can mark one Trying, Done or Not for Me. Keep it on this iPhone per account, with dates, like PublishLog. "What you've tried" lists them. When something is marked Done, offer one optional question, "What happened?", saved word for word to Channel Memory as a lesson from the creator. Never claim the action caused a change in the numbers.
> 5. **Videos:** published videos as a `RowGroup`, sortable by newest or most views.
> 6. **What the numbers say:** facts and patterns, as quiet rows.
>
> There is no chat box. Done when every insight is tappable, every button does something real, the no-channel and too-little-data states teach, and ordering, mapping and progress are tested.

**49. Channel detail: charts you can touch**

> Read CLAUDE.md and DESIGN.md, rule 6. Build `Features/Growth/ChannelDetailView`, opened from the channel section on Home and the chart in Growth (connect both now). Use Swift Charts and only the `dashboard.history` captures, which cover at most 30 days.
>
> 1. A metric picker: Views, Subscribers, Videos.
> 2. A range picker: 7, 14 and 30 days. Offer a range only when captures exist beyond the shorter one. Never offer 90 days or a year, because YouTube's policy means that data isn't kept.
> 3. The value and date in large type, then the sentence, then the chart: a line with a point at each real capture, y-axis labels, a few dates, and a gap where a day has no capture. Don't draw across a gap of more than two days.
> 4. Scrub with `chartXSelection`: a rule and a marker snap to the nearest capture, the header shows that capture's value and date, and there's a selection haptic per point. Letting go returns to the latest.
> 5. Mark the days videos were published, from `listPublishedVideos`, as small symbols on the time axis. Tapping one shows the title and opens the video. The caption says "Published on this day" and nothing about cause.
> 6. A table view of the same captures behind a toolbar button.
> 7. Accessibility: `accessibilityChartDescriptor` for audio graphs, each point reachable by VoiceOver, and a summary label.
> 8. With one capture: the number, "as of", and when the trend will appear. No chart.
>
> Use the same line, colors and shape as the small sparklines. Done when it's smooth at 30 points, and range availability, gap handling and the sentence are tested, including flat and falling data.

**50. Video analysis: what happened, compared with you**

> Read CLAUDE.md and DESIGN.md, rule 6. Rebuild `VideoAnalysisView` on the chart from prompt 49.
>
> 1. Hero: the title, publish date and view count with "as of".
> 2. The comparison comes first and in words: "12,400 views in the first 7 days. Your last 10 averaged 9,800." Under it, two horizontal bars, this video and your average, on one scale. Keep `VideoComparison`'s existing math and minimums. Likes and comments follow as rows. Don't add percentages, ratios or a score.
> 3. The captures chart, with the same scrubbing.
> 4. Lessons one at a time in a small pager (prompt 53 turns it into a shared component), with one amber "Save to Memory", plus Edit and Skip as quiet buttons. A saved lesson shows its done state and moves on.
> 5. Two links at the end: open the video's room, and start an idea from this video.
> 6. Move the method notes behind one "How this is worked out" row. Keep every fact that's in them now.
>
> Done when the too-new, no-comparison, hidden-likes and no-Apple-Intelligence states all look designed, and the honesty tests still pass.

**51. Script library**

> Read CLAUDE.md and DESIGN.md. The Scripts tab is a flat list. Make it a library.
>
> 1. Group by Writing, Ready (every written section is complete) and Filmed (its card is past Filming). Hide empty groups.
> 2. Each row: the title, the first line of the hook in `Theme.Font.writing`, a compact Stage Track, read time, and when it was last edited.
> 3. `.searchable` across titles and all four sections, with the matching line shown. Sort by last edited, due date or title from a toolbar menu, and remember the choice.
> 4. Swipe and context menu: Open Room, Teleprompter, Share, Duplicate, Delete (with confirmation). `DELETE /scripts/{id}` returns 204. Add it through every API layer with offline support, and keep the room and card when a script is deleted. Duplicate creates a script and then saves its text.
> 5. Share offers plain text and Markdown through `ShareLink`, plus Copy. The export has the title and sections and nothing else.
>
> Done when search feels instant with 150 scripts (use the PERF_SEED build), and the grouping, search and export text are tested.

**52. The writing page**

> Read CLAUDE.md and DESIGN.md. The editor is four boxed cards with controls between them. Make it a page you'd want to write on. Keep autosave, versions, focus mode, tools and selection exactly as they work now.
>
> 1. Remove the cards. One continuous page: the title, then each section as a small heading and its text in `Theme.Font.writing`, with generous margins and comfortable line spacing.
> 2. The section heading carries its word count and a small completion circle. Tapping the circle marks it complete.
> 3. While typing, everything except the text and the keyboard bar fades back. The keyboard bar has: previous and next section, Undo, Redo, Tools, and Done.
> 4. Return on an empty last line of a section doesn't jump. Moving between sections keeps the cursor visible above the keyboard, with no scroll jumps.
> 5. Save status shows only when something needs attention or just finished. No constant "Saving…" flicker.
> 6. Put length, read time and "Estimate at 150 words per minute" behind the count in the toolbar.
> 7. Teleprompter and Share live in the toolbar. When every written section is complete, the page ends with one amber button: the `NextStep` from prompt 47.
> 8. A Text Style menu: Serif or Sans, remembered.
>
> Check a 3,000-word script for typing lag, a hardware keyboard, dictation, AX5 text and VoiceOver order. Done when typing stays smooth and nothing the old editor could do is missing.

**53. The Writer, and reviewing drafts**

> Read CLAUDE.md, "The team", and DESIGN.md, rules 2 and 5. The Writer's button and proposals repeat under all four sections, and each proposal has its own amber Accept. Five title options mean five amber buttons. Fix reviewing everywhere.
>
> 1. **One Writer bar** at the bottom of the editor, in `studioGlass`. It acts on the section you're in, or on the selection: Next Beat, Tighten, Hooks (in the hook only), Pacing, More. While the Writer works, the bar becomes the presence line with Stop. Nothing on the page moves.
> 2. **Drafts appear where they'd go:** the proposed text sits inline at its place on the page, in SF Pro with the Writer's tint line, clearly not yet yours. Accept turns it into your text (New York), with Undo.
> 3. **`ProposalDeck`:** a shared component for two or more proposals on the same thing (hooks, titles, thumbnail briefs, lessons). A pager showing one at a time, "2 of 5", one amber action, and Edit and Skip as quiet buttons. A Compare button lists them all as plain text to pick from. Use it in the editor, Packaging and video analysis.
> 4. Every draft keeps its author, badge and evidence. Show "why" on tap in full, not cut off at one line.
> 5. A single note with nothing to apply (pacing, payoff) is a margin note with "Got It".
>
> Done when there is never more than one amber button on screen, a dismissed draft can be undone for a few seconds, nothing changes the script before Accept, and the honesty tests pass.

**54. Ideas: capture fast, find later**

> Read CLAUDE.md and DESIGN.md.
>
> 1. Keep capture as the fastest thing in the app. The field stays reachable at the bottom above the keyboard, Return saves and keeps focus, and pasting a link attaches it as a research note instead of making the URL the title.
> 2. Rows: the title, one line of notes, series and episode, and a compact Stage Track once the video has moved past Idea.
> 3. `.searchable` over titles, notes and series. Filter by series, "Not started" and "In progress". Sort by newest or title.
> 4. Tapping an idea opens its Video Room. Editing moves to the context menu and to the room's title. That makes the room the one home for a video.
> 5. Series: a section header with progress ("4 of 10 published"), opening a series screen that lists episodes in order with their Stage Tracks.
> 6. Context menu: Open Room, Start Script, Edit, Move to Series, Delete. The swipe actions match its first items.
>
> Done when an idea is saved within two taps of opening the tab, and search, filters and series progress are tested.

**55. Pipeline: every video at a glance**

> Read CLAUDE.md and DESIGN.md. The board shows one column at a time, so you never see the whole picture.
>
> 1. A stage bar at the top: five segments with counts, in the Stage Track's style. Tapping one jumps to that stage, and it follows as you page.
> 2. A second layout, **Schedule**: every dated video in order, grouped Overdue, This Week, Next Week and Later, then No Date. A toolbar menu switches between Board and Schedule and remembers the choice.
> 3. Cards: the title, the due date, and what's missing in a few words from `NextStep` ("Needs an intro"). Tapping the card opens its room. Remove the three link chips; those actions move to the context menu, along with Move, Set Due Date and Remove.
> 4. Dragging near an edge scrolls to the next stage. After a move, offer Undo for a few seconds. Keep the Move menu and the VoiceOver actions.
> 5. Remove from Pipeline (`DELETE /pipeline/{id}`, 204) confirms first and keeps the idea, script and room.
> 6. Pull to refresh on both layouts.
>
> Done when moving a card takes one gesture or two taps, all five counts are visible at once, and the Schedule groups are tested around midnight and week boundaries.

**56. The Video Room: one place, one next step**

> Read CLAUDE.md, "The team", and DESIGN.md. The room is one long scroll of six sections, all equally loud, with Start Filming at the very bottom.
>
> 1. Header: the title, an interactive Stage Track and the due date.
> 2. A next-step bar at the bottom in `studioGlass` with one amber button, from `NextStep`.
> 3. Below the header, sections as rows with a real status each: Brief (Accepted), Script (3 of 4 sections), Packaging (2 titles kept), Shots (8 shots), Takes (3), Notes (2). The section that belongs to the current stage opens in place. The others open on tap.
> 4. If a teammate is waiting on you, show one line at the top: "The Packager has 5 titles for you". Tapping it opens the `ProposalDeck`.
> 5. Activity moves behind a toolbar button, with a dot when there's something new.
> 6. The accepted brief is set in `Theme.Font.writing`.
> 7. If Apple Intelligence is off, say so once in a quiet row at the end, not at the top.
> 8. The room reads its status from real data. Add nothing the API doesn't have.
>
> Done when the next step is visible without scrolling in every stage, every feature the room had is still reachable, and the row statuses are tested.

**57. Settings and account**

> Read CLAUDE.md and DESIGN.md. Follow Apple's own Settings.
>
> 1. The account comes first: name, email and photo from `GET /me`, or Sign In. Tapping opens an Account screen with the YouTube connection status (`youtubeConnected`), Sign Out and Delete Account. A 401 signs out as usual.
> 2. Then: Channel Memory, Notifications, Break, App Lock, and About (version, privacy policy, support, Diagnostics).
> 3. Connecting YouTube still opens creatoros.onl in Safari. Say so before leaving, and check `/me` again on return, so the row and Home update without a restart.
> 4. Shorten the footers to one line. Longer explanations go on their own screens.
> 5. Notifications: the reminder time (default 9 AM), and a preview of the next three reminders.
> 6. Signed out, Delete Account isn't shown as a red button that opens a website. Offer "Delete Data on This iPhone" with a clear confirmation, and a link to the web for deleting an account.
>
> Done when account deletion is still reachable in the app in three taps or fewer, and sign-in, sign-out and the upload offer still pass their tests.

## Phase 17: The finish (P2)

**58. First run and sign-in**

> Read CLAUDE.md and DESIGN.md. Make the first minute show the product instead of describing it.
>
> 1. Page one: "What's your next video about?" with a text field. Continue saves it as a real idea, and its Stage Track draws itself in. Skip is always there.
> 2. Page two: sign in, or keep going without an account. Say exactly what each choice means.
> 3. Page three: connect YouTube, only when signed in.
> 4. End on Home with that video as the hero. Offer the Channel Memory interview as a row on Home, not as another page.
> 5. Sign-in: Email, Google and Discord, with password autofill, clear inline errors and a visible busy state.
> 6. The memory interview uses the same page style, with the answers set in `Theme.Font.writing`.
>
> Ask for no permissions. Done when someone can skip everything in two taps, and an idea typed before signing in survives signing in.

**59. Filming, Teleprompter and Take Check**

> Read CLAUDE.md and DESIGN.md, rule 5. These are the screens people will film themselves using.
>
> 1. Filming: put the controls in one `GlassEffectContainer` with clear `studioGlass`, large enough to use at arm's length. Add a 3-second countdown (off, 3, 10) with haptics. After a take: Keep, Check or Retake, without leaving the camera.
> 2. Teleprompter: the controls collapse to a small pause button while reading and return on tap. Show time remaining, labeled as an estimate from the current speed. Text eases to a stop.
> 3. Take Check: one timeline under the player with marks for skipped lines, ad-libs and pauses. Tap or scrub to go there. Below it, findings grouped by section, one line each. Marks use shape as well as color.
> 4. Test every control over a bright background and with Reduce Transparency.
>
> Tell me which parts need a real iPhone. Done when recording, capture buttons, imports and the Take Check tests still work.

**60. Widgets, Lock Screen and the app icon**

> Read CLAUDE.md and DESIGN.md.
>
> 1. Rebuild the small and medium widgets around the Stage Track: the title, when it's due and the next step. Replace the amber eyebrows, then delete `Eyebrow`. Tapping opens that video's room.
> 2. Add Lock Screen widgets: rectangular (title, track, due), inline (due), and circular (videos ready to film against the target).
> 3. Support tinted and clear Home Screen styles with `widgetAccentable` and `widgetRenderingMode`, and check they stay readable without color.
> 4. Add an interactive "Add Idea" button that opens quick capture.
> 5. App icon: the current PNG is soft, has a rounded corner baked into it, and has no dark or tinted version. Don't redraw the logo yourself. List exactly what Icon Composer needs (each layer as a separate vector, with no mask, blur or shadow) in `docs/APP_ICON.md`, and wire up the icon when I add the files.
>
> No capability here should need the paid developer account. Tell me if one does. Done when every size has previews for dated, undated, overdue, sample and signed-out states.

**61. The premium pass**

> Read CLAUDE.md, DESIGN.md and docs/PREMIUM_PLAN.md. Change nothing at first.
>
> 1. Go through every screen and compare it with each rule in DESIGN.md. Write `docs/PREMIUM_REVIEW.md` with one row per problem: screen, rule, what's wrong, file, and how bad it is. Include default size and AX5, Reduce Motion, Reduce Transparency, Increase Contrast, the oldest and newest iOS Simulator you have, and the smallest and largest iPhone.
> 2. Stop and show me the list.
> 3. When I say go, fix them worst first, in small commits.
> 4. Then profile launch, Home scrolling, a 3,000-word script and the 30-point chart. Compare with the numbers in STATUS.md, and report anything slower.
> 5. Delete unused components, tokens and dead code. Bring CLAUDE.md, STATUS.md and the Design Gallery up to date.
>
> Done when the list is empty, or each item left has a reason. After this, run prompts 40 and 41.

## Phase 18: Experiments (P3, optional)

**62. Ask the Analyst**

> Read CLAUDE.md, "The team", and DESIGN.md. Behind a Labs toggle, off by default. On a video's analysis and on channel detail, add "Ask about this" with three suggested questions that code picks from what the data can answer, plus a text field. Code gathers the numbers, and the on-device model only words the answer. Each answer is one labeled card with its evidence, one next step, and Save to Memory. If the data can't answer, say so and say what would. No running chat, no scores, no predictions, no guesses about why without a Hypothesis label. Keep the last ten questions per video on this iPhone. Extend the honesty tests to cover it.

**63. Light appearance** (only if you decide to drop dark-only)

> Read CLAUDE.md and DESIGN.md, "Appearance". This changes a product rule, so confirm with me first. Make every `Theme.Palette` color dynamic with light, dark and increased-contrast values. The brand amber and teal are too pale for text on white (amber is about 2:1), so give them darker light-mode versions that reach 4.5:1. Keep filming, the teleprompter and Take Check dark. Add an Appearance setting: System, Light, Dark. Remove the forced dark scheme, add light previews, and update the widget and launch screen. Done when every screen passes contrast in both.

---

# Part 5: Ready for the App Store (prompts 64 to 67)

Four short prompts that clear what's left in the code before the first
submission. Run them in order. The store text, the privacy answers and the
things only Ayaan can do are in `docs/APP_STORE.md`.

Sign in with Apple isn't here because it needs Apple's keys. It gets its own
prompt once the paid account is open and the server side is ready.

**64. Widgets and sharing on a real iPhone**

> Read CLAUDE.md. The App Group entitlement is only in Simulator builds (`CODE_SIGN_ENTITLEMENTS[sdk=iphonesimulator*]`), so on a real iPhone the widgets have no data and "Save to CreatorOS" says it isn't available. Fix that for the app, the widget and the share extension.
>
> 1. In all three targets, make `CODE_SIGN_ENTITLEMENTS` apply to every SDK in Release.
> 2. Do the same in Debug, then try signing a build for a real iPhone with my current team. If Apple refuses App Groups for this team, put only the Debug setting back to Simulator-only, keep Release as it is, and tell me in one plain sentence. Don't change my team or bundle IDs, and don't buy or enroll in anything.
> 3. Update the comments that say App Groups are Simulator-only: the three `.entitlements` files, `AppGroup.swift`, `IdeaInbox.swift`, `WidgetSnapshot.swift`, `CreatorOSWidget.swift` and `AddVideoIdeaIntent.swift`. Keep the "not available" state, for builds without the group.
> 4. Show me the entitlements in the built app, widget and extension, so we both see `group.ayaan.kumar.CreatorOS` in each.
>
> Done when the Simulator build and all tests still pass, and you've told me whether my own iPhone build now includes the App Group. If it does, give me the widget and share steps from `docs/QA_CHECKLIST.md` to try.

**65. No website inside the app, and honest store answers**

> Read CLAUDE.md. Settings › account › Name and Photo loads creatoros.onl inside the app. The site records usage with PostHog, so that screen breaks the "no usage data" answer we give Apple.
>
> 1. Make Name and Photo open `AppConfig.settingsURL` in Safari, with the same confirmation the YouTube row uses. Say plainly that they may need to sign in there. Refresh the profile when the app comes back, so a new name or photo shows.
> 2. That was the last screen using the web shell. Check that nothing else needs it, then delete `WebShell.swift`, `CreatorWebView.swift`, `WebPageView.swift`, `SettingsRoute.profileOnWeb`, and the parts of `ShellViews.swift` and `AppConfig.swift` only they used. Keep the launch overlay. Don't add another web view.
> 3. In the app's `PrivacyInfo.xcprivacy`, add the purpose `NSPrivacyCollectedDataTypePurposeDeveloperAdvertising` to Name and Email Address, next to App Functionality. The server sends product emails to people who sign up, and Apple counts that as marketing. Tracking stays false.
> 4. The app only uses HTTPS and Apple's own encryption, so set `ITSAppUsesNonExemptEncryption` to NO for the app. Check that's true first, and tell me if you find anything else.
> 5. Update CLAUDE.md and `docs/QA_CHECKLIST.md` where they mention the web shell or account pages in the app.
>
> Done when a search for `WKWebView` finds nothing in the app, the build has no warnings, all tests pass, and the UI test that deletes an account still works.

**66. A status file you can trust**

> Read CLAUDE.md, STATUS.md and `docs/PREMIUM_REVIEW.md`. STATUS.md is over 1,700 lines, and parts of it say the server routes, tests and offline storage don't exist. They do. Rewrite it so a new person understands the app in five minutes.
>
> 1. Check every claim against the code before you keep it. Don't copy one from the old file on trust.
> 2. Use five sections, under 200 lines in all: what the app does today, what's switched off and why, known problems, what has never been checked on a real iPhone, and what's left before the App Store. Point to `docs/APP_STORE.md` and `docs/QA_CHECKLIST.md` instead of repeating them.
> 3. Move the per-prompt history to `docs/HISTORY.md`, with a line at the top saying it's a record and may be out of date.
> 4. Give the test count from a run you just did, not from the old file.
> 5. Fix any link or mention elsewhere that points to a section you removed.
>
> Change no Swift. Done when STATUS.md matches the code, and you've listed for me anything you found that isn't built or doesn't work.

**67. Say whose score it is**

> Read CLAUDE.md. YouTube only allows a score calculated from its data when we clearly label it as ours. The app doesn't, and two messages say the opposite.
>
> 1. Add one shared string, "Calculated by CreatorOS, not YouTube." Show it as a caption under Channel Health in `ChannelSection.swift` whenever there is a score, and include it in that row's VoiceOver label. It must be readable at AX5 and never cut off.
> 2. `ConnectChannelCard.swift` and `FirstRunView.swift` both say the health score comes from YouTube. Reword them: subscribers, views and trends come from YouTube, and CreatorOS works out the health score from them.
> 3. On the insights list, the insight detail and the video analysis, say once per screen that CreatorOS works out the insights and comparisons from YouTube's numbers. Reuse the "how this works" text where there is one. Leave YouTube's own counts labeled as YouTube's.
> 4. Look for any other screen, widget, notification, share text or sample that shows the score or a number we calculated, and label it the same way. List what you found.
> 5. The server can now hide the score. It then sends "Insufficient Data" with the summary "The health score isn't available right now." In that case leave the Channel Health row out, and check the rest of Home still looks right.
>
> Don't change how anything is calculated. Done when tests cover the caption, the VoiceOver label and the hidden score, and a search for "health score" finds no text saying it comes from YouTube.
