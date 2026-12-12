import { NextResponse } from "next/server";
import { createContribution, listContributions } from "@/lib/team/actions";
import { newContributionSchema } from "@/lib/team/schema";
import { handle, jsonBody, type IdParams } from "@/lib/api/v1";

// GET /api/v1/rooms/:id/contributions -> [Contribution], oldest first
export const GET = handle<IdParams>(async (_req, { params }) => {
  const { id } = await params;
  return NextResponse.json(await listContributions(id));
});

// POST /api/v1/rooms/:id/contributions NewContribution -> Contribution (201)
// Always starts as "proposed". Without evidence, a fact is stored as a
// hypothesis and confidence is capped at exploratory.
export const POST = handle<IdParams>(async (req, { params }) => {
  const { id } = await params;
  const body = await jsonBody(req, newContributionSchema);
  return NextResponse.json(await createContribution(id, body), { status: 201 });
});
