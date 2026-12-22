/**
 * Client-side rate limiting utilities.
 * Prevents API abuse from the frontend: throttles requests,
 * debounces rapid calls, and queues with max concurrency.
 */

type RequestFn<T> = () => Promise<T>;

interface RateLimiterOptions {
  /** Max requests per window */
  maxRequests: number;
  /** Window in milliseconds */
  windowMs: number;
}

/**
 * Token bucket rate limiter for API calls.
 * Queues excess requests instead of dropping them.
 */
export function createRateLimiter({
  maxRequests,
  windowMs,
}: RateLimiterOptions) {
  let tokens = maxRequests;
  let lastRefill = Date.now();
  const queue: Array<() => void> = [];

  function refill() {
    const now = Date.now();
    const elapsed = now - lastRefill;
    if (elapsed >= windowMs) {
      tokens = maxRequests;
      lastRefill = now;
      // Release queued requests
      while (tokens > 0 && queue.length > 0) {
        const next = queue.shift();
        tokens--;
        next?.();
      }
    }
  }

  return async function limit<T>(fn: RequestFn<T>): Promise<T> {
    refill();
    if (tokens > 0) {
      tokens--;
      return fn();
    }
    // Queue the request
    return new Promise<T>((resolve, reject) => {
      queue.push(() => {
        fn().then(resolve).catch(reject);
      });
      // Safety: process queue on next window
      setTimeout(refill, windowMs - (Date.now() - lastRefill) + 10);
    });
  };
}

/** Global API rate limiter: 90 req/min (under backend's 100 limit). */
export const apiLimiter = createRateLimiter({
  maxRequests: 90,
  windowMs: 60_000,
});

/**
 * Debounce — delays fn until `delay` ms after last call.
 * For search inputs, auto-save, etc.
 */
export function debounce<T extends (...args: unknown[]) => void>(
  fn: T,
  delay: number,
): (...args: Parameters<T>) => void {
  let timer: ReturnType<typeof setTimeout> | null = null;
  return (...args: Parameters<T>) => {
    if (timer) clearTimeout(timer);
    timer = setTimeout(() => fn(...args), delay);
  };
}

/**
 * Throttle — ensures fn runs at most once per `limit` ms.
 * For scroll handlers, rapid button taps, etc.
 */
export function throttle<T extends (...args: unknown[]) => void>(
  fn: T,
  limit: number,
): (...args: Parameters<T>) => void {
  let inThrottle = false;
  return (...args: Parameters<T>) => {
    if (inThrottle) return;
    inThrottle = true;
    fn(...args);
    setTimeout(() => (inThrottle = false), limit);
  };
}

/**
 * Prevent double-submit on forms.
 * Returns a wrapper that ignores calls while the previous is pending.
 */
export function singleFlight<T extends (...args: unknown[]) => Promise<unknown>>(
  fn: T,
): (...args: Parameters<T>) => Promise<unknown> | undefined {
  let pending = false;
  return async (...args: Parameters<T>) => {
    if (pending) return undefined;
    pending = true;
    try {
      return await fn(...args);
    } finally {
      pending = false;
    }
  };
}
