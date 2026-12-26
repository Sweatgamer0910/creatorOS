import { NextResponse } from "next/server";
import { handle } from "@/lib/api/v1";
import {
  HIDDEN_HEALTH_SCORE,
  loadChannel,
  NO_CHANNEL_HEALTH_SCORE,
} from "@/lib/api/channel";

// GET /api/v1/health-score -> HealthScore (always labeled with type and
// confidence; "Insufficient Data" when no channel is connected or the score
// is hidden)
export const GET = handle(async () => {
  const channel = await loadChannel();
  if (!channel) return NextResponse.json(NO_CHANNEL_HEALTH_SCORE);
  return NextResponse.json(channel.healthScore ?? HIDDEN_HEALTH_SCORE);
});
