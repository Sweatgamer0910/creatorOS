// captureForUser: stores only what YouTube reported, at most once a day,
// only for the last 30 days, and never touches another workspace's channel.

import { beforeEach, describe, expect, it, vi } from "vitest";

const yt = vi.hoisted(() => ({
  fetchMyChannel: vi.fn(),
  fetchRecentUploads: vi.fn(),
}));
vi.mock("./youtube", () => yt);
vi.mock("@/lib/analytics/youtubeProvider", () => ({
  getAccessToken: vi.fn(async () => "token"),
}));

const p = vi.hoisted(() => ({
  workspace: { findUnique: vi.fn() },
  account: { count: vi.fn() },
  videoCapture: { findFirst: vi.fn(), create: vi.fn(), deleteMany: vi.fn() },
  channelSnapshot: { findFirst: vi.fn(), create: vi.fn(), deleteMany: vi.fn() },
  channel: {
    findUnique: vi.fn(),
    create: vi.fn(),
    update: vi.fn(),
    deleteMany: vi.fn(),
  },
  contentItem: { findMany: vi.fn() },
  publishedVideo: { upsert: vi.fn(), update: vi.fn(), deleteMany: vi.fn() },
  $transaction: vi.fn(async (ops: Promise<unknown>[]) => Promise.all(ops)),
}));
vi.mock("@/lib/prisma", () => ({ prisma: p }));

const { captureForUser, pruneOldCaptures } = await import("./capture");

const now = new Date("2026-12-12T09:00:00.000Z");
const myChannel = {
  youtubeChannelId: "UC1",
  title: "Mine",
  thumbnailUrl: null,
  uploadsPlaylistId: "UU1",
  subscriberCount: 10,
  viewCount: 200,
  videoCount: 3,
};

beforeEach(() => {
  vi.resetAllMocks();
  p.$transaction.mockImplementation(async (ops: Promise<unknown>[]) =>
    Promise.all(ops),
  );
  p.workspace.findUnique.mockResolvedValue({ id: "ws-a" });
  p.account.count.mockResolvedValue(1);
  p.videoCapture.findFirst.mockResolvedValue(null);
  p.channelSnapshot.findFirst.mockResolvedValue(null);
  p.channel.findUnique.mockResolvedValue(null);
  p.channel.create.mockResolvedValue({ id: "ch-a" });
  p.contentItem.findMany.mockResolvedValue([]);
  p.publishedVideo.upsert.mockResolvedValue({ id: "pv1", contentItemId: null });
  yt.fetchMyChannel.mockResolvedValue(myChannel);
  yt.fetchRecentUploads.mockResolvedValue([]);
});

describe("captureForUser", () => {
  it("does nothing without a connected Google account", async () => {
    p.account.count.mockResolvedValue(0);
    expect(await captureForUser("u", now)).toEqual({ status: "no-channel" });
    expect(yt.fetchMyChannel).not.toHaveBeenCalled();
  });

  it("skips when today's capture already ran", async () => {
    p.videoCapture.findFirst.mockResolvedValue({
      capturedAt: new Date(now.getTime() - 3 * 60 * 60 * 1000),
    });
    expect(await captureForUser("u", now)).toEqual({ status: "fresh" });
    expect(yt.fetchMyChannel).not.toHaveBeenCalled();
  });

  it("stores the channel's totals as YouTube reported them", async () => {
    await captureForUser("u", now);
    expect(p.channelSnapshot.create).toHaveBeenCalledWith({
      data: {
        channelId: "ch-a",
        capturedAt: now,
        subscriberCount: 10,
        viewCount: 200,
        videoCount: 3,
        watchTimeMinutes: null,
      },
    });
  });

  it("never writes a snapshot onto another workspace's channel", async () => {
    p.channel.findUnique.mockResolvedValue({ id: "ch-b", workspaceId: "ws-b" });
    await captureForUser("u", now);
    expect(p.channelSnapshot.create).not.toHaveBeenCalled();
    expect(p.channel.update).not.toHaveBeenCalled();
  });

  it("asks only for videos inside the window and keeps hidden counts null", async () => {
    yt.fetchRecentUploads.mockResolvedValue([
      {
        youtubeVideoId: "v1",
        title: "My Video",
        publishedAt: new Date("2026-12-05T15:00:00.000Z"),
        viewCount: 120,
        likeCount: null,
        commentCount: 4,
      },
    ]);
    expect(await captureForUser("u", now)).toEqual({
      status: "captured",
      videos: 1,
    });
    expect(yt.fetchRecentUploads.mock.calls[0][2]).toEqual(
      new Date("2026-11-13T09:00:00.000Z"),
    );
    expect(p.videoCapture.create).toHaveBeenCalledWith({
      data: {
        videoId: "pv1",
        capturedAt: now,
        viewCount: 120,
        likeCount: null,
        commentCount: 4,
      },
    });
  });

  it("links a pipeline card only on one exact title match", async () => {
    const upload = {
      youtubeVideoId: "v1",
      title: "My Video",
      publishedAt: new Date("2026-12-05T15:00:00.000Z"),
      viewCount: 1,
      likeCount: null,
      commentCount: null,
    };
    yt.fetchRecentUploads.mockResolvedValue([upload]);
    p.contentItem.findMany.mockResolvedValue([
      { id: "c1", title: " my video " },
    ]);
    await captureForUser("u", now);
    expect(p.publishedVideo.upsert.mock.calls[0][0].create.contentItemId).toBe(
      "c1",
    );

    vi.clearAllMocks();
    p.contentItem.findMany.mockResolvedValue([
      { id: "c1", title: "My Video" },
      { id: "c2", title: "My Video" },
    ]);
    await captureForUser("u", now);
    expect(
      p.publishedVideo.upsert.mock.calls[0][0].create.contentItemId,
    ).toBeNull();
  });
});

describe("pruneOldCaptures", () => {
  it("deletes a day early, so nothing outlives 30 days between daily runs", async () => {
    p.videoCapture.deleteMany.mockResolvedValue({ count: 2 });
    p.publishedVideo.deleteMany.mockResolvedValue({ count: 1 });
    p.channelSnapshot.deleteMany.mockResolvedValue({ count: 3 });
    p.channel.deleteMany.mockResolvedValue({ count: 1 });
    const cutoff = new Date("2026-11-13T09:00:00.000Z");
    expect(await pruneOldCaptures(now)).toEqual({
      captures: 2,
      videos: 1,
      snapshots: 3,
      channels: 1,
    });
    expect(p.videoCapture.deleteMany).toHaveBeenCalledWith({
      where: { capturedAt: { lt: cutoff } },
    });
    expect(p.publishedVideo.deleteMany).toHaveBeenCalledWith({
      where: { publishedAt: { lt: cutoff } },
    });
    expect(p.channel.deleteMany).toHaveBeenCalledWith({
      where: { connectedAt: { lt: cutoff }, snapshots: { none: {} } },
    });
  });
});
