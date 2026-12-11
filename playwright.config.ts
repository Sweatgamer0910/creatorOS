import { defineConfig, devices } from "@playwright/test";

// First Playwright config for this repo. Scope is deliberately narrow:
// route-protection and static-page smoke tests only (see e2e/smoke.spec.ts)
// — no real sign-up/login submissions, so this suite never hits the real
// database or sends a real email. That's a conscious choice, not an
// oversight: exercising the full auth flow against a real Neon/Resend
// backend needs a seeded test account and is a separate, larger effort
// (see docs/05-roadmap/v1-production-checklist.md, "No CI, no end-to-end
// tests").
const PORT = process.env.PORT ? Number(process.env.PORT) : 3100;
const baseURL = process.env.E2E_BASE_URL ?? `http://127.0.0.1:${PORT}`;

export default defineConfig({
  testDir: "./e2e",
  fullyParallel: true,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 2 : 0,
  workers: process.env.CI ? 1 : undefined,
  reporter: process.env.CI ? [["github"], ["html", { open: "never" }]] : "list",
  timeout: 30_000,
  use: {
    baseURL,
    trace: "on-first-retry",
    screenshot: "only-on-failure",
  },
  projects: [
    { name: "chromium", use: { ...devices["Desktop Chrome"] } },
    { name: "mobile-safari", use: { ...devices["iPhone 13"] } },
  ],
  // Only boot a server ourselves if the caller hasn't pointed us at one
  // already running (E2E_BASE_URL set) — lets this run against a deployed
  // preview/production URL without a local build.
  webServer: process.env.E2E_BASE_URL
    ? undefined
    : {
        // `pnpm start -- -p` passes a literal "--" on pnpm 10+, which next
        // then reads as the project directory.
        command: "pnpm exec next start -p " + PORT,
        url: baseURL,
        reuseExistingServer: !process.env.CI,
        timeout: 120_000,
      },
});
