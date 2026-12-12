import { NextResponse } from "next/server";
import { handle } from "@/lib/api/v1";
import { requireWorkspace } from "@/lib/api/workspace";
import {
  captureForUser,
  listPublishedVideos,
} from "@/lib/youtube-capture/capture";

// GET /api/v1/videos/published -> [PublishedVideo], newest first
//   { id (YouTube video id), title, publishedAt, contentItemId,
//     captures: [{ capturedAt, viewCount, likeCount, commentCount }] }
//
// Videos published in the last 30 days, with YouTube's own counts as
// captured once a day. If today's capture hasn't run yet, it runs now (a
// few quota units), so the Analyst never waits a day for the first numbers.
// A failed refresh still returns what's stored. [] with no channel.
export const GET = handle(async () => {
  const { userId, workspaceId } = await requireWorkspace();
  try {
    await captureForUser(userId);
  } catch (err) {
    console.error("[api/v1/videos/published] refresh failed:", err);
  }
  return NextResponse.json(await listPublishedVideos(workspaceId));
});
