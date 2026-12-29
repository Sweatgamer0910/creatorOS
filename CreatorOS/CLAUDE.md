# CreatorOS iOS app: guide for coding agents

Read this before changing anything in this Xcode project. It is the
context Xcode's coding assistant needs to build CreatorOS the right way.

## What CreatorOS is

CreatorOS is an operating system for YouTube creators. It brings planning,
scripting, production, publishing and analytics into one workspace, so the
next video is always obvious. The web app is live at https://www.creatoros.onl
(Next.js, in the parent folder `..`). This Xcode project is the native iOS
app.

Quality bar: premium, calm and fast. Think Apple, Linear, Things and Arc.
Never trade quality for speed.

## Where the app is today

A native SwiftUI app with five tabs (Home, Ideas, Scripts, Pipeline, Growth),
a Video Room per video, filming tools and an AI team. Prompts 1 to 61 are
built. "Ask About This" is in Labs, off by default. The website appears
only for a few account pages.

- `CreatorOSApp.swift`: the entry point. Dark-only, amber tint.
- `ContentView.swift`: the tab bar, launch overlay, sign-in and first run.
- `Features/<Feature>/`: one folder per feature.
- `DesignSystem/`: `Theme` tokens and shared components.
- `Models/Models.swift`: Codable mirrors of the backend data, and
  `SampleData` for previews.
- `Services/`: the API layer, session, reminders, haptics and widget sync.
  `Services/Store/` is the offline store and its queue of unsent edits.
  `Services/Team/` is the AI team.
- `CreatorOSUITests/`: end-to-end UI tests on sample data. The app reads
  their launch arguments in `Services/Diagnostics/UITestMode.swift` (debug
  builds only). The manual pass before each TestFlight build is
  `docs/QA_CHECKLIST.md`.
- `Features/Gallery/DesignGalleryView.swift`: a preview-only reference
  screen. Copy its pattern.
- `WebShell.swift`, `CreatorWebView.swift`: the old web shell, used only for
  account pages. Don't build new features on it.

The project uses file-system synchronized groups, so a new `.swift` file
saved inside `CreatorOS/CreatorOS/` is added to the target automatically.

## The direction: premium

**From prompt 42 on, read `DESIGN.md` before changing any screen.** It holds
the design system ("Studio") and the definition of done. Where it differs
from this file on looks or interaction, `DESIGN.md` wins. The audit and the
roadmap are in `docs/PREMIUM_PLAN.md`, and the order of work is in
`PROMPTS.md`, Part 4.

## Rules for all code

**Platform**

- SwiftUI first, iOS 17+, Swift concurrency (`async`/`await`), and
  `@Observable` models. Don't use `ObservableObject` in new code; the
  existing `WebShell` is the only exception.
- `NavigationStack` with value-based navigation, plus `.sheet` and
  `.confirmationDialog` for modals.
- No third-party packages unless Ayaan explicitly asks for one. Apple
  frameworks cover everything here: Swift Charts, WidgetKit, App Intents,
  LocalAuthentication, UserNotifications and WebKit.
- iPhone first. iPad layouts aren't needed for version 1.

**Structure**

- Put each feature in its own folder: `Features/<Feature>/`, with a
  `<Feature>View.swift` and, when it loads data, a `<Feature>Model.swift`
  (`@Observable`, `@MainActor`).
- Keep views small. Pull out subviews when a body passes about 80 lines.
- Every view gets a `#Preview` that uses `SampleData` and
  `.preferredColorScheme(.dark)`.

**Design system (non-negotiable)**

- Use `Theme` tokens only. No raw hex colors, point sizes, paddings, radii
  or animation durations in feature code. If a token is missing, add it to
  `Theme.swift`.
- The product is dark-only: background `#0E1116`, cards `#171B22`, amber
  `#F5A623` for primary actions, and teal `#2DD4BF` for positive trends.
- The type is SF Pro through Dynamic Type styles, so text scales with the
  user's settings. Mono is only for timecodes and script counts. The
  creator's own writing uses New York (`Theme.Font.writing`, prompt 44).
- Section titles are `SectionHeader` (prompt 44). Don't add new `Eyebrow`s.
- Cards use `cardSurface()`: a soft gradient, a hairline border and an
  inset top highlight. Don't add heavy shadows.
- Motion: use `Theme.Motion.premiumOut` for content settling into place,
  and `.snappy` for taps and toggles. Use motion to explain a state change,
  never as decoration. Always respect `accessibilityReduceMotion`.
- Have exactly one amber primary action per screen region. Everything else
  is secondary or quiet.
- Empty states teach. They never show a blank or broken screen.

**Accessibility**

- Tap targets are at least 44×44 pt. Every icon-only button has an
  `accessibilityLabel`.
- Support Dynamic Type up to the accessibility sizes, and test with
  VoiceOver. Charts need an `accessibilityLabel` that summarizes the trend.

**AI and insight honesty (product rule)**

- Every insight, score or AI-generated claim is labeled with an
  `InsightKind` (Fact, Pattern, Recommendation or Hypothesis) and an
  `InsightConfidence` (High, Medium or Exploratory), using `InsightBadge`.
  Never show one without its label, and never make output look more
  certain than it is.
- Estimates say they are estimates, for example "about 4 min read".
- Trend charts only plot real data (`trendData`). Never draw a synthetic or
  placeholder series as if it were real.

**Money (standing rule)**

- Spending is zero until the first sale. Don't add anything that needs the
  paid Apple Developer Program ($99/yr) without saying so first: push
  notifications (APNs), Sign in with Apple, App Store Connect and TestFlight.
  Write code like that behind a feature flag that defaults to off. Local
  notifications, Face ID, widgets, haptics and share sheets all work free
  in the Simulator.

## The team

After the first 15 prompts, CreatorOS grows a team: six AI teammates who
work with the creator inside one room per video. This is what makes it more
than notes, docs and analytics side by side. Prompts 16 onward build it.

- **Teammates are named by role**: the Writer, the Researcher, the Packager,
  the Director, the Producer and the Analyst. Each has an SF Symbol and a
  quiet Theme tint. No human names, faces or avatars, and never pretend a
  person is there.
- **The creator is the director.** Teammates propose; the creator accepts,
  edits or dismisses. AI output never changes the creator's own text until
  they accept it.
- **Every contribution is labeled** with InsightKind and InsightConfidence
  and says who made it. A Fact needs evidence; without it, code turns it
  into a Hypothesis and caps confidence at Exploratory.
- **Code computes, the model phrases.** Numbers, dates, counts and
  comparisons come from code and real data, never from the model. Never
  create a custom score from YouTube data (YouTube's derived-metrics policy).
- **Tools are read-only.** A teammate can read Channel Memory, the room and
  the script. It can't delete, publish, post or send anything.
- **AI engine:** Apple's Foundation Models framework, on device, behind
  `if #available(iOS 26, *)` and an availability check. No API keys, no
  third-party AI SDKs, no paid AI services. Keep each request small (one
  beat, one brief) because the on-device context window is about 4,000 to
  8,000 tokens.
- **Degrade honestly.** On a device without Apple Intelligence, everything
  rules-based still works, and drafting shows `TeamUnavailableView` instead
  of failing or faking it.
- **Feel:** presence pills ("Writer is drafting…"), text that streams in
  line by line, notes in the margin like a co-writer. No chat window as the
  main surface. Respect Reduce Motion.

## Talking to the backend

The JSON API lives in the web repo on the `main` branch, not on this branch,
so you can't see it from Xcode. Trust this section over guesses.

- **Base:** `AppConfig.apiBaseURL` (`https://www.creatoros.onl/api/v1`). Auth is a Better Auth **bearer
  token** in `Authorization: Bearer <token>`, kept in the Keychain
  (`TokenStore`). A 401 means the session ended: sign the user out.
- **Contract:** `src/app/api/v1/contract.test.ts` in the web repo locks the
  shape of every response. List endpoints return bare arrays; single items
  return the bare object. Responses may include extra keys the app doesn't
  use; ignore them. Dates are ISO-8601 with fractional seconds.
- **Live now:** `me` (GET: `{user: {id, name, email, image}, workspace,
youtubeConnected}`), `ideas` (GET, POST, PATCH, DELETE), `series`,
  `scripts` (GET, POST `{title, ideaId?}`, PATCH, DELETE), `pipeline` (GET,
  POST `{title, ideaId?, scriptId?}`, PATCH `{status?, link?: {ideaId,
scriptId}}` with both link keys always sent, DELETE), `dashboard` (daily
  captures, 30 days at most), `coach/insights` (`[]` with no channel),
  `health-score` (an "Insufficient Data" score with no channel), `DELETE account`.
- **Due dates (needs web PR 16 merged):** `dueDate` on POST and PATCH
  `/pipeline`, ISO-8601 with an offset. On PATCH, null clears it and leaving
  the key out keeps it. Until PR 16 is live, PATCH answers 400.
- **Sign-in:** email and password are native
  (`/api/auth/sign-in/email`, token in the `set-auth-token` header).
  Google and Discord use `ASWebAuthenticationSession` opening
  `/api/v1/auth/mobile/{provider}?state=<uuid>`, which returns to
  `creatoros://auth-callback?token=…&state=…` (or `error=`). Check that
  `state` matches before saving the token. Google blocks OAuth inside
  embedded web views, so never do it in a `WKWebView`.
- **Team (live):** `/rooms`, `/rooms/{id}`, `/rooms/{id}/contributions`,
  `/contributions/{id}`, `/rooms/{id}/handoffs`, `/memory`, `/memory/{id}`.
  PATCH sends the whole record; the server only changes the editable
  fields. The server re-applies the evidence rule to contributions.
- **Published videos:** `GET /videos/published` returns videos from the
  last 30 days with YouTube's daily captures (`[]` with no channel). Data
  older than 30 days is deleted under YouTube's API policy, so comparisons
  only cover that window.
- Every screen goes through the `CreatorAPI` protocol, with
  `MockCreatorAPI` for previews and signed-out demo mode and
  `LiveCreatorAPI` for real data.
- If a screen needs data the API doesn't return, don't work around it in
  Swift. Write down the route and fields you need in `STATUS.md` so Ayaan
  can pass it to project Claude.
- Never put API keys or secrets in the app. Everything secret stays on the
  server.

## Features to bring over from creatoros.onl

| Web feature          | What it does                                                                                                                                | Native version                                                                                                                                              |
| -------------------- | ------------------------------------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Dashboard            | Channel snapshot: views, subscribers, recent videos                                                                                         | A native home screen with Swift Charts sparklines and pull to refresh. A WidgetKit widget later.                                                            |
| Channel Health Score | A rule-based 0 to 100 score with a label and summary, always labeled                                                                        | A score ring card plus `InsightBadge`                                                                                                                       |
| Growth Coach         | Rule-based insights, each one Fact, Pattern, Recommendation or Hypothesis with a confidence level; some deep-link to an action              | An insight feed with badges, "new" dots and tap-to-act                                                                                                      |
| Idea Lab             | Create, edit and delete ideas, optionally as part of a series with an episode number                                                        | A native list with swipe actions, quick capture, and a Share Extension that saves a YouTube link or text as an idea                                         |
| Series               | Groups ideas into episodes, with a computed stage per episode (idea only, scripted, in pipeline, published)                                 | A series detail list with stage chips                                                                                                                       |
| Script Studio        | Hook, intro, body and outro sections; autosave; word count and estimated read time; per-section "mark complete"; focus mode; saved versions | A native editor with sections, a focus mode and version history                                                                                             |
| Teleprompter         | A full-screen auto-scrolling script with a speed control                                                                                    | A native teleprompter. This is a showcase feature: it can mirror the text, adjust speed with gestures, keep the screen awake, and later add camera overlay. |
| Pipeline (Kanban)    | Idea → Scripted → Filming → Editing → Published, with due dates and links to the idea or script                                             | Horizontally paged stage columns, drag between stages with haptics, and local reminders for due dates                                                       |
| Free Health Check    | A public channel check from an @handle, no login                                                                                            | Can stay on the web. Optional native version later.                                                                                                         |
| Settings             | Profile, YouTube connection, delete account                                                                                                 | Native settings: account, app lock, notifications, delete account (Apple requires deletion to be reachable in-app)                                          |

**Leave on the web:** the marketing landing page (Three.js, GSAP and Lenis
scroll effects), the blog and the desktop dock navigation. Native
equivalents: a `TabView` with Home, Ideas, Scripts, Pipeline and Coach.

## Native-only features that make the app worth installing

These come from the October App Store plan. Pick three to five and make
them central:

1. Face ID / passcode app lock (LocalAuthentication)
2. Local notifications for filming and publish due dates
3. A Share Extension: "Save to CreatorOS Idea Lab" from YouTube or Safari
4. Haptics on every meaningful state change
5. A native tab bar and navigation chrome
6. A home screen widget for the next video due and the health score
7. App Intents / Siri: "Add a video idea"
8. A branded offline screen (already done in `ShellViews.swift`)

## Building and running

- Open `CreatorOS.xcodeproj` in Xcode 27, pick an iPhone simulator, and
  press Run. No Apple account is needed for the Simulator.
- Command-line check, run from this folder:
  `xcodebuild -scheme CreatorOS -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build`
- Before saying any task is done, make sure the project builds with no
  errors and the new view's `#Preview` renders.

## Git

- This folder lives in the `creatorOS` repo (parent folder), on the
  `ios-shell` branch.
- Make small commits with clear messages.
- Never commit `xcuserdata/`, secrets or `.env` files.
