import { redis } from "@/lib/redis";

// INCR, and set the TTL only when the key was just created, in one atomic
// step. better-auth requires the TTL to apply on creation only (later
// increments must not extend the window), and doing INCR + EXPIRE as two
// separate calls would let a crash between them leave a counter that never
// expires, locking that IP/route out for good.
const INCREMENT_WITH_TTL = `
local value = redis.call("INCR", KEYS[1])
if value == 1 then
  redis.call("EXPIRE", KEYS[1], ARGV[1])
end
return value
`;

// better-auth's `secondaryStorage` option (used here for rate-limit
// counters) is structurally typed, so this doesn't need to import a type
// from a deep better-auth subpath that may move between versions. Backed by
// the same Upstash Redis instance already used elsewhere in the app, rather
// than better-auth's default in-memory storage, which wouldn't survive a
// server restart or work across more than one instance.
//
// better-auth 1.7 added `getAndDelete` and `increment` to the interface so
// rate limiting is enforced in one distributed-safe operation instead of a
// racy read-then-write.
export const authSecondaryStorage = {
  async get(key: string) {
    return redis.get(key);
  },
  async getAndDelete(key: string) {
    return redis.getdel(key);
  },
  async increment(key: string, ttl: number) {
    const value = await redis.eval<[number], number>(
      INCREMENT_WITH_TTL,
      [key],
      [ttl],
    );
    return Number(value);
  },
  async set(key: string, value: string, ttl?: number) {
    if (ttl) {
      await redis.set(key, value, { ex: ttl });
    } else {
      await redis.set(key, value);
    }
  },
  async delete(key: string) {
    await redis.del(key);
  },
};
