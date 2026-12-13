# CreatorOS iOS: where things stand

Written December 11, 2026, after all 27 prompts in `PROMPTS.md` were built
(latest commit `5f60f8d` on `ios-shell`).

## The short version

- All 27 prompts are built. The app compiles with no warnings, and every
  preview renders.
- Every native screen works **on sample data**. Nothing works **on real
  data** yet, because the web app has no `/api/v1` routes and no bearer
  sign-in. That is the one thing blocking everything else.
- The native screens (Home, Ideas, Scripts, Pipeline, Coach and the Video
  Room) are the default for everyone. Settings → Labs only holds
  experimental features.
- Nothing has been tapped through by hand in the Simulator. All checks so
  far were builds, previews and scripted logic tests.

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
  Overdue due dates show in amber. Cards link to their room, idea and
  script. A move shows straight away and goes back if the save fails.
- **Home:** channel stats with sparklines, the Health Score ring (labeled),
  the "next up" card, and the Producer's standup at the top.
- **Coach / Analyst:** see the team section below.

### Native-only features (prompts 10–13)

- **Local reminders** for filming and publish due dates, worded by the
  Producer. Tapping one opens that video's room.
- **Share Extension:** "Save to CreatorOS Idea Lab" from YouTube or Safari.
  It saves through an App Group inbox that the app picks up.
- **Home screen widget:** next video due and the health score.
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
- **Private Cloud Compute:** written, but switched off by a build flag (see
  section 4).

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
- **Script version history.** The web app has saved versions; the native
  editor doesn't yet.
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
- **Localization** and a full accessibility audit before launch.
