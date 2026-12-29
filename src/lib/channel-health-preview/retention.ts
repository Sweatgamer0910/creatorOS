import { prisma } from "@/lib/prisma";

// YouTube API Services policy: a channel's name is API data, so it can be
// kept for at most 30 days. The email address is the visitor's own and stays
// until they ask us to remove it, so the row is kept and only the name is
// cleared. The follow-up emails finish by day 11 and carry the name in their
// own event, so nothing still needs it here.
//
// The job runs once a day; cutting off a day early keeps the real maximum
// at 30 days (same reasoning as src/lib/youtube-capture/capture.ts).
const CUTOFF_DAYS = 29;
const DAY_MS = 24 * 60 * 60 * 1000;

/** Clears the channel name from Channel Health leads older than the limit. */
export async function clearOldLeadChannelNames(now = new Date()) {
  const { count } = await prisma.channelCheckLead.updateMany({
    where: {
      createdAt: { lt: new Date(now.getTime() - CUTOFF_DAYS * DAY_MS) },
      channelTitle: { not: "" },
    },
    data: { channelTitle: "" },
  });
  return count;
}
