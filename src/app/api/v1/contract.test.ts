// @vitest-environment node
//
// Locks /api/v1 to the contract the iOS app decodes (LiveCreatorAPI.swift
// and Models.swift on the ios-shell branch): lists are bare JSON arrays,
// single records are bare objects, and writes return the saved record.
// If one of these fails, the app breaks: change both sides together.

import { beforeEach, describe, expect, it, vi } from "vitest";
import { NextRequest } from "next/server";

const now = new Date("2026-12-11T09:30:00.000Z");
const idea = {
  id: "i1",
  title: "Idea",
  notes: null,
  seriesId: null,
  episodeNumber: null,
  createdAt: now,
  updatedAt: now,
  workspaceId: "w1",
};
const script = {
  id: "s1",
  title: "Script",
  hook: "",
  intro: "",
  body: "",
  outro: "",
  hookComplete: false,
  introComplete: false,
  bodyComplete: false,
  outroComplete: false,
  ideaId: null,
  createdAt: now,
  updatedAt: now,
};
const item = {
  id: "c1",
  title: "Card",
  status: "filming",
  dueDate: null,
  ideaId: null,
  scriptId: null,
};

const ideas = vi.hoisted(() => ({
  getIdeas: vi.fn(),
  getIdea: vi.fn(),
  createIdea: vi.fn(),
  updateIdea: vi.fn(),
  deleteIdea: vi.fn(),
}));
const scripts = vi.hoisted(() => ({
  getScripts: vi.fn(),
  getScript: vi.fn(),
  createScript: vi.fn(),
  updateScript: vi.fn(),
  deleteScript: vi.fn(),
}));
const pipeline = vi.hoisted(() => ({
  getContentItems: vi.fn(),
  getContentItem: vi.fn(),
  createContentItem: vi.fn(),
  updateContentItemStatus: vi.fn(),
  updateContentItemDueDate: vi.fn(),
  updateContentItemLink: vi.fn(),
  deleteContentItem: vi.fn(),
}));
const series = vi.hoisted(() => ({ getSeriesList: vi.fn() }));
const channel = vi.hoisted(() => ({ loadChannel: vi.fn() }));
const capture = vi.hoisted(() => ({
  captureForUser: vi.fn(),
  listPublishedVideos: vi.fn(),
  listChannelSnapshots: vi.fn(),
}));

vi.mock("@/lib/ideas/actions", () => ideas);
vi.mock("@/lib/scripts/actions", () => scripts);
vi.mock("@/lib/pipeline/actions", () => pipeline);
vi.mock("@/lib/series/actions", () => series);
vi.mock("@/lib/api/channel", async (orig) => ({
  ...(await orig<typeof import("@/lib/api/channel")>()),
  loadChannel: channel.loadChannel,
}));
vi.mock("@/lib/youtube-capture/capture", () => capture);
vi.mock("@/lib/api/workspace", () => ({
  requireWorkspace: vi.fn(async () => ({ userId: "u1", workspaceId: "w1" })),
}));
vi.mock("@/lib/auth", () => ({ auth: { api: {} } }));

const json = (method: string, body?: unknown) =>
  new NextRequest("http://localhost/api/v1/x", {
    method,
    body: body === undefined ? undefined : JSON.stringify(body),
    headers: { "content-type": "application/json" },
  });
const idParams = (id: string) => ({ params: Promise.resolve({ id }) });

beforeEach(() => vi.clearAllMocks());

describe("ideas", () => {
  it("GET returns a bare array", async () => {
    ideas.getIdeas.mockResolvedValue([idea]);
    const { GET } = await import("./ideas/route");
    const res = await GET(json("GET"), {});
    expect(Array.isArray(await res.json())).toBe(true);
  });

  it("POST returns the idea, 201", async () => {
    ideas.createIdea.mockResolvedValue(idea);
    const { POST } = await import("./ideas/route");
    const res = await POST(json("POST", { title: "Idea" }), {});
    expect(res.status).toBe(201);
    expect(await res.json()).toMatchObject({ id: "i1", title: "Idea" });
  });

  it("PATCH accepts a whole Idea, treats missing series as none, returns the idea", async () => {
    ideas.getIdea.mockResolvedValue(idea);
    const { PATCH } = await import("./ideas/[id]/route");
    const res = await PATCH(
      json("PATCH", {
        id: "i1",
        title: "Idea",
        createdAt: 786_000_000,
        updatedAt: 786_000_000,
      }),
      idParams("i1"),
    );
    expect(res.status).toBe(200);
    expect(ideas.updateIdea).toHaveBeenCalledWith("i1", "Idea", "", {
      seriesId: null,
      episodeNumber: null,
    });
    expect(await res.json()).toMatchObject({ id: "i1" });
  });

  it("DELETE is 204", async () => {
    const { DELETE } = await import("./ideas/[id]/route");
    const res = await DELETE(json("DELETE"), idParams("i1"));
    expect(res.status).toBe(204);
  });
});

describe("scripts", () => {
  it("GET list and GET one return bare JSON", async () => {
    scripts.getScripts.mockResolvedValue([script]);
    scripts.getScript.mockResolvedValue(script);
    const list = await (await import("./scripts/route")).GET(json("GET"), {});
    expect(Array.isArray(await list.json())).toBe(true);
    const one = await (
      await import("./scripts/[id]/route")
    ).GET(json("GET"), idParams("s1"));
    expect(await one.json()).toMatchObject({ id: "s1", hook: "" });
  });

  it("PATCH drops non-editable keys from a whole Script and returns it", async () => {
    scripts.getScript.mockResolvedValue(script);
    const { PATCH } = await import("./scripts/[id]/route");
    const res = await PATCH(
      json("PATCH", { ...script, hook: "New hook", workspaceId: "other" }),
      idParams("s1"),
    );
    expect(res.status).toBe(200);
    const sent = scripts.updateScript.mock.calls[0][1];
    expect(sent.hook).toBe("New hook");
    expect(sent).not.toHaveProperty("id");
    expect(sent).not.toHaveProperty("updatedAt");
    expect(sent).not.toHaveProperty("workspaceId");
    expect(await res.json()).toMatchObject({ id: "s1" });
  });
});

describe("pipeline", () => {
  it("GET returns a bare array", async () => {
    pipeline.getContentItems.mockResolvedValue([item]);
    const res = await (await import("./pipeline/route")).GET(json("GET"), {});
    expect(Array.isArray(await res.json())).toBe(true);
  });

  it("PATCH {status} returns the ContentItem", async () => {
    pipeline.getContentItem.mockResolvedValue(item);
    const { PATCH } = await import("./pipeline/[id]/route");
    const res = await PATCH(
      json("PATCH", { status: "filming" }),
      idParams("c1"),
    );
    expect(res.status).toBe(200);
    expect(await res.json()).toMatchObject({ id: "c1", status: "filming" });
    expect(pipeline.updateContentItemDueDate).not.toHaveBeenCalled();
  });

  it("PATCH {dueDate} sets it, null clears it, anything else is a 400", async () => {
    pipeline.getContentItem.mockResolvedValue(item);
    const { PATCH } = await import("./pipeline/[id]/route");
    const patch = (body: unknown) => PATCH(json("PATCH", body), idParams("c1"));

    expect(
      (await patch({ dueDate: "2026-12-24T12:00:00.000-06:00" })).status,
    ).toBe(200);
    expect(pipeline.updateContentItemDueDate).toHaveBeenLastCalledWith(
      "c1",
      new Date("2026-12-24T18:00:00.000Z"),
    );
    expect((await patch({ dueDate: null })).status).toBe(200);
    expect(pipeline.updateContentItemDueDate).toHaveBeenLastCalledWith(
      "c1",
      null,
    );
    expect((await patch({ dueDate: "tomorrow" })).status).toBe(400);
    expect(pipeline.updateContentItemDueDate).toHaveBeenCalledTimes(2);
    expect(pipeline.updateContentItemStatus).not.toHaveBeenCalled();
  });

  it("POST {title, ideaId, dueDate} creates a dated card, 201", async () => {
    pipeline.createContentItem.mockResolvedValue(item);
    const { POST } = await import("./pipeline/route");
    const res = await POST(
      json("POST", {
        title: "Card",
        ideaId: "i1",
        dueDate: "2026-12-24T18:00:00.000Z",
      }),
      {},
    );
    expect(res.status).toBe(201);
    expect(pipeline.createContentItem).toHaveBeenCalledWith("Card", {
      ideaId: "i1",
      scriptId: undefined,
      dueDate: new Date("2026-12-24T18:00:00.000Z"),
    });
  });
});

describe("series", () => {
  it("GET returns a bare array", async () => {
    series.getSeriesList.mockResolvedValue([{ id: "se1", title: "S" }]);
    const res = await (await import("./series/route")).GET(json("GET"), {});
    expect(await res.json()).toEqual([{ id: "se1", title: "S" }]);
  });
});

describe("channel routes", () => {
  const analytics = {
    channelTitle: "My Channel",
    currentStats: {
      subscriberCount: 10,
      viewCount: 200,
      videoCount: 3,
      watchTimeMinutes: 50,
    },
    last30Days: [],
    history: [],
  };
  const healthScore = {
    score: 70,
    label: "Good",
    summary: "s",
    isEstimate: true,
    type: "pattern",
    confidence: "medium",
  };

  it("without a channel: empty dashboard, labeled Insufficient Data, no insights", async () => {
    channel.loadChannel.mockResolvedValue(null);
    const dash = await (await import("./dashboard/route")).GET(json("GET"), {});
    expect(await dash.json()).toEqual({ channelTitle: null, history: [] });
    const hs = await (
      await import("./health-score/route")
    ).GET(json("GET"), {});
    expect(await hs.json()).toMatchObject({
      label: "Insufficient Data",
      type: "fact",
      confidence: "high",
    });
    const coach = await (
      await import("./coach/insights/route")
    ).GET(json("GET"), {});
    expect(await coach.json()).toEqual([]);
  });

  it("with the score hidden: a contract-shaped placeholder, and insights without it", async () => {
    channel.loadChannel.mockResolvedValue({ analytics, healthScore: null });
    const hs = await (
      await import("./health-score/route")
    ).GET(json("GET"), {});
    expect(await hs.json()).toMatchObject({
      score: 0,
      label: "Insufficient Data",
      type: "fact",
      confidence: "high",
    });
    const coach = await (
      await import("./coach/insights/route")
    ).GET(json("GET"), {});
    expect(JSON.stringify(await coach.json())).not.toContain("Health Score");
  });

  it("with a channel: stored captures then today's, the labeled score, labeled insights", async () => {
    channel.loadChannel.mockResolvedValue({ analytics, healthScore });
    capture.listChannelSnapshots.mockResolvedValue([
      {
        capturedAt: new Date("2026-12-10T09:00:00.000Z"),
        subscriberCount: 9,
        viewCount: 180,
        videoCount: 3,
        watchTimeMinutes: null,
      },
    ]);
    const dash = await (await import("./dashboard/route")).GET(json("GET"), {});
    const body = await dash.json();
    expect(body.channelTitle).toBe("My Channel");
    expect(body.history).toHaveLength(2);
    expect(body.history[0]).toMatchObject({
      capturedAt: "2026-12-10T09:00:00.000Z",
      subscriberCount: 9,
    });
    expect(body.history[1]).toMatchObject({
      subscriberCount: 10,
      viewCount: 200,
      videoCount: 3,
    });
    const hs = await (
      await import("./health-score/route")
    ).GET(json("GET"), {});
    expect(await hs.json()).toMatchObject({ score: 70, type: "pattern" });
    const coach = await (
      await import("./coach/insights/route")
    ).GET(json("GET"), {});
    const insights = await coach.json();
    expect(Array.isArray(insights)).toBe(true);
    for (const i of insights) {
      expect(i.type).toBeTruthy();
      expect(i.confidence).toBeTruthy();
    }
  });
});

describe("published videos", () => {
  const video = {
    id: "dQw4w9WgXcQ",
    title: "My video",
    publishedAt: new Date("2026-12-05T15:00:00.000Z"),
    contentItemId: null,
    captures: [
      {
        capturedAt: new Date("2026-12-06T09:00:00.000Z"),
        viewCount: 120,
        likeCount: 9,
        commentCount: null,
      },
    ],
  };

  it("GET refreshes, then returns a bare array of PublishedVideo", async () => {
    capture.listPublishedVideos.mockResolvedValue([video]);
    const res = await (
      await import("./videos/published/route")
    ).GET(json("GET"), {});
    expect(capture.captureForUser).toHaveBeenCalledWith("u1");
    expect(await res.json()).toEqual([
      {
        id: "dQw4w9WgXcQ",
        title: "My video",
        publishedAt: "2026-12-05T15:00:00.000Z",
        contentItemId: null,
        captures: [
          {
            capturedAt: "2026-12-06T09:00:00.000Z",
            viewCount: 120,
            likeCount: 9,
            commentCount: null,
          },
        ],
      },
    ]);
  });

  it("a failed YouTube refresh still returns what's stored", async () => {
    capture.captureForUser.mockRejectedValue(new Error("token expired"));
    capture.listPublishedVideos.mockResolvedValue([video]);
    const spy = vi.spyOn(console, "error").mockImplementation(() => {});
    const res = await (
      await import("./videos/published/route")
    ).GET(json("GET"), {});
    expect(res.status).toBe(200);
    expect(await res.json()).toHaveLength(1);
    spy.mockRestore();
  });
});
