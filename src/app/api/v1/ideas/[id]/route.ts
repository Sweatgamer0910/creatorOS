import { z } from "zod";
import { NextResponse } from "next/server";
import { deleteIdea, getIdea, updateIdea } from "@/lib/ideas/actions";
import { ApiError, handle, jsonBody, type IdParams } from "@/lib/api/v1";

// The app sends the whole Idea back (id and timestamps included, which are
// ignored). Swift leaves nil fields out of the JSON, so a missing seriesId
// or episodeNumber means "none": this is a full replace of the editable
// fields, not a partial patch.
const updateSchema = z.object({
  title: z.string().trim().min(1).max(300),
  notes: z.string().max(20_000).nullish(),
  seriesId: z.string().nullish(),
  episodeNumber: z.number().int().positive().nullish(),
});

// PATCH /api/v1/ideas/:id Idea -> Idea
export const PATCH = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const body = await jsonBody(req, updateSchema);
  await updateIdea(id, body.title, body.notes ?? "", {
    seriesId: body.seriesId ?? null,
    episodeNumber: body.episodeNumber ?? null,
  });
  const idea = await getIdea(id);
  if (!idea) throw new ApiError(404, "Not found");
  return NextResponse.json(idea);
});

// DELETE /api/v1/ideas/:id -> 204
export const DELETE = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  await deleteIdea(id);
});
