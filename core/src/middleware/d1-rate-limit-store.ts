import type { AsyncRateLimitStore, RateLimitRecord } from '@cuan/elysia-rate-limiter';
import { sql } from 'drizzle-orm';
import { db } from '@/db';
import { rateLimits } from './rate-limit.schema';

/**
 * D1-backed fixed-window rate limit store.
 *
 * Cloudflare Workers are stateless with many isolates, so an in-memory
 * counter is only correct per-isolate. This store does a single D1 upsert
 * per increment, keeping limits correct globally.
 */
export class D1RateLimitStore implements AsyncRateLimitStore {
  async increment(key: string, windowMs: number): Promise<RateLimitRecord> {
    const now = Date.now();
    const cutoff = now - windowMs;

    const [row] = await db
      .insert(rateLimits)
      .values({ key, count: 1, windowStart: now })
      .onConflictDoUpdate({
        target: rateLimits.key,
        set: {
          count: sql`CASE WHEN ${rateLimits.windowStart} > ${cutoff} THEN ${rateLimits.count} + 1 ELSE 1 END`,
          windowStart: sql`CASE WHEN ${rateLimits.windowStart} > ${cutoff} THEN ${rateLimits.windowStart} ELSE ${now} END`,
        },
      })
      .returning({
        count: rateLimits.count,
        windowStart: rateLimits.windowStart,
      });

    if (!row) {
      throw new Error('rate_limits upsert returned no row');
    }

    return { count: row.count, resetAt: row.windowStart + windowMs };
  }

  /** Best-effort cleanup of long-expired windows (safe to run on a cron). */
  async cleanup(now: number = Date.now()): Promise<void> {
    await db.delete(rateLimits).where(sql`${rateLimits.windowStart} < ${now - 24 * 3_600_000}`);
  }

  async reset(): Promise<void> {
    await db.delete(rateLimits);
  }
}
