import { NextResponse } from "next/server";
import { getSeriesList } from "@/lib/series/actions";
import { handle } from "@/lib/api/v1";

// GET /api/v1/series -> [Series], newest first
export const GET = handle(async () => NextResponse.json(await getSeriesList()));
