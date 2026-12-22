import {
  type AsyncRateLimitStore,
  createRateLimiter as createGenericRateLimiter,
  getClientIp,
  MemoryRateLimitStore,
  type RateLimitRecord,
  type RateLimitStore,
  type RateLimitTierConfig,
} from '@cuan/elysia-rate-limiter';
import { isAllowedOrigin } from '@/lib/cors';
// @ts-expect-error - auth export resolves at runtime; web tsc path mapping limitation
import { auth } from '@/modules/auth';
import { D1RateLimitStore } from './d1-rate-limit-store';

export type RateLimitTier = 'auth' | 'chat' | 'api';

export type AppRateLimiterOptions = {
  auth?: RateLimitTierConfig;
  chat?: RateLimitTierConfig;
  api?: RateLimitTierConfig;
  skip?: (request: Request) => boolean;
  maxEntries?: number;
  cleanupInterval?: number;
  store?: RateLimitStore | AsyncRateLimitStore | MemoryRateLimitStore;
  isAllowedOrigin?: (origin: string) => boolean;
};

export const DEFAULT_RATE_LIMITS: Record<RateLimitTier, RateLimitTierConfig> = {
  auth: { max: 10, windowMs: 60_000 },
  chat: { max: 20, windowMs: 60_000 },
  api: { max: 100, windowMs: 60_000 },
};

export function resolveRateLimitTier(request: Request): RateLimitTier | null {
  if (request.method === 'OPTIONS') {
    return null;
  }

  const url = new URL(request.url);
  const pathname = url.pathname;

  // Skip system metadata and health routes
  if (pathname === '/' || pathname === '/health' || pathname === '/metrics') {
    return null;
  }

  // Auth tier: mutation endpoints (sign-in, sign-up, password reset, etc.)
  if (pathname.startsWith('/auth')) {
    if (
      request.method === 'POST' ||
      pathname.includes('sign-in') ||
      pathname.includes('sign-up') ||
      pathname.includes('reset-password')
    ) {
      return 'auth';
    }
    // Read-only session checks fall back to general api tier
    return 'api';
  }

  // AI tiers: expensive LLM endpoints (chat + receipt vision scanning)
  if (pathname.startsWith('/api/chat') || pathname.startsWith('/api/receipt-scan')) {
    return 'chat';
  }

  // General API tier
  if (pathname.startsWith('/api')) {
    return 'api';
  }

  return 'api';
}

/**
 * Rate limit key per tier:
 * - `ip:auth` — brute-force protection per client IP
 * - `userId:chat` — AI is expensive; limit per authenticated user (falls back
 *   to IP for unauthenticated requests)
 * - `ip:api` — general API budget per client IP
 */
export async function resolveRateLimitKey(request: Request, tier: RateLimitTier): Promise<string> {
  const ip = getClientIp(request);

  if (tier === 'chat') {
    try {
      const session = await auth.api.getSession({ headers: request.headers });
      if (session?.user?.id) {
        return `${session.user.id}:chat`;
      }
    } catch {
      // Fall through to IP-based key
    }
    return `${ip}:chat`;
  }

  if (tier === 'auth') {
    return `${ip}:auth`;
  }

  return `${ip}:api`;
}

const idRateLimitMessage = (_tier: RateLimitTier, retryAfter: number) =>
  `Terlalu banyak permintaan, coba lagi dalam ${retryAfter} detik`;

export function createRateLimiter(options?: AppRateLimiterOptions) {
  const limits: Record<RateLimitTier, RateLimitTierConfig> = {
    auth: options?.auth ?? DEFAULT_RATE_LIMITS.auth,
    chat: options?.chat ?? DEFAULT_RATE_LIMITS.chat,
    api: options?.api ?? DEFAULT_RATE_LIMITS.api,
  };

  return createGenericRateLimiter<RateLimitTier>({
    limits,
    defaultLimit: limits.api,
    resolveTier: resolveRateLimitTier,
    keyGenerator: resolveRateLimitKey,
    skip: options?.skip,
    store: options?.store,
    maxEntries: options?.maxEntries,
    cleanupInterval: options?.cleanupInterval,
    customErrorTitle: idRateLimitMessage,
    customErrorMessage: idRateLimitMessage,
    isAllowedOrigin: options?.isAllowedOrigin ?? isAllowedOrigin,
  });
}

/** In-memory store, kept for unit tests (see tests/setup.ts reset). */
export const rateLimitStore = new MemoryRateLimitStore();

/**
 * Production singleton: D1-backed so limits hold across Cloudflare Workers
 * isolates (an in-memory store would only be correct per-isolate).
 */
export const rateLimiter = createRateLimiter({ store: new D1RateLimitStore() });

export {
  type AsyncRateLimitStore,
  getClientIp,
  MemoryRateLimitStore,
  type RateLimitRecord,
  type RateLimitStore,
  type RateLimitTierConfig,
};
