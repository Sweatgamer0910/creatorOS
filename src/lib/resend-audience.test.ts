// removeFromAudience: only counts as done when Resend no longer has them.

import { beforeEach, describe, expect, it, vi } from "vitest";
import { removeFromAudience } from "./resend-audience";

const fetchMock = vi.fn();
vi.stubGlobal("fetch", fetchMock);
const reply = (status: number, body: unknown = {}) =>
  new Response(JSON.stringify(body), { status });

beforeEach(() => {
  fetchMock.mockReset();
  vi.stubEnv("RESEND_AUDIENCE_API_KEY", "key");
  vi.stubEnv("RESEND_AUDIENCE_ID", "aud");
});

describe("removeFromAudience", () => {
  it("deletes the contact by its encoded address", async () => {
    fetchMock
      .mockResolvedValueOnce(reply(200, { deleted: true }))
      .mockResolvedValueOnce(reply(404));
    await removeFromAudience("a+b@example.com");
    const [url, init] = fetchMock.mock.calls[0];
    expect(url).toBe("https://api.resend.com/contacts/a%2Bb%40example.com");
    expect(init.method).toBe("DELETE");
  });

  it("is fine when they were never on the list", async () => {
    fetchMock.mockImplementation(async () => reply(404));
    await expect(removeFromAudience("a@example.com")).resolves.toBeUndefined();
  });

  it("throws when the contact is still there, so the job retries", async () => {
    fetchMock
      .mockResolvedValueOnce(reply(404))
      .mockResolvedValueOnce(reply(200, { unsubscribed: false }));
    await expect(removeFromAudience("a@example.com")).rejects.toThrow(
      "still exists",
    );
  });

  it("throws on a Resend error", async () => {
    fetchMock.mockResolvedValueOnce(reply(500));
    await expect(removeFromAudience("a@example.com")).rejects.toThrow("500");
  });
});
