import { describe, expect, it } from "vitest";
import { NextRequest } from "next/server";
import { z } from "zod";
import { ApiError, handle, jsonBody } from "./v1";
import { ForeignLinkError } from "@/lib/workspace-access";

const req = (body?: string, type = "application/json") =>
  new NextRequest("http://localhost/api/v1/x", {
    method: "POST",
    body,
    headers: type ? { "content-type": type } : {},
  });

describe("api/v1 error mapping", () => {
  const cases: [unknown, number][] = [
    [new Error("Not authenticated"), 401],
    [new Error("Not found"), 404],
    [new ForeignLinkError("ideaId"), 404],
    [new ApiError(415, "x"), 415],
    [new Error("something internal"), 500],
  ];
  for (const [err, status] of cases) {
    it(`${(err as Error).message} -> ${status}`, async () => {
      const res = await handle(async () => {
        throw err;
      })(req(), {});
      expect(res.status).toBe(status);
      // Internal error messages never leak to the client.
      if (status === 500)
        expect(await res.json()).toEqual({ error: "Server error" });
    });
  }

  it("undefined result is 204", async () => {
    const res = await handle(async () => undefined)(req(), {});
    expect(res.status).toBe(204);
  });
});

describe("jsonBody", () => {
  const schema = z.object({ title: z.string() }).strict();

  it("rejects non-JSON content types (CSRF guard)", async () => {
    await expect(
      jsonBody(req("title=x", "application/x-www-form-urlencoded"), schema),
    ).rejects.toMatchObject({ status: 415 });
  });

  it("rejects malformed JSON", async () => {
    await expect(jsonBody(req("{nope"), schema)).rejects.toMatchObject({
      status: 400,
    });
  });

  it("rejects unknown keys", async () => {
    await expect(
      jsonBody(req('{"title":"a","workspaceId":"b"}'), schema),
    ).rejects.toThrow();
  });

  it("parses valid bodies", async () => {
    await expect(jsonBody(req('{"title":"a"}'), schema)).resolves.toEqual({
      title: "a",
    });
  });
});
