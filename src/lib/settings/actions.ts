"use server";

import { prisma } from "@/lib/prisma";
import { auth } from "@/lib/auth";
import { decryptOAuthToken } from "better-auth/oauth2";
import { inngest } from "@/lib/inngest";
import { headers } from "next/headers";
import { revalidatePath } from "next/cache";

async function getSession() {
  const session = await auth.api.getSession({ headers: await headers() });
  if (!session) throw new Error("Not authenticated");
  return session;
}

// Best-effort — tells Google to actually invalidate the grant, not just
// forget our local copy of it. A failure here (expired token, network
// blip) shouldn't block the user from disconnecting/deleting locally.
//
// Tokens are encrypted at rest (encryptOAuthTokens in src/lib/auth.ts), so
// they have to be decrypted before Google can recognize them. The refresh
// token is preferred: access tokens expire after about an hour, and
// revoking the refresh token ends the whole grant.
async function revokeGoogleGrant(account: {
  accessToken: string | null;
  refreshToken: string | null;
}) {
  const stored = account.refreshToken ?? account.accessToken;
  if (!stored) return;
  try {
    // Better Auth types $context by this app's exact options, which its own
    // helper's wider AuthContext parameter rejects; it's the same object.
    const context = (await auth.$context) as unknown as Parameters<
      typeof decryptOAuthToken
    >[1];
    const token = await decryptOAuthToken(stored, context);
    // Token goes in the POST body, not the URL: Sentry's HTTP
    // instrumentation (sentry.server.config.ts) records outgoing
    // request URLs as breadcrumb/span data, and query strings also land
    // in reverse-proxy access logs — either would ship this access
    // token to a third party or on-disk log in plaintext. The body isn't
    // captured that way. 2026-07-30 security pass.
    const response = await fetch("https://oauth2.googleapis.com/revoke", {
      method: "POST",
      headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: `token=${encodeURIComponent(token)}`,
    });
    if (!response.ok) {
      console.error(
        `[settings] Google refused the token revoke (${response.status}), continuing anyway`,
      );
    }
  } catch (e) {
    console.error(
      "[settings] Failed to revoke Google token (continuing anyway):",
      e,
    );
  }
}

export async function updateWorkspaceName(name: string) {
  const session = await getSession();
  const trimmed = name.trim();
  if (!trimmed) throw new Error("Workspace name can't be empty");

  await prisma.workspace.update({
    where: { ownerId: session.user.id },
    data: { name: trimmed },
  });
  revalidatePath("/settings");
}

// Deletes the Google-linked Account row — this is the only thing
// isYouTubeConnected() checks (src/lib/analytics/index.ts), so it's what
// actually disconnects the channel app-wide. Note: since Google is
// currently this app's only sign-in method, this also removes the user's
// way to log in with Google — Settings' UI says so plainly before calling
// this, and "Forgot password" still gets them back into the same account.
//
// Also deletes the YouTube data we stored for the channel. YouTube's
// Developer Policies require that within 7 days of a disconnect; doing it in
// the same transaction means there is no window to track. Snapshots and
// captures cascade from the channel and video rows.
export async function disconnectYouTube() {
  const session = await getSession();
  const account = await prisma.account.findFirst({
    where: { userId: session.user.id, providerId: "google" },
  });
  if (!account) return;

  await revokeGoogleGrant(account);
  const workspace = { ownerId: session.user.id };
  await prisma.$transaction([
    prisma.account.delete({ where: { id: account.id } }),
    prisma.channel.deleteMany({ where: { workspace } }),
    prisma.publishedVideo.deleteMany({ where: { workspace } }),
  ]);

  revalidatePath("/settings");
  revalidatePath("/dashboard");
  revalidatePath("/analytics");
  revalidatePath("/coach");
}

// Every child row (Workspace and everything under it, Session, Account)
// cascades from User per prisma/schema.prisma's onDelete: Cascade chain —
// one delete call removes the whole account. The caller is responsible
// for signing out and redirecting afterward.
//
// The waitlist and Channel Health rows aren't linked to the user, only to the
// same address, so they're deleted by email. Their email sequences stop once
// the row is gone. Resend is cleaned up by src/lib/inngest/accountDeleted.ts.
export async function deleteAccount() {
  const session = await getSession();

  const googleAccount = await prisma.account.findFirst({
    where: { userId: session.user.id, providerId: "google" },
  });
  if (googleAccount) await revokeGoogleGrant(googleAccount);

  // Both tables store the address lowercased.
  const email = session.user.email.toLowerCase();
  await prisma.$transaction([
    prisma.user.delete({ where: { id: session.user.id } }),
    prisma.waitlistEntry.deleteMany({ where: { email } }),
    prisma.channelCheckLead.deleteMany({ where: { email } }),
  ]);

  try {
    await inngest.send({ name: "app/user.deleted", data: { email } });
  } catch (err) {
    console.error(
      "[settings] Failed to queue email list removal for a deleted account:",
      err,
    );
  }
}
