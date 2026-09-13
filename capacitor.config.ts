import type { CapacitorConfig } from "@capacitor/cli";

// Wraps the live production Next.js app in a native iOS shell rather than
// statically exporting the app. CreatorOS relies on server actions, API
// routes, auth sessions, and a live Postgres connection everywhere — none
// of that survives `next export`, so the WebView loads the real deployed
// site instead of bundled static assets. This is the standard, low-risk
// path for shipping an existing server-rendered web app to the App Store
// (the same approach used by many production Capacitor apps), not a
// half-measure: everything already live at creatoros.onl works inside the
// shell immediately, with zero duplicated logic to maintain.
//
// appId is a placeholder (reverse-DNS, matches nothing registered yet) —
// confirm/change it before running `cap add ios`, since Apple treats it as
// a permanent identifier once an app is created in App Store Connect.
const config: CapacitorConfig = {
  appId: "com.creatoros.app",
  appName: "CreatorOS",
  webDir: "public", // unused in server mode below, but required by the CLI schema
  server: {
    url: "https://www.creatoros.onl",
    cleartext: false,
  },
  ios: {
    contentInset: "automatic",
  },
};

export default config;
