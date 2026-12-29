// Daily capture of YouTube's public counts for every connected channel
// (see src/lib/youtube-capture/capture.ts), then deletes anything older than
// the 30-day retention window. One step per user, so one expired token or
// API error never stops the others, and Inngest retries just that step.
import { inngest } from "@/lib/inngest";
import { prisma } from "@/lib/prisma";
import { clearOldLeadChannelNames } from "@/lib/channel-health-preview/retention";
import {
  captureForUser,
  pruneOldCaptures,
} from "@/lib/youtube-capture/capture";

export const youtubeDailyCapture = inngest.createFunction(
  { id: "youtube-daily-capture", triggers: [{ cron: "TZ=UTC 0 9 * * *" }] },
  async ({ step }) => {
    const userIds = await step.run("list-connected-users", async () => {
      const accounts = await prisma.account.findMany({
        where: { providerId: "google" },
        select: { userId: true },
        distinct: ["userId"],
      });
      return accounts.map((a) => a.userId);
    });

    let failed = 0;
    for (const userId of userIds) {
      const ok = await step.run(`capture-${userId}`, async () => {
        try {
          await captureForUser(userId);
          return true;
        } catch (err) {
          // Expired or revoked tokens are expected; log and move on.
          console.error("[youtube-capture] user failed:", userId, err);
          return false;
        }
      });
      if (!ok) failed++;
    }

    const pruned = await step.run("prune", async () => pruneOldCaptures());
    const leadNamesCleared = await step.run("clear-old-lead-names", async () =>
      clearOldLeadChannelNames(),
    );
    return { users: userIds.length, failed, pruned, leadNamesCleared };
  },
);
