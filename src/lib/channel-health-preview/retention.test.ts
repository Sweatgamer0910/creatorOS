import { describe, expect, it, vi } from "vitest";

const p = vi.hoisted(() => ({
  channelCheckLead: { updateMany: vi.fn(), deleteMany: vi.fn() },
}));
vi.mock("@/lib/prisma", () => ({ prisma: p }));

const { clearOldLeadChannelNames } = await import("./retention");

describe("clearOldLeadChannelNames", () => {
  it("clears only the channel name, and only past the 30-day limit", async () => {
    p.channelCheckLead.updateMany.mockResolvedValue({ count: 2 });

    const cleared = await clearOldLeadChannelNames(
      new Date("2026-12-30T09:00:00.000Z"),
    );

    expect(cleared).toBe(2);
    expect(p.channelCheckLead.updateMany).toHaveBeenCalledWith({
      where: {
        createdAt: { lt: new Date("2026-12-01T09:00:00.000Z") },
        channelTitle: { not: "" },
      },
      data: { channelTitle: "" },
    });
    expect(p.channelCheckLead.deleteMany).not.toHaveBeenCalled();
  });
});
