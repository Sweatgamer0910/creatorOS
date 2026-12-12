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
