import { prisma } from "@/lib/prisma";
import { getAccessToken } from "@/lib/analytics/youtubeProvider";
import { fetchMyChannel, fetchRecentUploads } from "./youtube";

// Daily captures of YouTube's own public counts: the channel's totals
// (ChannelSnapshot, for the dashboard's trend) and each recent video's
// counts (VideoCapture, for the Analyst). Every number stored is one
// YouTube reported, with the time it was read. Nothing is derived.
//
// YouTube API Services policy: API data is kept at most 30 days, so only
// videos published in the last 30 days are tracked and pruneOldCaptures
// deletes anything older.

export const RETENTION_DAYS = 30;
// The prune runs once a day, so data can outlive its cutoff by up to a day.
// Cutting off a day early keeps the real maximum at RETENTION_DAYS.
const WINDOW_DAYS = RETENTION_DAYS - 1;
const DAY_MS = 24 * 60 * 60 * 1000;
// A second capture within this window is skipped, so the cron and an
// on-demand refresh on the same day don't double up.
export const MIN_CAPTURE_GAP_MS = 20 * 60 * 60 * 1000;

export type CaptureResult =
  | { status: "captured"; videos: number }
  | { status: "fresh" }
  | { status: "no-channel" };

/** Captures today's counts for one user's workspace. Idempotent per day. */
export async function captureForUser(
  userId: string,
  now = new Date(),
): Promise<CaptureResult> {
  const workspace = await prisma.workspace.findUnique({
    where: { ownerId: userId },
    select: { id: true },
  });
  if (!workspace) return { status: "no-channel" };
  const google = await prisma.account.count({
    where: { userId, providerId: "google" },
  });
  if (google === 0) return { status: "no-channel" };

  const latest = await prisma.videoCapture.findFirst({
    where: { video: { workspaceId: workspace.id } },
    orderBy: { capturedAt: "desc" },
    select: { capturedAt: true },
  });
  const latestSnapshot = await prisma.channelSnapshot.findFirst({
    where: { channel: { workspaceId: workspace.id } },
    orderBy: { capturedAt: "desc" },
    select: { capturedAt: true },
  });
  const newest = Math.max(
    latest?.capturedAt.getTime() ?? 0,
    latestSnapshot?.capturedAt.getTime() ?? 0,
  );
  if (now.getTime() - newest < MIN_CAPTURE_GAP_MS) return { status: "fresh" };

  const accessToken = await getAccessToken(userId);
  const channel = await fetchMyChannel(accessToken);

  // Channel totals. youtubeChannelId is unique across workspaces; if another
  // workspace already holds this channel, leave its row alone.
  const existing = await prisma.channel.findUnique({
    where: { youtubeChannelId: channel.youtubeChannelId },
    select: { id: true, workspaceId: true },
  });
  let channelId: string | null = null;
  if (!existing) {
    const created = await prisma.channel.create({
      data: {
        youtubeChannelId: channel.youtubeChannelId,
        title: channel.title,
        thumbnailUrl: channel.thumbnailUrl,
        workspaceId: workspace.id,
      },
      select: { id: true },
    });
    channelId = created.id;
  } else if (existing.workspaceId === workspace.id) {
    channelId = existing.id;
    await prisma.channel.update({
      where: { id: existing.id },
      data: { title: channel.title, thumbnailUrl: channel.thumbnailUrl },
    });
  }
  if (channelId) {
    await prisma.channelSnapshot.create({
      data: {
        channelId,
        capturedAt: now,
        subscriberCount: channel.subscriberCount,
        viewCount: channel.viewCount,
        videoCount: channel.videoCount,
        // Lifetime watch time isn't in the Data API; leave it empty
        // rather than store a different kind of number.
        watchTimeMinutes: null,
      },
    });
  }

  if (!channel.uploadsPlaylistId) return { status: "captured", videos: 0 };
  const since = new Date(now.getTime() - WINDOW_DAYS * DAY_MS);
  const videos = await fetchRecentUploads(
    accessToken,
    channel.uploadsPlaylistId,
    since,
  );

  const publishedCards = await prisma.contentItem.findMany({
    where: { workspaceId: workspace.id, status: "published" },
    select: { id: true, title: true },
  });
  const cardFor = (title: string) => {
    const key = title.trim().toLowerCase();
    const hits = publishedCards.filter(
      (c) => c.title.trim().toLowerCase() === key,
    );
    return hits.length === 1 ? hits[0].id : null;
  };

  for (const v of videos) {
    const row = await prisma.publishedVideo.upsert({
      where: {
        workspaceId_youtubeVideoId: {
          workspaceId: workspace.id,
          youtubeVideoId: v.youtubeVideoId,
        },
      },
      create: {
        workspaceId: workspace.id,
        youtubeVideoId: v.youtubeVideoId,
        title: v.title,
        publishedAt: v.publishedAt,
        contentItemId: cardFor(v.title),
      },
      update: { title: v.title, publishedAt: v.publishedAt },
      select: { id: true, contentItemId: true },
    });
    if (!row.contentItemId) {
      const card = cardFor(v.title);
      if (card) {
        await prisma.publishedVideo.update({
          where: { id: row.id },
          data: { contentItemId: card },
        });
      }
    }
    await prisma.videoCapture.create({
      data: {
        videoId: row.id,
        capturedAt: now,
        viewCount: v.viewCount,
        likeCount: v.likeCount,
        commentCount: v.commentCount,
      },
    });
  }
  return { status: "captured", videos: videos.length };
}

/**
 * Deletes YouTube data older than the retention window, for everyone. A
 * channel with no capture left in the window (access revoked at Google, so
 * nothing refreshes it) goes too: its title and picture are API data as well.
 * It is recreated by the next successful capture.
 */
export async function pruneOldCaptures(now = new Date()) {
  const cutoff = new Date(now.getTime() - WINDOW_DAYS * DAY_MS);
  const [captures, videos, snapshots, channels] = await prisma.$transaction([
    prisma.videoCapture.deleteMany({ where: { capturedAt: { lt: cutoff } } }),
    prisma.publishedVideo.deleteMany({
      where: { publishedAt: { lt: cutoff } },
    }),
    prisma.channelSnapshot.deleteMany({
      where: { capturedAt: { lt: cutoff } },
    }),
    // After the snapshots above, so "none left" means none in the window.
    prisma.channel.deleteMany({
      where: { connectedAt: { lt: cutoff }, snapshots: { none: {} } },
    }),
  ]);
  return {
    captures: captures.count,
    videos: videos.count,
    snapshots: snapshots.count,
    channels: channels.count,
  };
}

/** The workspace's tracked videos, newest first, captures oldest first. */
export async function listPublishedVideos(workspaceId: string) {
  const rows = await prisma.publishedVideo.findMany({
    where: { workspaceId },
    orderBy: { publishedAt: "desc" },
    select: {
      youtubeVideoId: true,
      title: true,
      publishedAt: true,
      contentItemId: true,
      captures: {
        orderBy: { capturedAt: "asc" },
        select: {
          capturedAt: true,
          viewCount: true,
          likeCount: true,
          commentCount: true,
        },
      },
    },
  });
  return rows.map(({ youtubeVideoId, ...rest }) => ({
    id: youtubeVideoId,
    ...rest,
  }));
}

/** Stored channel totals for the dashboard, oldest first. */
export async function listChannelSnapshots(workspaceId: string) {
  return prisma.channelSnapshot.findMany({
    where: { channel: { workspaceId } },
    orderBy: { capturedAt: "asc" },
    select: {
      capturedAt: true,
      subscriberCount: true,
      viewCount: true,
      videoCount: true,
      watchTimeMinutes: true,
    },
  });
}
