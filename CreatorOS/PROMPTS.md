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
