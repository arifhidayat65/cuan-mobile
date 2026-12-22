import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { app } from '@/app';
import { db } from '@/db';
import { debts, session, user } from '@/db/schema';
import { auth } from '@/modules/auth';

async function clearDatabase(): Promise<void> {
  await db.delete(debts);
  await db.delete(session);
  await db.delete(user);
}

async function signUpAndGetCookies(email: string): Promise<string> {
  const res = await auth.handler(
    new Request('http://localhost/api/sign-up/email', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: 'password123', name: 'Debt Test' }),
    }),
  );
  return res.headers.getSetCookie().join('; ');
}

function api(cookies: string, path: string, init?: RequestInit) {
  return app.handle(
    new Request(`http://localhost${path}`, {
      ...init,
      headers: { 'Content-Type': 'application/json', Cookie: cookies, ...(init?.headers ?? {}) },
    }),
  );
}

describe('Debts API', () => {
  beforeEach(clearDatabase);
  afterEach(clearDatabase);

  it('creates a hutang record', async () => {
    const cookies = await signUpAndGetCookies('db1@example.com');
    const res = await api(cookies, '/api/debts', {
      method: 'POST',
      body: JSON.stringify({
        type: 'hutang',
        personName: 'Budi',
        amount: '500000',
        description: 'Pinjam buat modal',
        dueDate: '2026-12-31T00:00:00.000Z',
      }),
    });
    expect(res.status).toBe(201);
    const body = (await res.json()) as {
      data: {
        type: string;
        personName: string;
        paidAmount: string;
        remaining: string;
        progress: number;
        isSettled: boolean;
      };
    };
    expect(body.data.type).toBe('hutang');
    expect(body.data.personName).toBe('Budi');
    expect(body.data.paidAmount).toBe('0');
    expect(body.data.remaining).toBe('500000');
    expect(body.data.progress).toBe(0);
    expect(body.data.isSettled).toBe(false);
  });

  it('creates a piutang record', async () => {
    const cookies = await signUpAndGetCookies('db2@example.com');
    const res = await api(cookies, '/api/debts', {
      method: 'POST',
      body: JSON.stringify({ type: 'piutang', personName: 'Ani', amount: '250000' }),
    });
    expect(res.status).toBe(201);
    const body = (await res.json()) as { data: { type: string } };
    expect(body.data.type).toBe('piutang');
  });

  it('rejects invalid type and amount', async () => {
    const cookies = await signUpAndGetCookies('db3@example.com');
    // Invalid enum value is rejected at DTO validation (422)
    const badType = await api(cookies, '/api/debts', {
      method: 'POST',
      body: JSON.stringify({ type: 'ngutang', personName: 'X', amount: '100' }),
    });
    expect([400, 422]).toContain(badType.status);
    // Zero amount passes DTO but fails business validation (400)
    const badAmount = await api(cookies, '/api/debts', {
      method: 'POST',
      body: JSON.stringify({ type: 'hutang', personName: 'X', amount: '0' }),
    });
    expect(badAmount.status).toBe(400);
  });

  it('records payments and auto-settles when paid off', async () => {
    const cookies = await signUpAndGetCookies('db4@example.com');
    const created = await api(cookies, '/api/debts', {
      method: 'POST',
      body: JSON.stringify({ type: 'hutang', personName: 'Cici', amount: '1000000' }),
    });
    const { data } = (await created.json()) as { data: { id: string } };

    const p1 = await api(cookies, `/api/debts/${data.id}/pay`, {
      method: 'POST',
      body: JSON.stringify({ amount: '300000' }),
    });
    expect(p1.status).toBe(200);
    const b1 = (await p1.json()) as {
      data: { paidAmount: string; remaining: string; progress: number; isSettled: boolean };
    };
    expect(b1.data.paidAmount).toBe('300000');
    expect(b1.data.remaining).toBe('700000');
    expect(b1.data.progress).toBe(30);
    expect(b1.data.isSettled).toBe(false);

    const p2 = await api(cookies, `/api/debts/${data.id}/pay`, {
      method: 'POST',
      body: JSON.stringify({ amount: '700000' }),
    });
    const b2 = (await p2.json()) as {
      data: { isSettled: boolean; remaining: string; progress: number };
    };
    expect(b2.data.isSettled).toBe(true);
    expect(b2.data.remaining).toBe('0');
    expect(b2.data.progress).toBe(100);
  });

  it('filters list by type', async () => {
    const cookies = await signUpAndGetCookies('db5@example.com');
    await api(cookies, '/api/debts', {
      method: 'POST',
      body: JSON.stringify({ type: 'hutang', personName: 'A', amount: '100' }),
    });
    await api(cookies, '/api/debts', {
      method: 'POST',
      body: JSON.stringify({ type: 'piutang', personName: 'B', amount: '200' }),
    });

    const all = (await (await api(cookies, '/api/debts')).json()) as { data: unknown[] };
    expect(all.data.length).toBe(2);

    const hutang = (await (await api(cookies, '/api/debts?type=hutang')).json()) as {
      data: Array<{ type: string }>;
    };
    expect(hutang.data.length).toBe(1);
    expect(hutang.data[0].type).toBe('hutang');
  });

  it('updates and deletes a debt', async () => {
    const cookies = await signUpAndGetCookies('db6@example.com');
    const created = await api(cookies, '/api/debts', {
      method: 'POST',
      body: JSON.stringify({ type: 'hutang', personName: 'Lama', amount: '1000' }),
    });
    const { data } = (await created.json()) as { data: { id: string } };

    const upd = await api(cookies, `/api/debts/${data.id}`, {
      method: 'PATCH',
      body: JSON.stringify({ personName: 'Baru' }),
    });
    expect(upd.status).toBe(200);
    const updBody = (await upd.json()) as { data: { personName: string } };
    expect(updBody.data.personName).toBe('Baru');

    const del = await api(cookies, `/api/debts/${data.id}`, { method: 'DELETE' });
    expect(del.status).toBe(204);
  });

  it('returns 401 without auth', async () => {
    const res = await api('', '/api/debts');
    expect(res.status).toBe(401);
  });
});
