import { z } from "zod";
import { deleteIdea, updateIdea } from "@/lib/ideas/actions";
import { handle, jsonBody, type IdParams } from "@/lib/api/v1";

const updateSchema = z.object({
  title: z.string().trim().min(1).max(300),
  notes: z.string().max(20_000),
});

// PATCH /api/v1/ideas/:id { title, notes }
export const PATCH = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const body = await jsonBody(req, updateSchema);
  await updateIdea(id, body.title, body.notes);
});

// DELETE /api/v1/ideas/:id
export const DELETE = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  await deleteIdea(id);
});
