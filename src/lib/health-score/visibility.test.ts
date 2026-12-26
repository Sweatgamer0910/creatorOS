import { afterEach, describe, expect, it, vi } from "vitest";

vi.mock("@/lib/auth", () => ({ auth: { api: { getSession: vi.fn() } } }));
vi.mock("next/headers", () => ({ headers: vi.fn() }));

const { canSeeHealthScore } = await import("./visibility");

const demo = { email: "Demo@Example.com", emailVerified: true };

afterEach(() => vi.unstubAllEnvs());

describe("canSeeHealthScore", () => {
  it("hides the score from everyone by default", () => {
    vi.stubEnv("HEALTH_SCORE_PUBLIC", "");
    vi.stubEnv("HEALTH_SCORE_EMAILS", "");
    expect(canSeeHealthScore(demo)).toBe(false);
    expect(canSeeHealthScore(null)).toBe(false);
  });

  it("shows it to listed accounts only, once their email is verified", () => {
    vi.stubEnv("HEALTH_SCORE_PUBLIC", "");
    vi.stubEnv("HEALTH_SCORE_EMAILS", "other@example.com, demo@example.com");
    expect(canSeeHealthScore(demo)).toBe(true);
    expect(canSeeHealthScore({ ...demo, emailVerified: false })).toBe(false);
    expect(
      canSeeHealthScore({ email: "x@example.com", emailVerified: true }),
    ).toBe(false);
    expect(canSeeHealthScore(undefined)).toBe(false);
  });

  it("shows it to everyone once it's public", () => {
    vi.stubEnv("HEALTH_SCORE_PUBLIC", "true");
    expect(canSeeHealthScore(null)).toBe(true);
  });
});
