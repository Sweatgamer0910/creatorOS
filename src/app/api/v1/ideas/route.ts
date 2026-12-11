import { z } from "zod";
import { createIdea, getIdeas } from "@/lib/ideas/actions";
import { handle, jsonBody } from "@/lib/api/v1";
import { NextResponse } from "next/server";

const createSchema = z.object({
  title: z.string().trim().min(1).max(300),
  notes: z.string().max(20_000).default(""),
  seriesId: z.string().optional(),
  episodeNumber: z.number().int().positive().optional(),
});

// GET /api/v1/ideas
export const GET = handle(async () => ({ ideas: await getIdeas() }));

// POST /api/v1/ideas { title, notes?, seriesId?, episodeNumber? }
export const POST = handle(async (req) => {
  const body = await jsonBody(req, createSchema);
  const idea = await createIdea(body.title, body.notes, {
    seriesId: body.seriesId,
    episodeNumber: body.episodeNumber,
  });
  return NextResponse.json({ idea }, { status: 201 });
});
