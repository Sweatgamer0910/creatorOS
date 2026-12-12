import { NextResponse } from "next/server";
import { handle } from "@/lib/api/v1";
import { loadChannel } from "@/lib/api/channel";
import { requireWorkspace } from "@/lib/api/workspace";
import { listChannelSnapshots } from "@/lib/youtube-capture/capture";

// GET /api/v1/dashboard -> DashboardSnapshot
//   { channelTitle: string | null, history: ChannelSnapshot[] }
//
// `history` holds real captures only, oldest first: the daily captures
// stored by the YouTube capture job (up to 30 days, the retention limit),
// then YouTube's current totals, read now. Past totals are never rebuilt
// from daily deltas; that would be a number YouTube never reported.
export const GET = handle(async () => {
  const channel = await loadChannel();
  if (!channel) {
    return NextResponse.json({ channelTitle: null, history: [] });
  }
  const { workspaceId } = await requireWorkspace();
  const stored = await listChannelSnapshots(workspaceId);
  const { channelTitle, currentStats } = channel.analytics;
  return NextResponse.json({
    channelTitle,
    history: [
      ...stored,
      {
        capturedAt: new Date().toISOString(),
        subscriberCount: currentStats.subscriberCount,
        viewCount: currentStats.viewCount,
        videoCount: currentStats.videoCount,
        // Left out on purpose: currentStats.watchTimeMinutes is a 30-day
        // sum, not a lifetime total like the other three counts.
        watchTimeMinutes: null,
      },
    ],
  });
});
