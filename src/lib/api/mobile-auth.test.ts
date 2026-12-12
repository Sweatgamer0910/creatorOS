import { describe, expect, it } from "vitest";
import { appCallbackURL, isMobileProvider, isValidState } from "./mobile-auth";

describe("mobile auth helpers", () => {
  it("accepts only google and discord", () => {
    expect(isMobileProvider("google")).toBe(true);
    expect(isMobileProvider("discord")).toBe(true);
    expect(isMobileProvider("github")).toBe(false);
  });

  it("accepts a UUID state and rejects anything that could break the URL", () => {
    expect(isValidState("0F8A7C2E-1B3D-4E5F-9A0B-1C2D3E4F5A6B")).toBe(true);
    expect(isValidState(null)).toBe(false);
    expect(isValidState("short")).toBe(false);
    expect(isValidState("a".repeat(20) + "&token=x")).toBe(false);
  });

  it("builds the app callback with encoded values", () => {
    const url = new URL(
      appCallbackURL({ error: "Try again & retry" }, "s".repeat(16)),
    );
    expect(url.protocol).toBe("creatoros:");
    expect(url.searchParams.get("error")).toBe("Try again & retry");
    expect(url.searchParams.get("state")).toBe("s".repeat(16));
  });
});
