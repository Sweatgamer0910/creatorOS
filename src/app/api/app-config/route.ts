import { NextResponse } from "next/server";

// Remote config for the iOS app's bundled boot screen (see shell/index.html).
// The shell calls this before handing off to the live site, so it can show a
// native-feeling "update required" or "maintenance" screen without shipping a
// new build. Public and cookie-free by design (listed in PUBLIC_API_PATHS in
// src/proxy.ts); it must never return anything user-specific or secret.
//
// Controls, all optional env vars on the host:
// - IOS_MIN_APP_VERSION: lowest allowed app version, e.g. "1.0.0".
// - APP_MAINTENANCE_MODE: "true" shows the maintenance screen to every client.
// - APP_MAINTENANCE_MESSAGE: text for that screen.

export const dynamic = "force-dynamic";

// The shell loads from a capacitor:// origin, so this needs CORS to be
// readable. Safe because the response is the same for everyone.
const HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, OPTIONS",
  "Cache-Control": "no-store",
};

export function GET() {
  return NextResponse.json(
    {
      ios: { minVersion: process.env.IOS_MIN_APP_VERSION ?? "1.0.0" },
      maintenance: {
        active: process.env.APP_MAINTENANCE_MODE === "true",
        message: process.env.APP_MAINTENANCE_MESSAGE ?? "",
      },
    },
    { headers: HEADERS },
  );
}

export function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: HEADERS });
}
