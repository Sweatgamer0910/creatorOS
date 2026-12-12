// @vitest-environment node
import { beforeEach, describe, expect, it, vi } from "vitest";
import { NextRequest } from "next/server";
import { MOBILE_STATE_COOKIE } from "@/lib/api/mobile-auth";

const getSession = vi.hoisted(() => vi.fn());
vi.mock("@/lib/auth", () => ({ auth: { api: { getSession } } }));
vi.mock("next/headers", () => ({ headers: async () => new Headers() }));

const STATE = "0F8A7C2E-1B3D-4E5F-9A0B-1C2D3E4F5A6B";
const call = async (query: string, cookie?: string) => {
  const { GET } = await import("./route");
  return GET(
    new NextRequest(`http://localhost/api/v1/auth/mobile/callback?${query}`, {
      headers: cookie ? { cookie: `${MOBILE_STATE_COOKIE}=${cookie}` } : {},
    }),
  );
};

beforeEach(() => getSession.mockReset());

describe("mobile sign-in callback", () => {
  it("refuses without the cookie from the start route, even when signed in", async () => {
    getSession.mockResolvedValue({ session: { token: "secret" } });
    const res = await call(`state=${STATE}`);
    expect(res.status).toBe(400);
    expect(res.headers.get("location")).toBeNull();
  });

  it("refuses when the cookie and state differ", async () => {
    getSession.mockResolvedValue({ session: { token: "secret" } });
    const res = await call(`state=${STATE}`, "B".repeat(36));
    expect(res.status).toBe(400);
  });

  it("hands the token to the app when the state matches, and clears the cookie", async () => {
    getSession.mockResolvedValue({ session: { token: "tok123" } });
    const res = await call(`state=${STATE}`, STATE);
    expect(res.status).toBe(302);
    const location = new URL(res.headers.get("location")!);
    expect(location.protocol).toBe("creatoros:");
    expect(location.searchParams.get("token")).toBe("tok123");
    expect(location.searchParams.get("state")).toBe(STATE);
    expect(res.headers.get("set-cookie")).toContain(`${MOBILE_STATE_COOKIE}=;`);
  });

  it("reports a failed provider round trip without a token", async () => {
    const res = await call(
      `state=${STATE}&failed=1&error=access_denied`,
      STATE,
    );
    const location = new URL(res.headers.get("location")!);
    expect(location.searchParams.get("token")).toBeNull();
    expect(location.searchParams.get("error")).toBeTruthy();
    expect(getSession).not.toHaveBeenCalled();
  });
});
