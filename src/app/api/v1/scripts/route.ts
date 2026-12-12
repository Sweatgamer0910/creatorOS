import { z } from "zod";
import { NextResponse } from "next/server";
import { createScript, getScripts } from "@/lib/scripts/actions";
import { handle, jsonBody } from "@/lib/api/v1";

const createSchema = z.object({
  title: z.string().trim().min(1).max(300),
  ideaId: z.string().optional(),
});

// GET /api/v1/scripts -> [Script], most recently edited first
export const GET = handle(async () => NextResponse.json(await getScripts()));

// POST /api/v1/scripts { title, ideaId? } -> Script
export const POST = handle(async (req) => {
  const body = await jsonBody(req, createSchema);
  const script = await createScript(body.title, body.ideaId);
  return NextResponse.json(script, { status: 201 });
});
