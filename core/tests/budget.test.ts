import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { app } from '@/app';
import { db } from '@/db';
import { budgets, categories, session, user } from '@/db/schema';
import { auth } from '@/modules/auth';

async function clearDatabase(): Promise<void> {
  await db.delete(budgets);
  await db.delete(categories);
  await db.delete(session);
  await db.delete(user);

  const cats = [
    { name: 'food-beverage', label: 'Makanan & Minuman' },
    { name: 'transport', label: 'Transportasi' },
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
      body: JSON.stringify({ email, password: 'password123', name: 'Budget Test' }),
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

describe('Budget API', () => {
  beforeEach(clearDatabase);
  afterEach(clearDatabase);

  it('creates a budget for a category and month', async () => {
    const cookies = await signUpAndGetCookies('budget1@example.com');
    const categoryId = await getCategoryId('food-beverage');
    const res = await app.handle(
      new Request('http://localhost/api/budgets', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ categoryId, amount: '2000000', month: '2026-10' }),
      }),
    );
    expect(res.status).toBe(201);
    const body = (await res.json()) as { data: { amount: string; month: string } };
    expect(body.data.amount).toBe('2000000');
    expect(body.data.month).toBe('2026-10');
  });

  it('rejects duplicate budget for same category and month', async () => {
    const cookies = await signUpAndGetCookies('budget2@example.com');
    const categoryId = await getCategoryId('food-beverage');
    const payload = { categoryId, amount: '2000000', month: '2026-10' };
    const first = await app.handle(
      new Request('http://localhost/api/budgets', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify(payload),
      }),
    );
    expect(first.status).toBe(201);

    const second = await app.handle(
      new Request('http://localhost/api/budgets', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify(payload),
      }),
    );
    expect(second.status).toBe(400);
  });

  it('rejects invalid month and amount formats', async () => {
    const cookies = await signUpAndGetCookies('budget3@example.com');
    const categoryId = await getCategoryId('food-beverage');

    const badMonth = await app.handle(
      new Request('http://localhost/api/budgets', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ categoryId, amount: '100000', month: '2026-13' }),
      }),
    );
    expect(badMonth.status).toBe(400);

    const badAmount = await app.handle(
      new Request('http://localhost/api/budgets', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ categoryId, amount: '-50', month: '2026-10' }),
      }),
    );
    expect(badAmount.status).toBe(400);
  });

  it('lists budgets with spending progress', async () => {
    const cookies = await signUpAndGetCookies('budget4@example.com');
    const categoryId = await getCategoryId('food-beverage');
    await app.handle(
      new Request('http://localhost/api/budgets', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ categoryId, amount: '2000000', month: '2026-10' }),
      }),
    );

    const res = await app.handle(
      new Request('http://localhost/api/budgets?month=2026-10', {
        headers: { Cookie: cookies },
      }),
    );
    expect(res.status).toBe(200);
    const body = (await res.json()) as {
      month: string;
      data: {
        categoryLabel: string;
        amount: string;
        spent: number;
        remaining: number;
        percentUsed: number;
        isOverBudget: boolean;
      }[];
    };
    expect(body.month).toBe('2026-10');
    expect(body.data).toHaveLength(1);
    expect(body.data[0].categoryLabel).toBe('Makanan & Minuman');
    expect(body.data[0].spent).toBe(0);
    expect(body.data[0].remaining).toBe(2000000);
    expect(body.data[0].percentUsed).toBe(0);
    expect(body.data[0].isOverBudget).toBe(false);
  });

  it('updates and deletes a budget', async () => {
    const cookies = await signUpAndGetCookies('budget5@example.com');
    const categoryId = await getCategoryId('transport');
    const created = await app.handle(
      new Request('http://localhost/api/budgets', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ categoryId, amount: '500000', month: '2026-10' }),
      }),
    );
    const createdBody = (await created.json()) as { data: { id: string } };
    const id = createdBody.data.id;

    const updated = await app.handle(
      new Request(`http://localhost/api/budgets/${id}`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ amount: '750000' }),
      }),
    );
    expect(updated.status).toBe(200);
    const updatedBody = (await updated.json()) as { data: { amount: string } };
    expect(updatedBody.data.amount).toBe('750000');

    const deleted = await app.handle(
      new Request(`http://localhost/api/budgets/${id}`, {
        method: 'DELETE',
        headers: { Cookie: cookies },
      }),
    );
    expect(deleted.status).toBe(204);
  });

  it('requires authentication', async () => {
    const res = await app.handle(new Request('http://localhost/api/budgets?month=2026-10'));
    expect(res.status).toBe(401);
  });
});
