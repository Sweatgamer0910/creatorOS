import { NextRequest, NextResponse } from "next/server";
import { ZodError, type ZodType } from "zod";
import { ForeignLinkError } from "@/lib/workspace-access";

// Shared plumbing for /api/v1/*, the JSON API the native iOS app uses.
//
// Auth: better-auth's bearer plugin turns `Authorization: Bearer <token>`
// into a normal session, so these routes call the SAME server-action
// functions the website uses (src/lib/*/actions.ts). Every ownership check,
// workspace scope and input whitelist lives in one place and applies to
// both clients. Nothing here may query Prisma directly around them.
//
// CSRF: browsers also send the session cookie here. Mutations require a
// JSON body (`Content-Type: application/json`), which a cross-site form
// can't send without a CORS preflight, and this API sends no CORS headers.

export class ApiError extends Error {
  constructor(
    public status: number,
    message: string,
  ) {
    super(message);
  }
}

function toResponse(err: unknown) {
  if (err instanceof ApiError) {
    return NextResponse.json({ error: err.message }, { status: err.status });
  }
  if (err instanceof ZodError) {
    return NextResponse.json(
      { error: "Invalid request", issues: err.issues.map((i) => i.message) },
      { status: 400 },
    );
  }
  if (err instanceof ForeignLinkError) {
    return NextResponse.json({ error: "Not found" }, { status: 404 });
  }
  if (err instanceof Error) {
    if (err.message === "Not authenticated") {
      return NextResponse.json({ error: "Not authenticated" }, { status: 401 });
    }
    if (err.message === "Not found" || err.message === "Invalid status") {
      return NextResponse.json({ error: err.message }, { status: 404 });
    }
  }
  console.error("[api/v1] unhandled error:", err);
  return NextResponse.json({ error: "Server error" }, { status: 500 });
}

/** Wraps a handler so thrown errors become consistent JSON responses. */
export function handle<C>(fn: (req: NextRequest, ctx: C) => Promise<unknown>) {
  return async (req: NextRequest, ctx: C) => {
    try {
      const result = await fn(req, ctx);
      if (result instanceof Response) return result;
      if (result === undefined) return new NextResponse(null, { status: 204 });
      return NextResponse.json(result);
    } catch (err) {
      return toResponse(err);
    }
  };
}

/** Parses and validates a JSON body; rejects anything that isn't JSON. */
export async function jsonBody<T>(
  req: NextRequest,
  schema: ZodType<T>,
): Promise<T> {
  const type = req.headers.get("content-type") ?? "";
  if (!type.toLowerCase().startsWith("application/json")) {
    throw new ApiError(415, "Content-Type must be application/json");
  }
  let raw: unknown;
  try {
    raw = await req.json();
  } catch {
    throw new ApiError(400, "Body is not valid JSON");
  }
  return schema.parse(raw);
}

export type IdParams = { params: Promise<{ id: string }> };
