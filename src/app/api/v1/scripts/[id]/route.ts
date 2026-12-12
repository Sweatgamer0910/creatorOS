import { z } from "zod";
import { NextResponse } from "next/server";
import { deleteScript, getScript, updateScript } from "@/lib/scripts/actions";
import { ApiError, handle, jsonBody, type IdParams } from "@/lib/api/v1";
import { pickEditableScriptFields } from "@/lib/api/fields";

// GET /api/v1/scripts/:id -> Script
export const GET = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  const script = await getScript(id);
  if (!script) throw new ApiError(404, "Not found");
  return NextResponse.json(script);
});

// PATCH /api/v1/scripts/:id Script (or any subset of its editable fields)
// -> Script. Keys that aren't editable (id, updatedAt, idea…) are ignored.
export const PATCH = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const raw = await jsonBody(req, z.record(z.string(), z.unknown()));
  await updateScript(id, pickEditableScriptFields(raw));
  const script = await getScript(id);
  if (!script) throw new ApiError(404, "Not found");
  return NextResponse.json(script);
});

// DELETE /api/v1/scripts/:id -> 204
export const DELETE = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  await deleteScript(id);
});
