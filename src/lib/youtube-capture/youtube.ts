// The YouTube Data API calls the capture job makes. Read-only, and cheap on
// quota: channels.list, playlistItems.list and videos.list cost 1 unit each
// (no search.list, which has its own 100-calls-a-day cap).

const API = "https://www.googleapis.com/youtube/v3";

async function get<T>(
  accessToken: string,
  path: string,
  params: Record<string, string>,
) {
  const res = await fetch(`${API}/${path}?${new URLSearchParams(params)}`, {
    headers: { Authorization: `Bearer ${accessToken}` },
  });
  if (!res.ok) {
    throw new Error(
      `YouTube Data API ${path}: ${res.status} - ${await res.text()}`,
    );
  }
  return (await res.json()) as T;
}

export type ChannelCounts = {
  youtubeChannelId: string;
  title: string;
  thumbnailUrl: string | null;
  uploadsPlaylistId: string | null;
  subscriberCount: number;
  viewCount: number;
  videoCount: number;
};

export async function fetchMyChannel(
  accessToken: string,
): Promise<ChannelCounts> {
  type Res = {
    items?: {
      id: string;
      snippet: { title: string; thumbnails?: { default?: { url?: string } } };
      statistics: {
        subscriberCount?: string;
        viewCount?: string;
        videoCount?: string;
      };
      contentDetails?: { relatedPlaylists?: { uploads?: string } };
    }[];
  };
  const data = await get<Res>(accessToken, "channels", {
    part: "snippet,statistics,contentDetails",
    mine: "true",
  });
  const c = data.items?.[0];
  if (!c) throw new Error("No YouTube channel found on this account");
  return {
    youtubeChannelId: c.id,
    title: c.snippet.title,
    thumbnailUrl: c.snippet.thumbnails?.default?.url ?? null,
    uploadsPlaylistId: c.contentDetails?.relatedPlaylists?.uploads ?? null,
    subscriberCount: Number(c.statistics.subscriberCount ?? 0),
    viewCount: Number(c.statistics.viewCount ?? 0),
    videoCount: Number(c.statistics.videoCount ?? 0),
  };
}

export type VideoCounts = {
  youtubeVideoId: string;
  title: string;
  publishedAt: Date;
  viewCount: number;
  likeCount: number | null;
  commentCount: number | null;
};

/**
 * Public videos from the uploads playlist published at or after `since`,
 * with YouTube's current counts. Like and comment counts are null when the
 * creator hides them, never zero.
 */
export async function fetchRecentUploads(
  accessToken: string,
  uploadsPlaylistId: string,
  since: Date,
): Promise<VideoCounts[]> {
  type Items = {
    items?: {
      contentDetails: { videoId: string; videoPublishedAt?: string };
    }[];
  };
  // Newest first; 50 covers any realistic 30-day upload count.
  const list = await get<Items>(accessToken, "playlistItems", {
    part: "contentDetails",
    playlistId: uploadsPlaylistId,
    maxResults: "50",
  });
  const ids = (list.items ?? [])
    .filter((i) => i.contentDetails.videoPublishedAt)
    .filter((i) => new Date(i.contentDetails.videoPublishedAt!) >= since)
    .map((i) => i.contentDetails.videoId);
  if (ids.length === 0) return [];

  type Videos = {
    items?: {
      id: string;
      snippet: { title: string; publishedAt: string };
      statistics: {
        viewCount?: string;
        likeCount?: string;
        commentCount?: string;
      };
      status: { privacyStatus: string };
    }[];
  };
  const data = await get<Videos>(accessToken, "videos", {
    part: "snippet,statistics,status",
    id: ids.join(","),
  });
  const count = (v?: string) => (v === undefined ? null : Number(v));
  return (data.items ?? [])
    .filter((v) => v.status.privacyStatus === "public")
    .map((v) => ({
      youtubeVideoId: v.id,
      title: v.snippet.title,
      publishedAt: new Date(v.snippet.publishedAt),
      viewCount: Number(v.statistics.viewCount ?? 0),
      likeCount: count(v.statistics.likeCount),
      commentCount: count(v.statistics.commentCount),
    }));
}
