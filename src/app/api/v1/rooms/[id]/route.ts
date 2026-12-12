import { NextResponse } from "next/server";
import { deleteRoom, getRoom, updateRoom } from "@/lib/team/actions";
import { updateRoomSchema } from "@/lib/team/schema";
import { handle, jsonBody, type IdParams } from "@/lib/api/v1";

// GET /api/v1/rooms/:id -> VideoRoom
export const GET = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  return NextResponse.json(await getRoom(id));
});

// PATCH /api/v1/rooms/:id (the whole VideoRoom) -> VideoRoom
export const PATCH = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const body = await jsonBody(req, updateRoomSchema);
  return NextResponse.json(await updateRoom(id, body));
});

// DELETE /api/v1/rooms/:id (its contributions and handoffs go with it)
export const DELETE = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  await deleteRoom(id);
});
