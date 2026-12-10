// Not typed against `@capacitor/cli`'s `CapacitorConfig` on purpose: Next.js
// type-checks every .ts file in the repo during `next build`, and an import of
// a package that isn't installed fails the whole production build (this
// happened on the first deploy of this file). The object shape below is
// unaffected either way, since Capacitor just reads the default export.
//
// How the iOS app works: the binary bundles a tiny boot screen (shell/), which
// asks the live site's /api/app-config whether the app may run (maintenance,
// minimum version), then navigates the WebView to the real deployed app.
// CreatorOS relies on server actions, API routes, auth sessions and a live
// Postgres connection, none of which survive a static export, so the real
// product stays remote. The bundled screen exists so the app always opens to
// something real, even offline, and so a version gate can exist at all.
//
// Deliberately NOT using `server.url`: Capacitor's docs say it is not intended
// for production, and with it set the bundled screen would never run.
//
// appId is a placeholder (reverse-DNS, matches nothing registered yet). Decide
// the real one before creating the app in App Store Connect: Apple treats it
// as permanent. Run the trademark search on the name first.
const config = {
  appId: "com.creatoros.app",
  appName: "CreatorOS",
  webDir: "shell",
  server: {
    // Hosts the WebView may navigate to in-app. Anything else (for example
    // Google's OAuth pages) opens in Safari instead.
    allowNavigation: ["www.creatoros.onl", "creatoros.onl"],
    cleartext: false,
  },
  ios: {
    contentInset: "automatic",
  },
};

export default config;
