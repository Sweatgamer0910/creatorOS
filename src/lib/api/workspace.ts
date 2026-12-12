import { headers } from "next/headers";
import { auth } from "@/lib/auth";
import { prisma } from "@/lib/prisma";
import { ApiError } from "./v1";

/** The signed-in user's id and workspace id, for /api/v1 routes. */
export async function requireWorkspace() {
  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) throw new ApiError(401, "Not authenticated");
  const workspace = await prisma.workspace.findUnique({
    where: { ownerId: session.user.id },
    select: { id: true },
  });
  if (!workspace) throw new ApiError(404, "Not found");
  return { userId: session.user.id, workspaceId: workspace.id };
}
