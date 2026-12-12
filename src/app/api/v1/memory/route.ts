import { NextResponse } from "next/server";
import { createMemoryEntry, listMemory } from "@/lib/team/actions";
import { newMemorySchema } from "@/lib/team/schema";
import { handle, jsonBody } from "@/lib/api/v1";

// GET /api/v1/memory -> [ChannelMemoryEntry], oldest first
export const GET = handle(async () => NextResponse.json(await listMemory()));

// POST /api/v1/memory NewMemoryEntry -> ChannelMemoryEntry (201)
export const POST = handle(async (req) => {
  const body = await jsonBody(req, newMemorySchema);
  return NextResponse.json(await createMemoryEntry(body), { status: 201 });
});
