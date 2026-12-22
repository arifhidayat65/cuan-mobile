import { describe, expect, it } from 'bun:test';
import { Elysia } from 'elysia';
import { app } from '@/app';
import { D1RateLimitStore } from '@/middleware/d1-rate-limit-store';
import { createRateLimiter } from '@/middleware/rate-limiter';
import { auth } from '@/modules/auth';

const signInBody = JSON.stringify({
  email: 'ratelimit-nonexistent@example.com',
  password: 'wrong-password',
});

function authAttempt(ip: string) {
  return app.handle(
    new Request('http://localhost/auth/api/sign-in/email', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'cf-connecting-ip': ip,
      },
      body: signInBody,
    }),
  );
}

async function signUp(email: string): Promise<string[]> {
  const res = await auth.handler(
    new Request('http://localhost/api/sign-up/email', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        email,
        password: 'Password123!',
        name: 'Rate Limit Test',
      }),
    }),
  );
  expect(res.status).toBe(200);
  return res.headers.getSetCookie();
}

describe('Rate limiting (D1-backed)', () => {
  it('returns 429 with Indonesian error after 10 auth attempts per minute per IP', async () => {
    const ip = '10.99.0.1';

    // 10 attempts allowed (wrong password -> 401, but counted)
    for (let i = 0; i < 10; i++) {
      const res = await authAttempt(ip);
      expect(res.status).toBe(401);
      expect(res.headers.get('RateLimit-Limit')).toBe('10');
    }

    // 11th attempt is rate limited
    const limited = await authAttempt(ip);
    expect(limited.status).toBe(429);
    expect(limited.headers.get('Retry-After')).toBeDefined();
    expect(Number(limited.headers.get('Retry-After'))).toBeGreaterThan(0);
    expect(limited.headers.get('RateLimit-Remaining')).toBe('0');

    const body = (await limited.json()) as { error: string; code: string };
    expect(body.code).toBe('RATE_LIMIT_EXCEEDED');
    expect(body.error).toMatch(/^Terlalu banyak permintaan, coba lagi dalam \d+ detik$/);
  });

  it('keeps auth tier separate from the global api tier (auth stricter than global)', async () => {
    const ip = '10.99.0.2';

    for (let i = 0; i < 11; i++) {
      await authAttempt(ip);
    }
    const limited = await authAttempt(ip);
    expect(limited.status).toBe(429);

    // Same IP, but /api/* tier still has budget left (100/min, not 10/min)
    const apiRes = await app.handle(
      new Request('http://localhost/api/transactions', {
        headers: { 'cf-connecting-ip': ip },
      }),
    );
    expect(apiRes.status).not.toBe(429);
  });

  it('isolates auth limits by client IP', async () => {
    const ipA = '10.99.0.3';
    const ipB = '10.99.0.4';

    for (let i = 0; i < 11; i++) {
      await authAttempt(ipA);
    }
    expect((await authAttempt(ipA)).status).toBe(429);

    // Different IP is unaffected
    const resB = await authAttempt(ipB);
    expect(resB.status).toBe(401);
  });

  it('resets the window after it expires', async () => {
    const store = new D1RateLimitStore();
    const testApp = new Elysia()
      .use(
        createRateLimiter({
          api: { max: 1, windowMs: 200 },
          store,
        }),
      )
      .get('/api/ping', () => ({ ok: true }));

    const ip = '10.99.0.5';
    const req = () =>
      testApp.handle(
        new Request('http://localhost/api/ping', {
          headers: { 'cf-connecting-ip': ip },
        }),
      );

    expect((await req()).status).toBe(200);
    expect((await req()).status).toBe(429);

    await new Promise(r => setTimeout(r, 300));

    const after = await req();
    expect(after.status).toBe(200);
    expect(after.headers.get('RateLimit-Remaining')).toBe('0');
  });

  it('skips rate limiting for root and health paths', async () => {
    const ip = '10.99.0.6';
    for (let i = 0; i < 11; i++) {
      await authAttempt(ip);
    }
    expect((await authAttempt(ip)).status).toBe(429);

    const root = await app.handle(
      new Request('http://localhost/', {
        headers: { 'cf-connecting-ip': ip },
      }),
    );
    expect(root.status).toBe(200);
    expect(root.headers.get('RateLimit-Limit')).toBeNull();
  });
});

describe('D1RateLimitStore', () => {
  it('counts within a window and resets when the window expires', async () => {
    const store = new D1RateLimitStore();

    const r1 = await store.increment('unit:test:1', 60_000);
    expect(r1.count).toBe(1);
    const r2 = await store.increment('unit:test:1', 60_000);
    expect(r2.count).toBe(2);
    expect(r2.resetAt).toBe(r1.resetAt);

    // Tiny window: expires after a short wait
    const w1 = await store.increment('unit:test:2', 50);
    expect(w1.count).toBe(1);
    await new Promise(r => setTimeout(r, 120));
    const w2 = await store.increment('unit:test:2', 50);
    expect(w2.count).toBe(1);
  });

  it('shares counters across store instances (multi-isolate)', async () => {
    const a = new D1RateLimitStore();
    const b = new D1RateLimitStore();

    await a.increment('unit:shared:1', 60_000);
    const fromB = await b.increment('unit:shared:1', 60_000);
    expect(fromB.count).toBe(2);
  });
});

describe('Chat rate limit is per-user', () => {
  it('limits each authenticated user separately even from the same IP', async () => {
    const store = new D1RateLimitStore();
    const testApp = new Elysia()
      .use(
        createRateLimiter({
          chat: { max: 2, windowMs: 60_000 },
          store,
        }),
      )
      .post('/api/chat', () => ({ ok: true }));

    const ip = '10.99.0.7';
    const cookiesA = await signUp(`rl-a-${Date.now()}@example.com`);
    const cookiesB = await signUp(`rl-b-${Date.now()}@example.com`);

    const chatAs = (cookies: string[]) =>
      testApp.handle(
        new Request('http://localhost/api/chat', {
          method: 'POST',
          headers: {
            'cf-connecting-ip': ip,
            Cookie: cookies.join('; '),
          },
        }),
      );

    // User A exhausts their own budget
    expect((await chatAs(cookiesA)).status).toBe(200);
    expect((await chatAs(cookiesA)).status).toBe(200);
    const limitedA = await chatAs(cookiesA);
    expect(limitedA.status).toBe(429);

    // User B on the same IP still has full budget (per-user, not per-IP)
    expect((await chatAs(cookiesB)).status).toBe(200);

    // Unauthenticated requests fall back to IP-based key
    const anon = () =>
      testApp.handle(
        new Request('http://localhost/api/chat', {
          method: 'POST',
          headers: { 'cf-connecting-ip': ip },
        }),
      );
    expect((await anon()).status).toBe(200);
    expect((await anon()).status).toBe(200);
    expect((await anon()).status).toBe(429);
  });
});
