import { NextResponse } from "next/server";
import { deleteMemoryEntry, updateMemoryEntry } from "@/lib/team/actions";
import { updateMemorySchema } from "@/lib/team/schema";
import { handle, jsonBody, type IdParams } from "@/lib/api/v1";

// PATCH /api/v1/memory/:id (the whole ChannelMemoryEntry) -> ChannelMemoryEntry
// Category and text change; who wrote it stays.
export const PATCH = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const body = await jsonBody(req, updateMemorySchema);
  return NextResponse.json(await updateMemoryEntry(id, body));
});

// DELETE /api/v1/memory/:id
export const DELETE = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  await deleteMemoryEntry(id);
});
