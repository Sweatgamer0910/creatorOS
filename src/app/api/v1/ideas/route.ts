import { z } from "zod";
import { createIdea, getIdeas } from "@/lib/ideas/actions";
import { handle, jsonBody } from "@/lib/api/v1";
import { NextResponse } from "next/server";

const createSchema = z.object({
  title: z.string().trim().min(1).max(300),
  notes: z.string().max(20_000).nullish(),
  seriesId: z.string().nullish(),
  episodeNumber: z.number().int().positive().nullish(),
});

// GET /api/v1/ideas -> [Idea], newest first
export const GET = handle(async () => NextResponse.json(await getIdeas()));

// POST /api/v1/ideas NewIdea { title, notes?, seriesId?, episodeNumber? } -> Idea
export const POST = handle(async (req) => {
  const body = await jsonBody(req, createSchema);
  const idea = await createIdea(body.title, body.notes ?? "", {
    seriesId: body.seriesId ?? undefined,
    episodeNumber: body.episodeNumber ?? undefined,
  });
  return NextResponse.json(idea, { status: 201 });
});
