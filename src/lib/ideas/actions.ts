"use server";

import { prisma } from "@/lib/prisma";
import { auth } from "@/lib/auth";
import { headers } from "next/headers";
import { revalidatePath } from "next/cache";
import { assertLinksInWorkspace } from "@/lib/workspace-access";

async function getWorkspaceId() {
  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) throw new Error("Not authenticated");

  const workspace = await prisma.workspace.findUnique({
    where: { ownerId: session.user.id },
  });
  if (!workspace) throw new Error("No workspace found");

  return workspace.id;
}

export async function createIdea(
  title: string,
  notes: string,
  series?: { seriesId?: string; episodeNumber?: number },
) {
  const workspaceId = await getWorkspaceId();
  await assertLinksInWorkspace(workspaceId, { seriesId: series?.seriesId });
  const idea = await prisma.idea.create({
    data: {
      title,
      notes,
      workspaceId,
      seriesId: series?.seriesId,
      episodeNumber: series?.episodeNumber,
    },
  });
  revalidatePath("/ideas");
  return idea;
}

export async function updateIdea(id: string, title: string, notes: string) {
  const workspaceId = await getWorkspaceId();
  const { count } = await prisma.idea.updateMany({
    where: { id, workspaceId },
    data: { title, notes },
  });
  if (count === 0) throw new Error("Not found");
  revalidatePath("/ideas");
}

export async function deleteIdea(id: string) {
  const workspaceId = await getWorkspaceId();
  const { count } = await prisma.idea.deleteMany({
    where: { id, workspaceId },
  });
  if (count === 0) throw new Error("Not found");
  revalidatePath("/ideas");
}

export async function getIdeas() {
  const workspaceId = await getWorkspaceId();
  return prisma.idea.findMany({
    where: { workspaceId },
    orderBy: { createdAt: "desc" },
    include: { series: { select: { id: true, title: true } } },
  });
}
