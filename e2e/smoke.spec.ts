import { test, expect } from "@playwright/test";

// Deliberately scoped to what's safe to run against a real build with no
// test-account seeding: route protection (proxy.ts's cookie-presence gate,
// no DB hit) and that public/static pages render. No sign-up/login forms
// are ever submitted here — see playwright.config.ts for why.

test.describe("public pages render", () => {
  for (const path of [
    "/",
    "/login",
    "/signup",
    "/privacy",
    "/terms",
    "/support",
    "/forgot-password",
  ]) {
    test(`${path} returns 200 and isn't blocked by proxy`, async ({ page }) => {
      const response = await page.goto(path);
      expect(response?.status()).toBe(200);
      await expect(page).toHaveURL(new RegExp(`${path.replace("/", "\\/")}$`));
    });
  }
});

test.describe("landing page", () => {
  // "Log in" / "Sign up" appear in both the nav and the hero, so these
  // target the first (nav) link instead of failing on the duplicate.
  test("shows nav auth links and hero content", async ({ page }) => {
    await page.goto("/");
    await expect(
      page.getByRole("link", { name: "Log in" }).first(),
    ).toBeVisible();
    await expect(
      page.getByRole("link", { name: "Sign up" }).first(),
    ).toBeVisible();
    await expect(page).toHaveTitle(/CreatorOS/i);
  });

  test("Log in / Sign up nav links route correctly", async ({ page }) => {
    await page.goto("/");
    await page.getByRole("link", { name: "Log in" }).first().click();
    await expect(page).toHaveURL(/\/login$/);

    await page.goto("/");
    await page.getByRole("link", { name: "Sign up" }).first().click();
    await expect(page).toHaveURL(/\/signup$/);
  });
});

test.describe("auth pages render their forms", () => {
  test("/login shows the login form", async ({ page }) => {
    await page.goto("/login");
    await expect(
      page.getByRole("heading", { name: "Welcome back" }),
    ).toBeVisible();
    await expect(page.locator("#email")).toBeVisible();
    await expect(page.locator("#password")).toBeVisible();
    await expect(page.getByRole("button", { name: "Log in" })).toBeVisible();
  });

  test("/signup shows the signup form", async ({ page }) => {
    await page.goto("/signup");
    await expect(
      page.getByRole("heading", { name: "Create your account" }),
    ).toBeVisible();
  });
});

test.describe("route protection (proxy.ts cookie gate)", () => {
  const protectedRoutes = [
    "/dashboard",
    "/analytics",
    "/coach",
    "/pipeline",
    "/scripts",
    "/ideas",
    "/settings",
    "/series",
  ];

  for (const path of protectedRoutes) {
    test(`unauthenticated visit to ${path} redirects to /login`, async ({
      page,
    }) => {
      await page.goto(path);
      await expect(page).toHaveURL(/\/login$/);
    });
  }

  test("public API routes are NOT redirected to /login", async ({
    request,
  }) => {
    // These are called by non-browser callers (Inngest, mail clients,
    // crawlers) with no session cookie — proxy.ts special-cases them.
    // A 4xx/5xx from the route handler itself is fine here; a 3xx to
    // /login is the regression this guards against, so pass maxRedirects: 0
    // and assert directly on whatever status comes back first.
    for (const path of ["/api/unsubscribe", "/api/og/channel-health"]) {
      const response = await request.get(path, { maxRedirects: 0 });
      const status = response.status();
      const isRedirect = status >= 300 && status < 400;
      expect(
        isRedirect,
        `${path} returned ${status}, expected non-redirect`,
      ).toBe(false);
    }
  });
});

test.describe("static assets bypass the auth gate", () => {
  test("favicon is reachable without a session", async ({ request }) => {
    const response = await request.get("/favicon.ico", { maxRedirects: 0 });
    expect(response.status()).toBeLessThan(400);
  });
});
