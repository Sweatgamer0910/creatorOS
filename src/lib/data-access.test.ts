// Cross-workspace access tests for the server actions.
//
// Server actions are public POST endpoints: any signed-in user can call
// them with any arguments. These tests sign in as user A (workspace "ws-a")
// and try to read, change or link to records that belong to workspace
// "ws-b". Prisma is replaced with an in-memory fake that honors the `where`
// clauses the actions send, so a missing workspace scope shows up as a
// leaked or modified row, exactly like it would against the real database.

import { beforeEach, describe, expect, it, vi } from "vitest";

type Row = { id: string; workspaceId: string; [k: string]: unknown };

const db: Record<string, Row[]> = {};

function matches(row: Row, where: Record<string, unknown> = {}) {
  return Object.entries(where).every(([k, v]) => {
    if (v && typeof v === "object" && "not" in (v as object)) {
      return row[k] !== (v as { not: unknown }).not;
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
    create: vi.fn(async ({ data }) => {
      const row = { id: `new-${rows().length}`, ...data } as Row;
      rows().push(row);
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
  idea: model("idea"),
  script: model("script"),
  series: model("series"),
  contentItem: model("contentItem"),
};

vi.mock("@/lib/prisma", () => ({ prisma: prismaFake }));
vi.mock("@/lib/auth", () => ({
  auth: {
    api: { getSession: vi.fn(async () => ({ user: { id: "user-a" } })) },
  },
}));
vi.mock("next/headers", () => ({ headers: async () => new Headers() }));
vi.mock("next/cache", () => ({ revalidatePath: () => {} }));

const ideas = await import("@/lib/ideas/actions");
const scripts = await import("@/lib/scripts/actions");
const pipeline = await import("@/lib/pipeline/actions");

beforeEach(() => {
  db.idea = [
    { id: "idea-a", workspaceId: "ws-a", title: "mine" },
    { id: "idea-b", workspaceId: "ws-b", title: "SECRET idea of B" },
  ];
  db.script = [
    { id: "script-a", workspaceId: "ws-a", title: "mine" },
    { id: "script-b", workspaceId: "ws-b", title: "SECRET script of B" },
  ];
  db.series = [{ id: "series-b", workspaceId: "ws-b", title: "B's series" }];
  db.contentItem = [
    { id: "card-a", workspaceId: "ws-a", title: "mine", status: "idea" },
    { id: "card-b", workspaceId: "ws-b", title: "B's card", status: "idea" },
  ];
});

describe("reading only returns your own workspace", () => {
  it("getIdeas never includes another workspace's ideas", async () => {
    const result = await ideas.getIdeas();
    expect(result.map((i) => i.id)).toEqual(["idea-a"]);
  });

  it("getScript returns null for another workspace's script", async () => {
    expect(await scripts.getScript("script-b")).toBeNull();
  });
});

describe("changing another workspace's records fails", () => {
  it("updateIdea / deleteIdea", async () => {
    await expect(ideas.updateIdea("idea-b", "x", "y")).rejects.toThrow();
    await expect(ideas.deleteIdea("idea-b")).rejects.toThrow();
    expect(db.idea.find((i) => i.id === "idea-b")?.title).toBe(
      "SECRET idea of B",
    );
  });

  it("updateScript / deleteScript", async () => {
    await expect(
      scripts.updateScript("script-b", { title: "x" }),
    ).rejects.toThrow();
    await expect(scripts.deleteScript("script-b")).rejects.toThrow();
  });

  it("pipeline status, link and delete", async () => {
    await expect(
      pipeline.updateContentItemStatus("card-b", "editing"),
    ).rejects.toThrow();
    await expect(
      pipeline.updateContentItemLink("card-b", {
        ideaId: null,
        scriptId: null,
      }),
    ).rejects.toThrow();
    await expect(pipeline.deleteContentItem("card-b")).rejects.toThrow();
    expect(db.contentItem.find((c) => c.id === "card-b")?.status).toBe("idea");
  });
});

describe("linking to another workspace's records fails", () => {
  it("createContentItem with a foreign idea or script", async () => {
    await expect(
      pipeline.createContentItem("x", { ideaId: "idea-b" }),
    ).rejects.toThrow();
    await expect(
      pipeline.createContentItem("x", { scriptId: "script-b" }),
    ).rejects.toThrow();
    expect(db.contentItem).toHaveLength(2);
  });

  it("updateContentItemLink to a foreign idea", async () => {
    await expect(
      pipeline.updateContentItemLink("card-a", {
        ideaId: "idea-b",
        scriptId: null,
      }),
    ).rejects.toThrow();
    expect(
      db.contentItem.find((c) => c.id === "card-a")?.ideaId,
    ).toBeUndefined();
  });

  it("createScript from a foreign idea", async () => {
    await expect(scripts.createScript("x", "idea-b")).rejects.toThrow();
  });

  it("updateScript relinking to a foreign idea", async () => {
    await expect(
      scripts.updateScript("script-a", { ideaId: "idea-b" }),
    ).rejects.toThrow();
  });

  it("createIdea in a foreign series", async () => {
    await expect(
      ideas.createIdea("x", "", { seriesId: "series-b" }),
    ).rejects.toThrow();
  });

  it("own links still work", async () => {
    await pipeline.createContentItem("ok", {
      ideaId: "idea-a",
      scriptId: "script-a",
    });
    expect(db.contentItem).toHaveLength(3);
  });
});

describe("input that only the TypeScript types forbid", () => {
  it("updateScript rejects extra columns like workspaceId", async () => {
    await expect(
      scripts.updateScript("script-a", { workspaceId: "ws-b" } as never),
    ).rejects.toThrow();
    expect(db.script.find((s) => s.id === "script-a")?.workspaceId).toBe(
      "ws-a",
    );
  });

  it("updateContentItemStatus rejects unknown stages", async () => {
    await expect(
      pipeline.updateContentItemStatus("card-a", "hacked" as never),
    ).rejects.toThrow();
  });
});
