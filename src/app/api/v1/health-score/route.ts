import { NextResponse } from "next/server";
import { handle } from "@/lib/api/v1";
import { loadChannel, NO_CHANNEL_HEALTH_SCORE } from "@/lib/api/channel";

// GET /api/v1/health-score -> HealthScore (always labeled with type and
// confidence; "Insufficient Data" when no channel is connected)
export const GET = handle(async () => {
  const channel = await loadChannel();
  return NextResponse.json(channel?.healthScore ?? NO_CHANNEL_HEALTH_SCORE);
});
