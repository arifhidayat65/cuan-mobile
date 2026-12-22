import { integer, sqliteTable, text } from 'drizzle-orm/sqlite-core';

/**
 * Fixed-window rate limit counters. Infra table (not domain data) backing
 * the D1 rate limit store so limits hold across Cloudflare Workers isolates.
 */
export const rateLimits = sqliteTable('rate_limits', {
  /** `<identity>:<tier>`, e.g. `127.0.0.1:auth`, `<userId>:chat` */
  key: text('key').primaryKey(),
  count: integer('count').notNull().default(1),
  /** Epoch ms of the current window start */
  windowStart: integer('window_start').notNull(),
});

export type RateLimitRow = typeof rateLimits.$inferSelect;
export type NewRateLimitRow = typeof rateLimits.$inferInsert;
