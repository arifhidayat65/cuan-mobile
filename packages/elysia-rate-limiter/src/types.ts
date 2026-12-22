export type RateLimitTierConfig = {
  max: number;
  windowMs: number;
};

export type RateLimitRecord = {
  count: number;
  resetAt: number;
};

export type RateLimitStore = {
  increment(key: string, windowMs: number): RateLimitRecord;
  cleanup?(now?: number): void;
  reset?(): void;
  size?: number;
};

/**
 * Async-capable store for stateless runtimes (e.g. Cloudflare Workers with
 * multiple isolates), where an in-memory Map is not shared. Typically backed
 * by D1/KV with a single upsert per increment.
 */
export type AsyncRateLimitStore = {
  increment(key: string, windowMs: number): Promise<RateLimitRecord>;
  cleanup?(now?: number): void | Promise<void>;
  reset?(): void | Promise<void>;
  size?: number;
};

export type RateLimiterOptions<Tiers extends string = string> = {
  limits?: Partial<Record<Tiers, RateLimitTierConfig>>;
  defaultLimit?: RateLimitTierConfig;
  resolveTier?: (request: Request) => Tiers | null;
  keyGenerator?: (request: Request, tier: Tiers) => string | Promise<string>;
  skip?: (request: Request) => boolean;
  store?: RateLimitStore | AsyncRateLimitStore;
  maxEntries?: number;
  cleanupInterval?: number;
  customErrorMessage?: (tier: Tiers, retryAfter: number) => string;
  /** Overrides the `error` field of the 429 JSON body (default: 'Too Many Requests'). */
  customErrorTitle?: (tier: Tiers, retryAfter: number) => string;
  isAllowedOrigin?: (origin: string) => boolean;
};
