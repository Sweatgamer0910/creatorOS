import { headers } from "next/headers";
import { prisma } from "@/lib/prisma";
import { auth } from "@/lib/auth";
import { assertLinksInWorkspace } from "@/lib/workspace-access";
import type { Prisma } from "@/generated/prisma/client";
import {
  honestLabel,
  type NewContribution,
  type NewHandoff,
  type NewMemory,
  type NewRoom,
  type UpdateContribution,
  type UpdateMemory,
  type UpdateRoom,
} from "./schema";

// Data access for the team (Video Rooms, contributions, handoffs, Channel
// Memory). Only the iOS app uses these today, through /api/v1. This is a
// plain server module, not "use server": none of it should be reachable as
// a server action from the website until a web screen needs it.
//
// Every query is scoped to the caller's workspace. Contributions and
// handoffs belong to a room, so access to them is checked through the room.

async function getWorkspaceId() {
  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) throw new Error("Not authenticated");
  const workspace = await prisma.workspace.findUnique({
    where: { ownerId: session.user.id },
    select: { id: true },
  });
  if (!workspace) throw new Error("No workspace found");
  return workspace.id;
}

// Fields the app decodes. workspaceId stays out of team responses.
const roomSelect = {
  id: true,
  title: true,
  stage: true,
  ideaId: true,
  scriptId: true,
  contentItemId: true,
  brief: true,
  titleOptions: true,
  shotList: true,
  thumbnailBrief: true,
  researchNotes: true,
  filmingChecklist: true,
  createdAt: true,
  updatedAt: true,
} satisfies Prisma.VideoRoomSelect;

const contributionSelect = {
  id: true,
  roomId: true,
  author: true,
  kind: true,
  confidence: true,
  evidence: true,
  body: true,
  target: true,
  status: true,
  createdAt: true,
} satisfies Prisma.ContributionSelect;

const handoffSelect = {
  id: true,
  roomId: true,
  from: true,
  to: true,
  target: true,
  createdAt: true,
} satisfies Prisma.HandoffSelect;

const memorySelect = {
  id: true,
  category: true,
  text: true,
  source: true,
  createdAt: true,
} satisfies Prisma.ChannelMemoryEntrySelect;

async function assertRoomInWorkspace(workspaceId: string, roomId: string) {
  const n = await prisma.videoRoom.count({
    where: { id: roomId, workspaceId },
  });
  if (n === 0) throw new Error("Not found");
}

// ----- Rooms -----

export async function listRooms() {
  const workspaceId = await getWorkspaceId();
  return prisma.videoRoom.findMany({
    where: { workspaceId },
    orderBy: { updatedAt: "desc" },
    select: roomSelect,
  });
}

export async function getRoom(id: string) {
  const workspaceId = await getWorkspaceId();
  const room = await prisma.videoRoom.findFirst({
    where: { id, workspaceId },
    select: roomSelect,
  });
  if (!room) throw new Error("Not found");
  return room;
}

export async function createRoom(input: NewRoom) {
  const workspaceId = await getWorkspaceId();
  await assertLinksInWorkspace(workspaceId, input);
  return prisma.videoRoom.create({
    data: {
      workspaceId,
      title: input.title,
      stage: input.stage,
      ideaId: input.ideaId ?? null,
      scriptId: input.scriptId ?? null,
      contentItemId: input.contentItemId ?? null,
      brief: input.brief,
      researchNotes: input.researchNotes as Prisma.InputJsonValue,
    },
    select: roomSelect,
  });
}

export async function updateRoom(id: string, input: UpdateRoom) {
  const workspaceId = await getWorkspaceId();
  await assertLinksInWorkspace(workspaceId, input);
  const { count } = await prisma.videoRoom.updateMany({
    where: { id, workspaceId },
    data: {
      title: input.title,
      stage: input.stage,
      ideaId: input.ideaId ?? null,
      scriptId: input.scriptId ?? null,
      contentItemId: input.contentItemId ?? null,
      brief: input.brief,
      titleOptions: input.titleOptions,
      shotList: input.shotList,
      thumbnailBrief: input.thumbnailBrief,
      researchNotes: input.researchNotes as Prisma.InputJsonValue,
      filmingChecklist: input.filmingChecklist as Prisma.InputJsonValue,
    },
  });
  if (count === 0) throw new Error("Not found");
  return getRoom(id);
}

export async function deleteRoom(id: string) {
  const workspaceId = await getWorkspaceId();
  const { count } = await prisma.videoRoom.deleteMany({
    where: { id, workspaceId },
  });
  if (count === 0) throw new Error("Not found");
}

// ----- Contributions -----

export async function listContributions(roomId: string) {
  const workspaceId = await getWorkspaceId();
  await assertRoomInWorkspace(workspaceId, roomId);
  return prisma.contribution.findMany({
    where: { roomId },
    orderBy: { createdAt: "asc" },
    select: contributionSelect,
  });
}

export async function createContribution(
  roomId: string,
  input: NewContribution,
) {
  const workspaceId = await getWorkspaceId();
  await assertRoomInWorkspace(workspaceId, roomId);
  const label = honestLabel(input.kind, input.confidence, input.evidence);
  const [contribution] = await prisma.$transaction([
    prisma.contribution.create({
      data: {
        roomId,
        author: input.author,
        kind: label.kind,
        confidence: label.confidence,
        evidence: label.evidence,
        body: input.body,
        target: input.target,
      },
      select: contributionSelect,
    }),
    // New team work counts as room activity (the Producer's "stuck" rule).
    prisma.videoRoom.update({
      where: { id: roomId },
      data: { updatedAt: new Date() },
      select: { id: true },
    }),
  ]);
  return contribution;
}

export async function updateContribution(
  id: string,
  input: UpdateContribution,
) {
  const workspaceId = await getWorkspaceId();
  const { count } = await prisma.contribution.updateMany({
    where: { id, room: { workspaceId } },
    data: { body: input.body, status: input.status },
  });
  if (count === 0) throw new Error("Not found");
  const saved = await prisma.contribution.findUniqueOrThrow({
    where: { id },
    select: contributionSelect,
  });
  return saved;
}

export async function deleteContribution(id: string) {
  const workspaceId = await getWorkspaceId();
  const { count } = await prisma.contribution.deleteMany({
    where: { id, room: { workspaceId } },
  });
  if (count === 0) throw new Error("Not found");
}

// ----- Handoffs -----

export async function listHandoffs(roomId: string) {
  const workspaceId = await getWorkspaceId();
  await assertRoomInWorkspace(workspaceId, roomId);
  return prisma.handoff.findMany({
    where: { roomId },
    orderBy: { createdAt: "asc" },
    select: handoffSelect,
  });
}

export async function createHandoff(roomId: string, input: NewHandoff) {
  const workspaceId = await getWorkspaceId();
  await assertRoomInWorkspace(workspaceId, roomId);
  return prisma.handoff.create({
    data: { roomId, from: input.from, to: input.to, target: input.target },
    select: handoffSelect,
  });
}

// ----- Channel Memory -----

export async function listMemory() {
  const workspaceId = await getWorkspaceId();
  return prisma.channelMemoryEntry.findMany({
    where: { workspaceId },
    orderBy: { createdAt: "asc" },
    select: memorySelect,
  });
}

export async function createMemoryEntry(input: NewMemory) {
  const workspaceId = await getWorkspaceId();
  return prisma.channelMemoryEntry.create({
    data: {
      workspaceId,
      category: input.category,
      text: input.text,
      source: input.source,
    },
    select: memorySelect,
  });
}

export async function updateMemoryEntry(id: string, input: UpdateMemory) {
  const workspaceId = await getWorkspaceId();
  const { count } = await prisma.channelMemoryEntry.updateMany({
    where: { id, workspaceId },
    data: { category: input.category, text: input.text },
  });
  if (count === 0) throw new Error("Not found");
  return prisma.channelMemoryEntry.findUniqueOrThrow({
    where: { id },
    select: memorySelect,
  });
}

export async function deleteMemoryEntry(id: string) {
  const workspaceId = await getWorkspaceId();
  const { count } = await prisma.channelMemoryEntry.deleteMany({
    where: { id, workspaceId },
  });
  if (count === 0) throw new Error("Not found");
}
