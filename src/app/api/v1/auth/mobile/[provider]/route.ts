import { headers } from "next/headers";
import { NextRequest, NextResponse } from "next/server";
import { auth } from "@/lib/auth";
import {
  isMobileProvider,
  isValidState,
  MOBILE_STATE_COOKIE,
  MOBILE_STATE_MAX_AGE_SECONDS,
} from "@/lib/api/mobile-auth";

type Params = { params: Promise<{ provider: string }> };

// GET /api/v1/auth/mobile/{google|discord}?state=<nonce>
// Opened by the iOS app in ASWebAuthenticationSession. See
// src/lib/api/mobile-auth.ts for the whole round trip.
export async function GET(req: NextRequest, { params }: Params) {
  const { provider } = await params;
  const state = req.nextUrl.searchParams.get("state");
  if (!isMobileProvider(provider) || !isValidState(state)) {
    return NextResponse.json(
      { error: "Invalid sign-in request" },
      { status: 400 },
    );
  }

  const callback = `/api/v1/auth/mobile/callback?state=${encodeURIComponent(state)}`;
  const started = await auth.api.signInSocial({
    body: {
      provider,
      callbackURL: callback,
      errorCallbackURL: `${callback}&failed=1`,
      disableRedirect: true,
    },
    headers: await headers(),
    asResponse: true,
  });
  const { url } = (await started.json()) as { url?: string };
  if (!started.ok || !url) {
    return NextResponse.json(
      { error: "Couldn't start sign-in" },
      { status: 502 },
    );
  }

  const res = NextResponse.redirect(url);
  // Better Auth's own OAuth state cookies, so its callback can verify them.
  for (const cookie of started.headers.getSetCookie()) {
    res.headers.append("set-cookie", cookie);
  }
  res.cookies.set(MOBILE_STATE_COOKIE, state, {
    httpOnly: true,
    secure: process.env.NODE_ENV === "production",
    sameSite: "lax",
    path: "/api/v1/auth/mobile",
    maxAge: MOBILE_STATE_MAX_AGE_SECONDS,
  });
  return res;
}
