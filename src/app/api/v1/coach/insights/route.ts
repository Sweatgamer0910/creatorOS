import { NextResponse } from "next/server";
import { handle } from "@/lib/api/v1";
import { loadChannel } from "@/lib/api/channel";
import { getCoachResponse } from "@/lib/growth-coach";

// GET /api/v1/coach/insights -> [CoachInsight] (rule-based, every insight
// labeled; empty when no channel is connected)
export const GET = handle(async () => {
  const channel = await loadChannel();
  if (!channel) return NextResponse.json([]);
  const { insights } = await getCoachResponse(
    channel.analytics,
    channel.healthScore,
  );
  return NextResponse.json(insights);
});
