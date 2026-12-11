import { z } from "zod";
import {
  deleteContentItem,
  updateContentItemLink,
  updateContentItemStatus,
} from "@/lib/pipeline/actions";
import { PIPELINE_STAGES } from "@/lib/pipeline/stages";
import { handle, jsonBody, type IdParams } from "@/lib/api/v1";

const statuses = PIPELINE_STAGES.map((s) => s.status) as [string, ...string[]];

const updateSchema = z
  .object({
    status: z.enum(statuses),
    link: z.object({
      ideaId: z.string().nullable(),
      scriptId: z.string().nullable(),
    }),
  })
  .partial()
  .strict();

// PATCH /api/v1/pipeline/:id { status? , link?: { ideaId, scriptId } }
export const PATCH = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const body = await jsonBody(req, updateSchema);
  if (body.status) {
    await updateContentItemStatus(
      id,
      body.status as Parameters<typeof updateContentItemStatus>[1],
    );
  }
  if (body.link) await updateContentItemLink(id, body.link);
});

// DELETE /api/v1/pipeline/:id
export const DELETE = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  await deleteContentItem(id);
});
