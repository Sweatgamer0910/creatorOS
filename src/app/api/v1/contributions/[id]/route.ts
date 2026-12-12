import { NextResponse } from "next/server";
import { deleteContribution, updateContribution } from "@/lib/team/actions";
import { updateContributionSchema } from "@/lib/team/schema";
import { handle, jsonBody, type IdParams } from "@/lib/api/v1";

// PATCH /api/v1/contributions/:id (the whole Contribution) -> Contribution
// Only body and status change; author, labels and evidence stay as proposed.
export const PATCH = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const body = await jsonBody(req, updateContributionSchema);
  return NextResponse.json(await updateContribution(id, body));
});

// DELETE /api/v1/contributions/:id
export const DELETE = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  await deleteContribution(id);
});
