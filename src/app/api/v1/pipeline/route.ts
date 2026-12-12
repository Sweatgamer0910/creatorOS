import { z } from "zod";
import { NextResponse } from "next/server";
import { createContentItem, getContentItems } from "@/lib/pipeline/actions";
import { handle, jsonBody } from "@/lib/api/v1";

const createSchema = z.object({
  title: z.string().trim().min(1).max(300),
  ideaId: z.string().optional(),
  scriptId: z.string().optional(),
});

// GET /api/v1/pipeline -> [ContentItem], newest first
export const GET = handle(async () =>
  NextResponse.json(await getContentItems()),
);

// POST /api/v1/pipeline { title, ideaId?, scriptId? } -> ContentItem
export const POST = handle(async (req) => {
  const body = await jsonBody(req, createSchema);
  const item = await createContentItem(body.title, {
    ideaId: body.ideaId,
    scriptId: body.scriptId,
  });
  return NextResponse.json(item, { status: 201 });
});
