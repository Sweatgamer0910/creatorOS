import { headers } from "next/headers";
import { auth } from "@/lib/auth";
import { prisma } from "@/lib/prisma";
import { ApiError, handle } from "@/lib/api/v1";

// GET /api/v1/me: who the token belongs to, plus their workspace.
export const GET = handle(async () => {
  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) throw new ApiError(401, "Not authenticated");
  const workspace = await prisma.workspace.findUnique({
    where: { ownerId: session.user.id },
    select: { id: true, name: true },
  });
  const youtube = await prisma.account.count({
    where: { userId: session.user.id, providerId: "google" },
  });
  return {
    user: {
      id: session.user.id,
      name: session.user.name,
      email: session.user.email,
      image: session.user.image ?? null,
    },
    workspace,
    youtubeConnected: youtube > 0,
  };
});
