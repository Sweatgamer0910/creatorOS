import { z } from "zod";
import { NextResponse } from "next/server";
import {
  deleteContentItem,
  getContentItem,
  updateContentItemDueDate,
  updateContentItemLink,
  updateContentItemStatus,
} from "@/lib/pipeline/actions";
import { PIPELINE_STAGES } from "@/lib/pipeline/stages";
import { ApiError, handle, jsonBody, type IdParams } from "@/lib/api/v1";

const statuses = PIPELINE_STAGES.map((s) => s.status) as [string, ...string[]];

const updateSchema = z
  .object({
    status: z.enum(statuses),
    // ISO-8601, any offset. null clears it; leaving it out keeps it.
    dueDate: z.iso.datetime({ offset: true }).nullable(),
    link: z.object({
      ideaId: z.string().nullable(),
      scriptId: z.string().nullable(),
    }),
  })
  .partial()
  .strict();

// PATCH /api/v1/pipeline/:id
//   { status?, dueDate?: ISO-8601 | null, link?: { ideaId, scriptId } }
//   -> ContentItem
export const PATCH = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const body = await jsonBody(req, updateSchema);
  if (body.status) {
    await updateContentItemStatus(
      id,
      body.status as Parameters<typeof updateContentItemStatus>[1],
    );
  }
  if (body.dueDate !== undefined) {
    await updateContentItemDueDate(
      id,
      body.dueDate === null ? null : new Date(body.dueDate),
    );
  }
  if (body.link) await updateContentItemLink(id, body.link);
  const item = await getContentItem(id);
  if (!item) throw new ApiError(404, "Not found");
  return NextResponse.json(item);
});

// DELETE /api/v1/pipeline/:id
export const DELETE = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  await deleteContentItem(id);
});
