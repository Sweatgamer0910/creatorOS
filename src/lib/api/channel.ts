import { headers } from "next/headers";
import { cache } from "react";
import { auth } from "@/lib/auth";
import { getChannelAnalytics, type ChannelAnalytics } from "@/lib/analytics";
import { getHealthScore, type HealthScore } from "@/lib/health-score";
import { canSeeHealthScore } from "@/lib/health-score/visibility";
import { ApiError } from "./v1";

// Channel data for /api/v1/dashboard, /health-score and /coach/insights.
// Same sources the website's dashboard and coach pages use, so both
// clients show the same numbers. `cache` dedupes within one request.

export type ChannelData = {
  analytics: ChannelAnalytics;
  /** null while the score is hidden from this person. */
  healthScore: HealthScore | null;
} | null;

export const loadChannel = cache(async (): Promise<ChannelData> => {
  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) throw new ApiError(401, "Not authenticated");
  // null = no YouTube channel connected yet. A connected channel whose
  // fetch fails (expired token, API outage) throws and becomes a 5xx.
  const analytics = await getChannelAnalytics(session.user.id);
  if (!analytics) return null;
  return {
    analytics,
    healthScore: canSeeHealthScore(session.user)
      ? await getHealthScore(analytics)
      : null,
  };
});

/** What the app shows before a channel is connected. A plain fact. */
export const NO_CHANNEL_HEALTH_SCORE = {
  score: 0,
  label: "Insufficient Data",
  summary: "Connect your YouTube channel to see a health score.",
  isEstimate: true,
  type: "fact",
  confidence: "high",
} satisfies HealthScore;

/** What the app shows while the score is hidden (health-score/visibility.ts). */
export const HIDDEN_HEALTH_SCORE = {
  ...NO_CHANNEL_HEALTH_SCORE,
  summary: "The health score isn't available right now.",
} satisfies HealthScore;
