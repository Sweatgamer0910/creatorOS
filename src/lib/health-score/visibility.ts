import { headers } from "next/headers";
import { auth } from "@/lib/auth";

// Who can see the Channel Health score, including the public preview.
//
// YouTube has to approve scores calculated from its data, so the score is
// hidden unless one of these is set:
// - HEALTH_SCORE_PUBLIC="true" shows it to everyone. Set it once YouTube
//   approves.
// - HEALTH_SCORE_EMAILS lists accounts (comma-separated) that can see it
//   before then, such as the demo account YouTube reviews.

export const isHealthScorePublic = () =>
  process.env.HEALTH_SCORE_PUBLIC === "true";

export function canSeeHealthScore(
  user: { email: string; emailVerified: boolean } | null | undefined,
): boolean {
  if (isHealthScorePublic()) return true;
  if (!user?.emailVerified) return false;
  const allowed = (process.env.HEALTH_SCORE_EMAILS ?? "")
    .split(",")
    .map((email) => email.trim().toLowerCase())
    .filter(Boolean);
  return allowed.includes(user.email.toLowerCase());
}

/** Same check for the person making this request, signed in or not. */
export async function canViewerSeeHealthScore(): Promise<boolean> {
  if (isHealthScorePublic()) return true;
  const session = await auth.api.getSession({ headers: await headers() });
  return canSeeHealthScore(session?.user);
}
