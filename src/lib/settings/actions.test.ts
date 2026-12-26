// Disconnecting YouTube and deleting the account: Google gets the real
// (decrypted) token to revoke, and the stored YouTube data goes with it.

import { beforeEach, describe, expect, it, vi } from "vitest";
import { setTokenUtil } from "better-auth/oauth2";

const ctx = vi.hoisted(() => ({
  options: { account: { encryptOAuthTokens: true } },
  secretConfig: "test-secret-that-is-long-enough-to-use",
}));
vi.mock("@/lib/auth", () => ({
  auth: {
    $context: Promise.resolve(ctx),
    api: {
      getSession: vi.fn(async () => ({
        user: { id: "u1", email: "Me@Example.com" },
      })),
    },
  },
}));
const send = vi.hoisted(() => vi.fn());
vi.mock("@/lib/inngest", () => ({ inngest: { send } }));
vi.mock("next/headers", () => ({ headers: vi.fn(async () => new Headers()) }));
vi.mock("next/cache", () => ({ revalidatePath: vi.fn() }));

const p = vi.hoisted(() => ({
  account: { findFirst: vi.fn(), delete: vi.fn() },
  channel: { deleteMany: vi.fn() },
  publishedVideo: { deleteMany: vi.fn() },
  user: { delete: vi.fn() },
  waitlistEntry: { deleteMany: vi.fn() },
  channelCheckLead: { deleteMany: vi.fn() },
  $transaction: vi.fn(async (ops: Promise<unknown>[]) => Promise.all(ops)),
}));
vi.mock("@/lib/prisma", () => ({ prisma: p }));

const fetchMock = vi.fn();
vi.stubGlobal("fetch", fetchMock);

const { disconnectYouTube, deleteAccount } = await import("./actions");

async function encrypted(token: string) {
  return setTokenUtil(token, ctx as never);
}

beforeEach(async () => {
  vi.clearAllMocks();
  fetchMock.mockResolvedValue(new Response(null, { status: 200 }));
  p.account.findFirst.mockResolvedValue({
    id: "acc1",
    accessToken: await encrypted("access-1"),
    refreshToken: await encrypted("refresh/1"),
  });
});

describe("disconnectYouTube", () => {
  it("revokes the decrypted refresh token at Google", async () => {
    await disconnectYouTube();
    expect(fetchMock).toHaveBeenCalledWith(
      "https://oauth2.googleapis.com/revoke",
      expect.objectContaining({ body: "token=refresh%2F1" }),
    );
  });

  it("falls back to the access token when there is no refresh token", async () => {
    p.account.findFirst.mockResolvedValue({
      id: "acc1",
      accessToken: await encrypted("access-1"),
      refreshToken: null,
    });
    await disconnectYouTube();
    expect(fetchMock.mock.calls[0][1].body).toBe("token=access-1");
  });

  it("deletes this user's stored YouTube data along with the link", async () => {
    await disconnectYouTube();
    const where = { workspace: { ownerId: "u1" } };
    expect(p.account.delete).toHaveBeenCalledWith({ where: { id: "acc1" } });
    expect(p.channel.deleteMany).toHaveBeenCalledWith({ where });
    expect(p.publishedVideo.deleteMany).toHaveBeenCalledWith({ where });
  });

  it("still disconnects when Google can't be reached", async () => {
    const log = vi.spyOn(console, "error").mockImplementation(() => {});
    fetchMock.mockRejectedValue(new Error("offline"));
    await disconnectYouTube();
    expect(p.account.delete).toHaveBeenCalled();
    log.mockRestore();
  });
});

describe("deleteAccount", () => {
  it("revokes the decrypted token, then deletes the user", async () => {
    await deleteAccount();
    expect(fetchMock.mock.calls[0][1].body).toBe("token=refresh%2F1");
    expect(p.user.delete).toHaveBeenCalledWith({ where: { id: "u1" } });
  });
  it("removes the address from both signup tables and the email list", async () => {
    await deleteAccount();
    const where = { email: "me@example.com" };
    expect(p.waitlistEntry.deleteMany).toHaveBeenCalledWith({ where });
    expect(p.channelCheckLead.deleteMany).toHaveBeenCalledWith({ where });
    expect(send).toHaveBeenCalledWith({
      name: "app/user.deleted",
      data: { email: "me@example.com" },
    });
  });

  it("still succeeds when the email list job can't be queued", async () => {
    const log = vi.spyOn(console, "error").mockImplementation(() => {});
    send.mockRejectedValueOnce(new Error("offline"));
    await expect(deleteAccount()).resolves.toBeUndefined();
    log.mockRestore();
  });
});
