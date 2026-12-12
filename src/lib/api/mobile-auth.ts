// Shared pieces of the iOS app's Google/Discord sign-in round trip:
//
//   1. The app opens GET /api/v1/auth/mobile/{provider}?state=<nonce> in
//      ASWebAuthenticationSession (a system browser sheet).
//   2. That route remembers the nonce in a short-lived httpOnly cookie and
//      starts Better Auth's normal social sign-in.
//   3. Better Auth finishes on the website and lands on
//      /api/v1/auth/mobile/callback?state=<nonce>, which checks the cookie
//      and hands the session token back to the app:
//        creatoros://auth-callback?token=<token>&state=<nonce>
//      or creatoros://auth-callback?error=<message>&state=<nonce>
//
// The cookie ties step 3 to step 2 in the same browser, so a link to the
// callback alone can never send a signed-in user's token anywhere.

export const MOBILE_PROVIDERS = ["google", "discord"] as const;
export type MobileProvider = (typeof MOBILE_PROVIDERS)[number];

export const MOBILE_STATE_COOKIE = "creatoros_mobile_oauth_state";
export const MOBILE_STATE_MAX_AGE_SECONDS = 10 * 60;
export const APP_CALLBACK = "creatoros://auth-callback";

export function isMobileProvider(value: string): value is MobileProvider {
  return (MOBILE_PROVIDERS as readonly string[]).includes(value);
}

/** A UUID from the app, or any similar opaque nonce. Nothing else. */
export function isValidState(value: string | null): value is string {
  return value !== null && /^[A-Za-z0-9_-]{16,128}$/.test(value);
}

export function appCallbackURL(
  params: { token: string } | { error: string },
  state: string,
): string {
  const query = new URLSearchParams({ ...params, state });
  return `${APP_CALLBACK}?${query.toString()}`;
}
