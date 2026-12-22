import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { app } from '@/app';
import { db } from '@/db';
import { fcmTokens, session, user } from '@/db/schema';
import { auth } from '@/modules/auth';

async function clearDatabase(): Promise<void> {
  await db.delete(fcmTokens);
  await db.delete(session);
  await db.delete(user);
}

async function signUpAndGetCookies(email: string): Promise<string> {
  const res = await auth.handler(
    new Request('http://localhost/api/sign-up/email', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: 'password123', name: 'FCM Test' }),
    }),
  );
  return res.headers.getSetCookie().join('; ');
}

describe('FCM Tokens API', () => {
  beforeEach(clearDatabase);
  afterEach(clearDatabase);

  it('requires authentication', async () => {
    const res = await app.handle(
      new Request('http://localhost/api/fcm-tokens', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ token: 'tok_123', platform: 'android' }),
      }),
    );
    expect(res.status).toBe(401);
  });

  it('registers a device token', async () => {
    const cookies = await signUpAndGetCookies('fcm1@example.com');
    const res = await app.handle(
      new Request('http://localhost/api/fcm-tokens', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ token: 'tok_abc', platform: 'android' }),
      }),
    );
    expect(res.status).toBe(201);
    const body = (await res.json()) as { data: { token: string; platform: string } };
    expect(body.data.token).toBe('tok_abc');
    expect(body.data.platform).toBe('android');
  });

  it('moves a token when re-registered by another user', async () => {
    const cookiesA = await signUpAndGetCookies('fcm2a@example.com');
    const cookiesB = await signUpAndGetCookies('fcm2b@example.com');

    await app.handle(
      new Request('http://localhost/api/fcm-tokens', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookiesA },
        body: JSON.stringify({ token: 'tok_shared' }),
      }),
    );
    const res = await app.handle(
      new Request('http://localhost/api/fcm-tokens', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookiesB },
        body: JSON.stringify({ token: 'tok_shared' }),
      }),
    );
    expect(res.status).toBe(201);

    const rows = await db.select().from(fcmTokens);
    expect(rows.filter(r => r.token === 'tok_shared')).toHaveLength(1);
  });

  it('unregisters a device token', async () => {
    const cookies = await signUpAndGetCookies('fcm3@example.com');
    await app.handle(
      new Request('http://localhost/api/fcm-tokens', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ token: 'tok_del' }),
      }),
    );
    const res = await app.handle(
      new Request('http://localhost/api/fcm-tokens', {
        method: 'DELETE',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ token: 'tok_del' }),
      }),
    );
    expect(res.status).toBe(204);
    const rows = await db.select().from(fcmTokens);
    expect(rows.filter(r => r.token === 'tok_del')).toHaveLength(0);
  });
});
