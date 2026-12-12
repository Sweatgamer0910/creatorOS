import { NextResponse } from "next/server";
import { createRoom, listRooms } from "@/lib/team/actions";
import { newRoomSchema } from "@/lib/team/schema";
import { handle, jsonBody } from "@/lib/api/v1";

// GET /api/v1/rooms -> [VideoRoom], most recently updated first
export const GET = handle(async () => NextResponse.json(await listRooms()));

// POST /api/v1/rooms NewVideoRoom -> VideoRoom (201)
export const POST = handle(async (req) => {
  const body = await jsonBody(req, newRoomSchema);
  return NextResponse.json(await createRoom(body), { status: 201 });
});
