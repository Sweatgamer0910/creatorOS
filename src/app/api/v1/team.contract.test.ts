// @vitest-environment node
//
// Locks the team routes (rooms, contributions, handoffs, memory) to what the
// iOS app sends and decodes (Models.swift on ios-shell: VideoRoom,
// NewVideoRoom, Contribution, NewContribution, Handoff, NewHandoff,
// ChannelMemoryEntry, NewMemoryEntry). Request bodies below are shaped
// exactly like Swift's JSONEncoder output, with fractional ISO-8601 dates.

import { beforeEach, describe, expect, it, vi } from "vitest";
import { NextRequest } from "next/server";
import { honestLabel } from "@/lib/team/schema";

const at = "2026-12-12T09:30:00.123Z";
const room = {
  id: "r1",
  title: "Room",
  stage: "idea",
  ideaId: null,
  scriptId: null,
  contentItemId: null,
  brief: "",
  titleOptions: [],
  shotList: [],
  thumbnailBrief: "",
  researchNotes: [],
  filmingChecklist: [],
  createdAt: new Date(at),
  updatedAt: new Date(at),
};
const contribution = {
  id: "k1",
  roomId: "r1",
  author: "writer",
  kind: "recommendation",
  confidence: "exploratory",
  evidence: [],
  body: "Try a colder open.",
  target: "script.hook",
  status: "proposed",
  createdAt: new Date(at),
};
const memoryEntry = {
  id: "m1",
  category: "voice",
  text: "Dry humor",
  source: "you",
  createdAt: new Date(at),
};

const team = vi.hoisted(() => ({
  listRooms: vi.fn(),
  getRoom: vi.fn(),
  createRoom: vi.fn(),
  updateRoom: vi.fn(),
  deleteRoom: vi.fn(),
  listContributions: vi.fn(),
  createContribution: vi.fn(),
  updateContribution: vi.fn(),
  deleteContribution: vi.fn(),
  listHandoffs: vi.fn(),
  createHandoff: vi.fn(),
  listMemory: vi.fn(),
  createMemoryEntry: vi.fn(),
  updateMemoryEntry: vi.fn(),
  deleteMemoryEntry: vi.fn(),
}));
vi.mock("@/lib/team/actions", () => team);
vi.mock("@/lib/auth", () => ({ auth: { api: {} } }));

const json = (method: string, body?: unknown) =>
  new NextRequest("http://localhost/api/v1/x", {
    method,
    body: body === undefined ? undefined : JSON.stringify(body),
    headers: { "content-type": "application/json" },
  });
const idParams = (id: string) => ({ params: Promise.resolve({ id }) });

beforeEach(() => vi.clearAllMocks());

describe("rooms", () => {
  it("GET returns a bare array", async () => {
    team.listRooms.mockResolvedValue([room]);
    const res = await (await import("./rooms/route")).GET(json("GET"), {});
    const body = await res.json();
    expect(Array.isArray(body)).toBe(true);
    expect(body[0]).toMatchObject({ id: "r1", createdAt: at });
    expect(body[0]).not.toHaveProperty("workspaceId");
  });

  it("POST takes a NewVideoRoom with research notes and returns 201", async () => {
    team.createRoom.mockResolvedValue(room);
    const { POST } = await import("./rooms/route");
    const res = await POST(
      json("POST", {
        title: "Room",
        stage: "idea",
        ideaId: "i1",
        brief: "",
        researchNotes: [
          {
            id: "n1",
            text: "Saved",
            link: "https://example.com/a",
            addedAt: at,
          },
          { id: "n2", text: "No link", addedAt: at },
        ],
      }),
      {},
    );
    expect(res.status).toBe(201);
    expect(team.createRoom.mock.calls[0][0]).toMatchObject({
      title: "Room",
      ideaId: "i1",
      researchNotes: [{ id: "n1" }, { id: "n2" }],
    });
  });

  it("POST rejects an unknown stage", async () => {
    const { POST } = await import("./rooms/route");
    const res = await POST(json("POST", { title: "Room", stage: "viral" }), {});
    expect(res.status).toBe(400);
    expect(team.createRoom).not.toHaveBeenCalled();
  });

  it("PATCH accepts a whole VideoRoom and drops server-owned keys", async () => {
    team.updateRoom.mockResolvedValue(room);
    const { PATCH } = await import("./rooms/[id]/route");
    const res = await PATCH(
      json("PATCH", {
        ...room,
        createdAt: at,
        updatedAt: at,
        workspaceId: "someone-else",
        titleOptions: ["A", "B"],
        filmingChecklist: [{ id: "c1", text: "Charge mic", isDone: true }],
      }),
      idParams("r1"),
    );
    expect(res.status).toBe(200);
    const sent = team.updateRoom.mock.calls[0][1];
    expect(team.updateRoom.mock.calls[0][0]).toBe("r1");
    expect(sent.titleOptions).toEqual(["A", "B"]);
    expect(sent).not.toHaveProperty("id");
    expect(sent).not.toHaveProperty("workspaceId");
    expect(sent).not.toHaveProperty("createdAt");
  });

  it("PATCH fills fields older rooms don't send", async () => {
    team.updateRoom.mockResolvedValue(room);
    const { PATCH } = await import("./rooms/[id]/route");
    await PATCH(
      json("PATCH", { title: "Room", stage: "filming" }),
      idParams("r1"),
    );
    expect(team.updateRoom.mock.calls[0][1]).toMatchObject({
      brief: "",
      titleOptions: [],
      shotList: [],
      thumbnailBrief: "",
      researchNotes: [],
      filmingChecklist: [],
    });
  });

  it("not found maps to 404, DELETE is 204", async () => {
    team.getRoom.mockRejectedValue(new Error("Not found"));
    const mod = await import("./rooms/[id]/route");
    expect((await mod.GET(json("GET"), idParams("x"))).status).toBe(404);
    expect((await mod.DELETE(json("DELETE"), idParams("r1"))).status).toBe(204);
  });
});

describe("contributions", () => {
  it("GET returns a bare array", async () => {
    team.listContributions.mockResolvedValue([contribution]);
    const res = await (
      await import("./rooms/[id]/contributions/route")
    ).GET(json("GET"), idParams("r1"));
    expect(await res.json()).toMatchObject([{ id: "k1", roomId: "r1" }]);
  });

  it("POST takes a NewContribution (roomId in body is ignored for the path)", async () => {
    team.createContribution.mockResolvedValue(contribution);
    const { POST } = await import("./rooms/[id]/contributions/route");
    const res = await POST(
      json("POST", {
        roomId: "other",
        author: "writer",
        kind: "recommendation",
        confidence: "medium",
        evidence: ["Memory: voice"],
        body: "Try a colder open.",
        target: "script.hook",
      }),
      idParams("r1"),
    );
    expect(res.status).toBe(201);
    expect(team.createContribution.mock.calls[0][0]).toBe("r1");
  });

  it("POST accepts a Take Check summary", async () => {
    team.createContribution.mockResolvedValue({
      ...contribution,
      target: "takes",
    });
    const { POST } = await import("./rooms/[id]/contributions/route");
    const res = await POST(
      json("POST", {
        roomId: "r1",
        author: "director",
        kind: "fact",
        confidence: "medium",
        evidence: ["Take 1, 1:32"],
        body: "Take check: Take 1 (1:32).",
        target: "takes",
      }),
      idParams("r1"),
    );
    expect(res.status).toBe(201);
    expect(team.createContribution.mock.calls[0][1]).toMatchObject({
      target: "takes",
    });
  });

  it("POST rejects an unknown target or teammate", async () => {
    const { POST } = await import("./rooms/[id]/contributions/route");
    const base = {
      author: "writer",
      kind: "fact",
      confidence: "high",
      evidence: [],
      body: "x",
      target: "brief",
    };
    expect(
      (
        await POST(
          json("POST", { ...base, target: "script.credits" }),
          idParams("r1"),
        )
      ).status,
    ).toBe(400);
    expect(
      (await POST(json("POST", { ...base, author: "intern" }), idParams("r1")))
        .status,
    ).toBe(400);
  });

  it("PATCH only passes body and status", async () => {
    team.updateContribution.mockResolvedValue(contribution);
    const { PATCH } = await import("./contributions/[id]/route");
    const res = await PATCH(
      json("PATCH", {
        ...contribution,
        createdAt: at,
        kind: "fact",
        confidence: "high",
        status: "accepted",
      }),
      idParams("k1"),
    );
    expect(res.status).toBe(200);
    expect(team.updateContribution.mock.calls[0][1]).toEqual({
      body: "Try a colder open.",
      status: "accepted",
    });
  });
});

describe("handoffs", () => {
  it("GET list and POST create", async () => {
    const handoff = {
      id: "h1",
      roomId: "r1",
      from: "researcher",
      to: "writer",
      target: "brief",
      createdAt: new Date(at),
    };
    team.listHandoffs.mockResolvedValue([handoff]);
    team.createHandoff.mockResolvedValue(handoff);
    const mod = await import("./rooms/[id]/handoffs/route");
    expect(
      await (await mod.GET(json("GET"), idParams("r1"))).json(),
    ).toMatchObject([{ id: "h1", from: "researcher", to: "writer" }]);
    const res = await mod.POST(
      json("POST", {
        roomId: "r1",
        from: "researcher",
        to: "writer",
        target: "brief",
      }),
      idParams("r1"),
    );
    expect(res.status).toBe(201);
  });
});

describe("memory", () => {
  it("GET returns a bare array; POST defaults source to you", async () => {
    team.listMemory.mockResolvedValue([memoryEntry]);
    team.createMemoryEntry.mockResolvedValue(memoryEntry);
    const mod = await import("./memory/route");
    expect(await (await mod.GET(json("GET"), {})).json()).toMatchObject([
      { id: "m1", source: "you" },
    ]);
    const res = await mod.POST(
      json("POST", { category: "voice", text: "Dry humor" }),
      {},
    );
    expect(res.status).toBe(201);
    expect(team.createMemoryEntry.mock.calls[0][0].source).toBe("you");
  });

  it("PATCH changes category and text, not who wrote it", async () => {
    team.updateMemoryEntry.mockResolvedValue(memoryEntry);
    const { PATCH } = await import("./memory/[id]/route");
    await PATCH(
      json("PATCH", {
        ...memoryEntry,
        createdAt: at,
        source: "analyst",
        category: "lesson",
      }),
      idParams("m1"),
    );
    expect(team.updateMemoryEntry.mock.calls[0][1]).toEqual({
      category: "lesson",
      text: "Dry humor",
    });
  });
});

describe("honestLabel (same rule as Models.swift)", () => {
  it("downgrades an unsupported fact", () => {
    expect(honestLabel("fact", "high", [" ", ""])).toEqual({
      kind: "hypothesis",
      confidence: "exploratory",
      evidence: [],
    });
  });
  it("caps confidence without evidence", () => {
    expect(honestLabel("recommendation", "high", [])).toMatchObject({
      kind: "recommendation",
      confidence: "exploratory",
    });
  });
  it("keeps labels that have evidence", () => {
    expect(honestLabel("fact", "high", [" 1,204 views on day 7 "])).toEqual({
      kind: "fact",
      confidence: "high",
      evidence: ["1,204 views on day 7"],
    });
  });
});
