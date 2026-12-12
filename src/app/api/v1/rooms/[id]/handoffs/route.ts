import { NextResponse } from "next/server";
import { createHandoff, listHandoffs } from "@/lib/team/actions";
import { newHandoffSchema } from "@/lib/team/schema";
import { handle, jsonBody, type IdParams } from "@/lib/api/v1";

// GET /api/v1/rooms/:id/handoffs -> [Handoff], oldest first
export const GET = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  return NextResponse.json(await listHandoffs(id));
});

// POST /api/v1/rooms/:id/handoffs NewHandoff -> Handoff (201)
export const POST = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const body = await jsonBody(req, newHandoffSchema);
  return NextResponse.json(await createHandoff(id, body), { status: 201 });
});
