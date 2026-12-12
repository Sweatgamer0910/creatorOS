import { headers } from "next/headers";
import { NextRequest, NextResponse } from "next/server";
import { auth } from "@/lib/auth";
import {
  appCallbackURL,
  isValidState,
  MOBILE_STATE_COOKIE,
} from "@/lib/api/mobile-auth";

// GET /api/v1/auth/mobile/callback?state=<nonce>[&failed=1]
// Where Better Auth lands after the provider. Sends the session token back
// to the iOS app, but only when this browser started the flow with the
// same nonce (the cookie set by /api/v1/auth/mobile/{provider}).
export async function GET(req: NextRequest) {
  const state = req.nextUrl.searchParams.get("state");
  const remembered = req.cookies.get(MOBILE_STATE_COOKIE)?.value ?? null;
  if (!isValidState(state) || remembered !== state) {
    return NextResponse.json(
      { error: "This sign-in link has expired. Start again in the app." },
      { status: 400 },
    );
  }

  const finish = (location: string) => {
    const res = new NextResponse(null, { status: 302, headers: { location } });
    res.cookies.set(MOBILE_STATE_COOKIE, "", {
      path: "/api/v1/auth/mobile",
      maxAge: 0,
    });
    return res;
  };

  if (req.nextUrl.searchParams.has("failed")) {
    const reason = req.nextUrl.searchParams.get("error");
    return finish(
      appCallbackURL(
        {
          error:
            reason === "email_doesn't_match" || reason === "account_not_linked"
              ? "That account is linked to a different sign-in. Use the one you signed up with."
              : "Sign-in didn't finish. Try again.",
        },
        state,
      ),
    );
  }

  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) {
    return finish(
      appCallbackURL({ error: "Sign-in didn't finish. Try again." }, state),
    );
  }
  return finish(appCallbackURL({ token: session.session.token }, state));
}
