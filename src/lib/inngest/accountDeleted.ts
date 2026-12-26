// Takes someone off the email list after they delete their account. Runs in
// Inngest rather than inside deleteAccount so a Resend outage never blocks
// the deletion, and a failed removal is retried instead of lost.
import { inngest } from "@/lib/inngest";
import { prisma } from "@/lib/prisma";
import { removeFromAudience } from "@/lib/resend-audience";

export const removeDeletedUserEmail = inngest.createFunction(
  {
    id: "remove-deleted-user-email",
    name: "Remove a deleted user from the email list",
    retries: 10,
    triggers: [{ event: "app/user.deleted" }],
  },
  async ({ event, step }) => {
    const { email } = event.data as { email: string };
    await step.run("remove-contact", async () => {
      // They may have signed up again with the same address before a retry.
      const user = await prisma.user.findUnique({
        where: { email },
        select: { id: true },
      });
      if (user) return;
      await removeFromAudience(email);
    });
  },
);
