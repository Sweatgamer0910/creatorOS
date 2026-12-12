import { NextResponse } from "next/server";
import { handle } from "@/lib/api/v1";
import { loadChannel } from "@/lib/api/channel";

// GET /api/v1/dashboard -> DashboardSnapshot
//   { channelTitle: string | null, history: ChannelSnapshot[] }
//
// `history` holds real captures only, oldest first. Today that is one
// capture: YouTube's current totals, fetched now. Nothing stores totals
// over time yet, and rebuilding past totals from daily deltas would be a
// number YouTube never reported, so the app shows no trend line until a
// capture job exists (see the Analyst work in the iOS STATUS.md).
export const GET = handle(async () => {
  const channel = await loadChannel();
  if (!channel) {
    return NextResponse.json({ channelTitle: null, history: [] });
  }
  const { channelTitle, currentStats } = channel.analytics;
  return NextResponse.json({
    channelTitle,
    history: [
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
