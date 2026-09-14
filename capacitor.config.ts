// Not typed against `@capacitor/cli`'s `CapacitorConfig` on purpose: that
// package isn't installed yet (see docs/05-roadmap/ios-capacitor-setup.md,
// step 2), and Next.js type-checks every .ts file in the repo during
// `next build` - an unresolved import here fails the whole production
// build, which is exactly what happened on the first deploy of this file.
// Once @capacitor/cli is installed locally, this can go back to
// `import type { CapacitorConfig } from "@capacitor/cli"` and
// `const config: CapacitorConfig = {...}` for real editor autocomplete -
// the object shape below is unaffected either way, since Capacitor just
// reads the plain default export at runtime.
//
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
const config = {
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
