# iOS app shell — Capacitor setup (run these on your Mac's own Terminal, not through Claude)

`capacitor.config.ts` is already added to the repo root (see DECISIONS_LOG.md, 2026-09-13). The
remaining steps need real Xcode/CocoaPods and a working `pnpm`, none of which the Claude device
bridge can reach (it runs in a sandboxed Linux VM, not your actual Mac). This is a one-time setup;
none of it costs money and none of it requires an Apple Developer account — that's only needed
later, at the "run on a real device" / "submit to the App Store" step.

> **Update 2026-11-11:** the shell is no longer a plain `server.url` WebView. The app bundles a small
> boot screen (`shell/index.html`) that checks `/api/app-config` (maintenance, minimum version) and then
> navigates to the live site, with a bundled offline screen if the check fails. This follows the
> 2026-10-26 pre-App-Store build plan (Guideline 4.2 risk, and Capacitor says `server.url` is not for
> production). Steps 2 to 4 below are now automated: from the repo root, run `bash scripts/ios-setup.sh`
> in your Mac's Terminal. Bump `APP_VERSION` in `shell/index.html` to match Xcode's version for each
> release, and set `IOS_MIN_APP_VERSION` / `APP_MAINTENANCE_MODE` on the host to use the gate.
> The offline screen in "Known gaps" below is now done.

## 1. Confirm the bundle ID

Open `capacitor.config.ts` and check `appId: "com.creatoros.app"`. This is a placeholder. Apple
treats it as permanent once you create the app in App Store Connect, so decide the real one now
(convention: reverse-DNS of a domain you control, e.g. `onl.creatoros.app` or `com.creatoros.ios`
if you register creatoros.com later — either is fine, just pick deliberately).

## 2. Install dependencies

```bash
cd "~/Documents/CreatorOS Workspace/08_Codebase/creatoros"
pnpm add @capacitor/core @capacitor/ios
pnpm add -D @capacitor/cli
```

## 3. Add the iOS platform

```bash
npx cap add ios
```

This generates an `ios/` folder containing a real Xcode project (`ios/App/App.xcworkspace`). It
will run `pod install` automatically if CocoaPods is installed; if you see a CocoaPods-not-found
error, install it first (`brew install cocoapods` if you use Homebrew) and re-run `npx cap sync ios`.

## 4. Open it in Xcode

```bash
npx cap open ios
```

This launches Xcode with the generated project. Pick any iPhone Simulator from the device dropdown
and hit Run (▶). You should see CreatorOS's real production site loading inside a native app shell,
with the status bar/safe areas handled natively.

## 5. What's still free vs. what costs money

**Free, works now:** building and running on the iOS Simulator, styling the native splash
screen/status bar, testing the whole app inside the shell.

**Costs $99/year, blocked on the standing zero-spend rule (see DECISIONS_LOG.md, 2026-07-28):**
running on a real physical iPhone (needs a free personal Apple ID for 7-day sideloading, or a paid
Developer account for longer), and any App Store Connect / TestFlight / public submission step.
Don't enroll in the Apple Developer Program until that money decision is made explicitly.

## 6. Known gaps to revisit once this is running

- App icon and launch screen are still Capacitor's defaults — need real CreatorOS-branded assets
  (`ios/App/App/Assets.xcassets`) before anything ships.
- No push notifications, deep linking, or native-only features wired up yet — this is a plain
  WebView shell around the live site, intentionally, per the DECISIONS_LOG entry above.
- The app requires network connectivity — there's no offline fallback. Worth a simple "you're
  offline" native screen before submission, since Apple's review guidelines frown on a WebView app
  that shows a blank white screen with no network.
