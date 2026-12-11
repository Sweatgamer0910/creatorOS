import { z } from "zod";
import { deleteScript, getScript, updateScript } from "@/lib/scripts/actions";
import { ApiError, handle, jsonBody, type IdParams } from "@/lib/api/v1";

// GET /api/v1/scripts/:id
export const GET = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  const script = await getScript(id);
  if (!script) throw new ApiError(404, "Not found");
  return { script };
});

// PATCH /api/v1/scripts/:id { any of: title, hook, intro, body, outro,
// hookComplete, introComplete, bodyComplete, outroComplete, ideaId }.
// updateScript itself whitelists and validates the fields.
export const PATCH = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const fields = await jsonBody(req, z.record(z.string(), z.unknown()));
  await updateScript(id, fields as Parameters<typeof updateScript>[1]);
});

// DELETE /api/v1/scripts/:id
export const DELETE = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  await deleteScript(id);
});
