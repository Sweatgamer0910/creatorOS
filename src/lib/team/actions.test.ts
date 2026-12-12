// Cross-workspace access tests for the team data (rooms, contributions,
// handoffs, Channel Memory). Signed in as user A (workspace "ws-a"), every
// attempt to read, change or attach to workspace B's records must fail.
// Prisma is an in-memory fake that honors the `where` clauses sent,
// including the `room: { workspaceId }` relation filter.

import { beforeEach, describe, expect, it, vi } from "vitest";

type Row = { id: string; [k: string]: unknown };
const db: Record<string, Row[]> = {};

function matches(row: Row, where: Record<string, unknown> = {}): boolean {
  return Object.entries(where).every(([k, v]) => {
    if (k === "room" && v && typeof v === "object") {
      const room = db.videoRoom.find((r) => r.id === row.roomId);
      return !!room && matches(room, v as Record<string, unknown>);
    }
    return row[k] === v;
  });
}

function model(name: string) {
  const rows = () => (db[name] ??= []);
  return {
    count: vi.fn(
      async ({ where }) => rows().filter((r) => matches(r, where)).length,
    ),
    findMany: vi.fn(async ({ where } = {}) =>
      rows().filter((r) => matches(r, where)),
    ),
    findFirst: vi.fn(
      async ({ where }) => rows().find((r) => matches(r, where)) ?? null,
    ),
    findUniqueOrThrow: vi.fn(async ({ where }) => {
      const row = rows().find((r) => r.id === where.id);
      if (!row) throw new Error("missing");
      return row;
    }),
    create: vi.fn(async ({ data }) => {
      const row = { id: `new-${rows().length}`, ...data } as Row;
      rows().push(row);
      return row;
    }),
    update: vi.fn(async ({ where, data }) => {
      const row = rows().find((r) => r.id === where.id)!;
      Object.assign(row, data);
      return row;
    }),
    updateMany: vi.fn(async ({ where, data }) => {
      const hit = rows().filter((r) => matches(r, where));
      hit.forEach((r) => Object.assign(r, data));
      return { count: hit.length };
    }),
    deleteMany: vi.fn(async ({ where }) => {
      const before = rows().length;
      db[name] = rows().filter((r) => !matches(r, where));
      return { count: before - db[name].length };
    }),
  };
}

const prismaFake = {
  workspace: {
    findUnique: vi.fn(async ({ where }) =>
      where.ownerId === "user-a" ? { id: "ws-a" } : null,
    ),
  },
  videoRoom: model("videoRoom"),
  contribution: model("contribution"),
  handoff: model("handoff"),
  channelMemoryEntry: model("channelMemoryEntry"),
  idea: model("idea"),
  script: model("script"),
  series: model("series"),
  contentItem: model("contentItem"),
  $transaction: vi.fn(async (ops: Promise<unknown>[]) => Promise.all(ops)),
};

vi.mock("@/lib/prisma", () => ({ prisma: prismaFake }));
vi.mock("@/lib/auth", () => ({
  auth: {
    api: { getSession: vi.fn(async () => ({ user: { id: "user-a" } })) },
  },
}));
vi.mock("next/headers", () => ({ headers: async () => new Headers() }));

const team = await import("./actions");

const roomFields = {
  stage: "idea",
  brief: "",
  titleOptions: [],
  shotList: [],
  thumbnailBrief: "",
  researchNotes: [],
  filmingChecklist: [],
};

beforeEach(() => {
  db.videoRoom = [
    { id: "room-a", workspaceId: "ws-a", title: "mine" },
    { id: "room-b", workspaceId: "ws-b", title: "SECRET room of B" },
  ];
  db.contribution = [
    { id: "k-a", roomId: "room-a", body: "mine", status: "proposed" },
    { id: "k-b", roomId: "room-b", body: "SECRET", status: "proposed" },
  ];
  db.handoff = [{ id: "h-b", roomId: "room-b" }];
  db.channelMemoryEntry = [
    { id: "m-a", workspaceId: "ws-a", text: "mine" },
    { id: "m-b", workspaceId: "ws-b", text: "SECRET memory of B" },
  ];
  db.idea = [{ id: "idea-b", workspaceId: "ws-b" }];
  db.script = [];
  db.series = [];
  db.contentItem = [{ id: "card-b", workspaceId: "ws-b" }];
});

describe("reading only returns your own workspace", () => {
  it("rooms and memory", async () => {
    expect((await team.listRooms()).map((r) => r.id)).toEqual(["room-a"]);
    expect((await team.listMemory()).map((m) => m.id)).toEqual(["m-a"]);
    await expect(team.getRoom("room-b")).rejects.toThrow("Not found");
  });

  it("another workspace's room's contributions and handoffs", async () => {
    await expect(team.listContributions("room-b")).rejects.toThrow("Not found");
    await expect(team.listHandoffs("room-b")).rejects.toThrow("Not found");
  });
});

describe("changing another workspace's records fails", () => {
  it("rooms", async () => {
    await expect(
      team.updateRoom("room-b", { title: "x", ...roomFields }),
    ).rejects.toThrow("Not found");
    await expect(team.deleteRoom("room-b")).rejects.toThrow("Not found");
    expect(db.videoRoom.find((r) => r.id === "room-b")?.title).toBe(
      "SECRET room of B",
    );
  });

  it("contributions", async () => {
    await expect(
      team.updateContribution("k-b", { body: "x", status: "accepted" }),
    ).rejects.toThrow("Not found");
    await expect(team.deleteContribution("k-b")).rejects.toThrow("Not found");
    expect(db.contribution.find((k) => k.id === "k-b")?.status).toBe(
      "proposed",
    );
  });

  it("memory", async () => {
    await expect(
      team.updateMemoryEntry("m-b", { category: "voice", text: "x" }),
    ).rejects.toThrow("Not found");
    await expect(team.deleteMemoryEntry("m-b")).rejects.toThrow("Not found");
  });

  it("adding to another workspace's room", async () => {
    await expect(
      team.createContribution("room-b", {
        author: "writer",
        kind: "fact",
        confidence: "high",
        evidence: [],
        body: "x",
        target: "brief",
      }),
    ).rejects.toThrow("Not found");
    await expect(
      team.createHandoff("room-b", {
        from: "researcher",
        to: "writer",
        target: "brief",
      }),
    ).rejects.toThrow("Not found");
  });
});

describe("linking to another workspace's records fails", () => {
  it("a room can't point at B's idea or pipeline card", async () => {
    await expect(
      team.createRoom({
        title: "x",
        stage: "idea",
        brief: "",
        researchNotes: [],
        ideaId: "idea-b",
      }),
    ).rejects.toThrow();
    await expect(
      team.updateRoom("room-a", {
        title: "x",
        ...roomFields,
        contentItemId: "card-b",
      }),
    ).rejects.toThrow();
  });
});

describe("honesty is enforced on the server", () => {
  it("an unsupported fact is stored as an exploratory hypothesis", async () => {
    const saved = await team.createContribution("room-a", {
      author: "analyst",
      kind: "fact",
      confidence: "high",
      evidence: ["  "],
      body: "Your audience loves Tuesdays.",
      target: "brief",
    });
    expect(saved).toMatchObject({
      kind: "hypothesis",
      confidence: "exploratory",
      evidence: [],
    });
  });
});
