import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { app } from '@/app';
import { db } from '@/db';
import { savingsGoals, session, user } from '@/db/schema';
import { auth } from '@/modules/auth';

async function clearDatabase(): Promise<void> {
  await db.delete(savingsGoals);
  await db.delete(session);
  await db.delete(user);
}

async function signUpAndGetCookies(email: string): Promise<string> {
  const res = await auth.handler(
    new Request('http://localhost/api/sign-up/email', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: 'password123', name: 'Savings Test' }),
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

describe('Savings Goals API', () => {
  beforeEach(clearDatabase);
  afterEach(clearDatabase);

  it('creates a savings goal', async () => {
    const cookies = await signUpAndGetCookies('sg1@example.com');
    const res = await api(cookies, '/api/savings-goals', {
      method: 'POST',
      body: JSON.stringify({
        name: 'DP Motor',
        targetAmount: '5000000',
        icon: 'bike',
        color: '#5EEAD4',
      }),
    });
    expect(res.status).toBe(201);
    const body = (await res.json()) as {
      data: {
        name: string;
        targetAmount: string;
        currentAmount: string;
        progress: number;
        remaining: string;
      };
    };
    expect(body.data.name).toBe('DP Motor');
    expect(body.data.targetAmount).toBe('5000000');
    expect(body.data.currentAmount).toBe('0');
    expect(body.data.progress).toBe(0);
    expect(body.data.remaining).toBe('5000000');
  });

  it('rejects invalid targetAmount', async () => {
    const cookies = await signUpAndGetCookies('sg2@example.com');
    const res = await api(cookies, '/api/savings-goals', {
      method: 'POST',
      body: JSON.stringify({ name: 'X', targetAmount: '-100' }),
    });
    expect(res.status).toBe(400);
  });

  it('adds funds and auto-completes when target reached', async () => {
    const cookies = await signUpAndGetCookies('sg3@example.com');
    const created = await api(cookies, '/api/savings-goals', {
      method: 'POST',
      body: JSON.stringify({ name: 'Tabungan', targetAmount: '1000000' }),
    });
    const { data } = (await created.json()) as { data: { id: string } };

    const r1 = await api(cookies, `/api/savings-goals/${data.id}/add-funds`, {
      method: 'POST',
      body: JSON.stringify({ amount: '400000' }),
    });
    expect(r1.status).toBe(200);
    const b1 = (await r1.json()) as {
      data: { currentAmount: string; progress: number; isCompleted: boolean };
    };
    expect(b1.data.currentAmount).toBe('400000');
    expect(b1.data.progress).toBe(40);
    expect(b1.data.isCompleted).toBe(false);

    const r2 = await api(cookies, `/api/savings-goals/${data.id}/add-funds`, {
      method: 'POST',
      body: JSON.stringify({ amount: '600000' }),
    });
    const b2 = (await r2.json()) as {
      data: { currentAmount: string; progress: number; isCompleted: boolean; remaining: string };
    };
    expect(b2.data.currentAmount).toBe('1000000');
    expect(b2.data.progress).toBe(100);
    expect(b2.data.isCompleted).toBe(true);
    expect(b2.data.remaining).toBe('0');
  });

  it('adds funds with decimal precision', async () => {
    const cookies = await signUpAndGetCookies('sg4@example.com');
    const created = await api(cookies, '/api/savings-goals', {
      method: 'POST',
      body: JSON.stringify({ name: 'Decimal', targetAmount: '1000.50' }),
    });
    const { data } = (await created.json()) as { data: { id: string } };
    await api(cookies, `/api/savings-goals/${data.id}/add-funds`, {
      method: 'POST',
      body: JSON.stringify({ amount: '100.25' }),
    });
    const r = await api(cookies, `/api/savings-goals/${data.id}`);
    const b = (await r.json()) as { data: { currentAmount: string; remaining: string } };
    expect(b.data.currentAmount).toBe('100.25');
    expect(b.data.remaining).toBe('900.25');
  });

  it('lists, updates and deletes goals', async () => {
    const cookies = await signUpAndGetCookies('sg5@example.com');
    const created = await api(cookies, '/api/savings-goals', {
      method: 'POST',
      body: JSON.stringify({ name: 'Lama', targetAmount: '2000' }),
    });
    const { data } = (await created.json()) as { data: { id: string } };

    const list = await api(cookies, '/api/savings-goals');
    expect(list.status).toBe(200);
    const listBody = (await list.json()) as { data: unknown[] };
    expect(listBody.data.length).toBe(1);

    const upd = await api(cookies, `/api/savings-goals/${data.id}`, {
      method: 'PATCH',
      body: JSON.stringify({ name: 'Baru' }),
    });
    expect(upd.status).toBe(200);
    const updBody = (await upd.json()) as { data: { name: string } };
    expect(updBody.data.name).toBe('Baru');

    const del = await api(cookies, `/api/savings-goals/${data.id}`, { method: 'DELETE' });
    expect(del.status).toBe(204);

    const gone = await api(cookies, `/api/savings-goals/${data.id}`);
    expect(gone.status).toBe(404);
  });

  it('returns 401 without auth', async () => {
    const res = await api('', '/api/savings-goals');
    expect(res.status).toBe(401);
  });

  it('returns 404 for unknown goal', async () => {
    const cookies = await signUpAndGetCookies('sg6@example.com');
    const res = await api(cookies, '/api/savings-goals/nope/add-funds', {
      method: 'POST',
      body: JSON.stringify({ amount: '100' }),
    });
    expect(res.status).toBe(404);
  });
});
