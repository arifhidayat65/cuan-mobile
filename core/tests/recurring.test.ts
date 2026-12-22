import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { app } from '@/app';
import { db } from '@/db';
import { categories, recurringTransactions, session, transactions, user } from '@/db/schema';
import { auth } from '@/modules/auth';

async function clearDatabase(): Promise<void> {
  await db.delete(transactions);
  await db.delete(recurringTransactions);
  await db.delete(categories);
  await db.delete(session);
  await db.delete(user);

  const cats = [
    { name: 'food-beverage', label: 'Makanan & Minuman' },
    { name: 'salary', label: 'Gaji' },
  ];
  for (const c of cats) {
    await db.insert(categories).values(c);
  }
}

async function signUpAndGetCookies(email: string): Promise<string> {
  const res = await auth.handler(
    new Request('http://localhost/api/sign-up/email', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: 'password123', name: 'Recurring Test' }),
    }),
  );
  return res.headers.getSetCookie().join('; ');
}

async function getCategoryId(name: string): Promise<number> {
  const rows = await db.select().from(categories);
  const found = rows.find(c => c.name === name);
  if (!found) throw new Error(`category ${name} not found`);
  return found.id;
}

function postRecurring(cookies: string, payload: Record<string, unknown>) {
  return app.handle(
    new Request('http://localhost/api/recurring', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Cookie: cookies },
      body: JSON.stringify(payload),
    }),
  );
}

describe('Recurring Transactions API', () => {
  beforeEach(clearDatabase);
  afterEach(clearDatabase);

  it('creates a monthly recurring expense', async () => {
    const cookies = await signUpAndGetCookies('rec1@example.com');
    const categoryId = await getCategoryId('food-beverage');
    const res = await postRecurring(cookies, {
      type: 'expense',
      amount: '500000',
      categoryId,
      description: 'Langganan kopi',
      frequency: 'monthly',
      interval: 1,
      startDate: '2026-10-01T00:00:00.000Z',
    });
    expect(res.status).toBe(201);
    const body = (await res.json()) as {
      data: { amount: string; frequency: string; nextDue: string | null };
    };
    expect(body.data.amount).toBe('500000');
    expect(body.data.frequency).toBe('monthly');
    expect(body.data.nextDue).not.toBeNull();
  });

  it('rejects invalid amount and frequency', async () => {
    const cookies = await signUpAndGetCookies('rec2@example.com');
    const categoryId = await getCategoryId('food-beverage');
    const badAmount = await postRecurring(cookies, {
      type: 'expense',
      amount: 'abc',
      categoryId,
      frequency: 'monthly',
      startDate: '2026-10-01T00:00:00.000Z',
    });
    expect(badAmount.status).toBe(400);

    const badFreq = await postRecurring(cookies, {
      type: 'expense',
      amount: '10000',
      categoryId,
      frequency: 'sometimes',
      startDate: '2026-10-01T00:00:00.000Z',
    });
    // Elysia DTO validation rejects unknown enum values
    expect([400, 422].includes(badFreq.status)).toBe(true);
  });

  it('lists, gets, updates and deletes a recurring schedule', async () => {
    const cookies = await signUpAndGetCookies('rec3@example.com');
    const categoryId = await getCategoryId('salary');
    const created = await postRecurring(cookies, {
      type: 'income',
      amount: '8000000',
      categoryId,
      description: 'Gaji bulanan',
      frequency: 'monthly',
      startDate: '2026-10-01T00:00:00.000Z',
    });
    expect(created.status).toBe(201);
    const { data } = (await created.json()) as { data: { id: string } };

    const list = await app.handle(
      new Request('http://localhost/api/recurring', { headers: { Cookie: cookies } }),
    );
    expect(list.status).toBe(200);
    const listBody = (await list.json()) as { data: unknown[] };
    expect(listBody.data).toHaveLength(1);

    const get = await app.handle(
      new Request(`http://localhost/api/recurring/${data.id}`, {
        headers: { Cookie: cookies },
      }),
    );
    expect(get.status).toBe(200);

    const patch = await app.handle(
      new Request(`http://localhost/api/recurring/${data.id}`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ amount: '8500000', isActive: false }),
      }),
    );
    expect(patch.status).toBe(200);
    const patchBody = (await patch.json()) as { data: { amount: string; isActive: boolean } };
    expect(patchBody.data.amount).toBe('8500000');
    expect(patchBody.data.isActive).toBe(false);

    const del = await app.handle(
      new Request(`http://localhost/api/recurring/${data.id}`, {
        method: 'DELETE',
        headers: { Cookie: cookies },
      }),
    );
    expect(del.status).toBe(204);

    const gone = await app.handle(
      new Request(`http://localhost/api/recurring/${data.id}`, {
        headers: { Cookie: cookies },
      }),
    );
    expect(gone.status).toBe(404);
  });

  it('generates a transaction for a due schedule', async () => {
    const cookies = await signUpAndGetCookies('rec4@example.com');
    const categoryId = await getCategoryId('food-beverage');
    // startDate in the past, never generated -> due now
    const created = await postRecurring(cookies, {
      type: 'expense',
      amount: '25000',
      categoryId,
      description: 'Kopi harian',
      frequency: 'daily',
      startDate: '2026-10-10T00:00:00.000Z',
    });
    expect(created.status).toBe(201);

    const gen = await app.handle(
      new Request('http://localhost/api/recurring/generate', {
        method: 'POST',
        headers: { Cookie: cookies },
      }),
    );
    expect(gen.status).toBe(200);
    const genBody = (await gen.json()) as { generated: number; transactionIds: string[] };
    expect(genBody.generated).toBeGreaterThan(0);
    expect(genBody.transactionIds.length).toBe(genBody.generated);

    // Second generate should produce nothing new (lastGenerated advanced)
    const gen2 = await app.handle(
      new Request('http://localhost/api/recurring/generate', {
        method: 'POST',
        headers: { Cookie: cookies },
      }),
    );
    const gen2Body = (await gen2.json()) as { generated: number };
    expect(gen2Body.generated).toBe(0);
  });

  it('does not generate for inactive or future schedules', async () => {
    const cookies = await signUpAndGetCookies('rec5@example.com');
    const categoryId = await getCategoryId('food-beverage');
    await postRecurring(cookies, {
      type: 'expense',
      amount: '100000',
      categoryId,
      frequency: 'monthly',
      startDate: '2026-10-01T00:00:00.000Z',
      isActive: false,
    });
    await postRecurring(cookies, {
      type: 'expense',
      amount: '100000',
      categoryId,
      frequency: 'monthly',
      startDate: '2099-01-01T00:00:00.000Z',
    });

    const gen = await app.handle(
      new Request('http://localhost/api/recurring/generate', {
        method: 'POST',
        headers: { Cookie: cookies },
      }),
    );
    const body = (await gen.json()) as { generated: number };
    expect(body.generated).toBe(0);
  });

  it('requires authentication', async () => {
    const res = await app.handle(new Request('http://localhost/api/recurring'));
    expect(res.status).toBe(401);
  });
});
