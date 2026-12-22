import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { app } from '@/app';
import { db } from '@/db';
import { budgets, categories, session, transactions, user } from '@/db/schema';
import { auth } from '@/modules/auth';

async function clearDatabase(): Promise<void> {
  await db.delete(transactions);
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
      body: JSON.stringify({ email, password: 'password123', name: 'Rollover Test' }),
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

async function getCategoryId(name: string): Promise<number> {
  const rows = await db.select().from(categories);
  const found = rows.find(c => c.name === name);
  if (!found) throw new Error(`category ${name} not found`);
  return found.id;
}

describe('Budget Rollover API', () => {
  beforeEach(clearDatabase);
  afterEach(clearDatabase);

  it('rolls over unspent budget to the next month', async () => {
    const cookies = await signUpAndGetCookies('ro1@example.com');
    const foodId = await getCategoryId('food-beverage');
    const transportId = await getCategoryId('transport');

    // Budget Oct: food 500000, transport 300000
    await api(cookies, '/api/budgets', {
      method: 'POST',
      body: JSON.stringify({ categoryId: foodId, amount: '500000', month: '2026-10' }),
    });
    await api(cookies, '/api/budgets', {
      method: 'POST',
      body: JSON.stringify({ categoryId: transportId, amount: '300000', month: '2026-10' }),
    });

    // Spend 200000 on food in October (no spending on transport)
    await api(cookies, '/api/transactions', {
      method: 'POST',
      body: JSON.stringify({
        type: 'expense',
        amount: 200000,
        categoryId: foodId,
        description: 'Makan',
        date: '2026-10-15T00:00:00.000Z',
      }),
    });

    const res = await api(cookies, '/api/budgets/rollover', {
      method: 'POST',
      body: JSON.stringify({ fromMonth: '2026-10', toMonth: '2026-11' }),
    });
    expect(res.status).toBe(200);
    const body = (await res.json()) as {
      data: Array<{ categoryId: number; amount: string; created: boolean }>;
    };
    // food: 500000 + 300000 remaining = 800000; transport: 300000 + 300000 = 600000
    expect(body.data.length).toBe(2);
    const food = body.data.find(d => d.categoryId === foodId);
    const transport = body.data.find(d => d.categoryId === transportId);
    expect(food?.amount).toBe('800000');
    expect(food?.created).toBe(true);
    expect(transport?.amount).toBe('600000');
    expect(transport?.created).toBe(true);

    // Verify November budgets exist with rolled amounts
    const nov = (await (await api(cookies, '/api/budgets?month=2026-11')).json()) as {
      data: Array<{ categoryId: number; amount: string }>;
    };
    expect(nov.data.find(b => b.categoryId === foodId)?.amount).toBe('800000');
  });

  it('merges into existing next-month budget instead of duplicating', async () => {
    const cookies = await signUpAndGetCookies('ro2@example.com');
    const foodId = await getCategoryId('food-beverage');

    await api(cookies, '/api/budgets', {
      method: 'POST',
      body: JSON.stringify({ categoryId: foodId, amount: '500000', month: '2026-10' }),
    });
    await api(cookies, '/api/budgets', {
      method: 'POST',
      body: JSON.stringify({ categoryId: foodId, amount: '100000', month: '2026-11' }),
    });

    const res = await api(cookies, '/api/budgets/rollover', {
      method: 'POST',
      body: JSON.stringify({ fromMonth: '2026-10', toMonth: '2026-11' }),
    });
    const body = (await res.json()) as {
      data: Array<{ categoryId: number; amount: string; created: boolean }>;
    };
    // 500000 + 500000 remaining = 1000000, merged into existing November budget
    expect(body.data[0].amount).toBe('1000000');
    expect(body.data[0].created).toBe(false);

    const nov = (await (await api(cookies, '/api/budgets?month=2026-11')).json()) as {
      data: Array<{ amount: string }>;
    };
    expect(nov.data.length).toBe(1);
    expect(nov.data[0].amount).toBe('1000000');
  });

  it('skips fully-spent and over-budget categories', async () => {
    const cookies = await signUpAndGetCookies('ro3@example.com');
    const foodId = await getCategoryId('food-beverage');

    await api(cookies, '/api/budgets', {
      method: 'POST',
      body: JSON.stringify({ categoryId: foodId, amount: '100000', month: '2026-10' }),
    });
    await api(cookies, '/api/transactions', {
      method: 'POST',
      body: JSON.stringify({
        type: 'expense',
        amount: 150000,
        categoryId: foodId,
        description: 'Jebol',
        date: '2026-10-15T00:00:00.000Z',
      }),
    });

    const res = await api(cookies, '/api/budgets/rollover', {
      method: 'POST',
      body: JSON.stringify({ fromMonth: '2026-10', toMonth: '2026-11' }),
    });
    const body = (await res.json()) as { data: unknown[] };
    expect(body.data.length).toBe(0);
  });

  it('rejects invalid months and same month', async () => {
    const cookies = await signUpAndGetCookies('ro4@example.com');
    const bad = await api(cookies, '/api/budgets/rollover', {
      method: 'POST',
      body: JSON.stringify({ fromMonth: '2026-13', toMonth: '2026-11' }),
    });
    expect(bad.status).toBe(400);
    const same = await api(cookies, '/api/budgets/rollover', {
      method: 'POST',
      body: JSON.stringify({ fromMonth: '2026-10', toMonth: '2026-10' }),
    });
    expect(same.status).toBe(400);
  });

  it('returns 401 without auth', async () => {
    const res = await api('', '/api/budgets/rollover', {
      method: 'POST',
      body: JSON.stringify({ fromMonth: '2026-10', toMonth: '2026-11' }),
    });
    expect(res.status).toBe(401);
  });
});

describe('Backup Export API', () => {
  beforeEach(clearDatabase);
  afterEach(clearDatabase);

  it('exports all user data as JSON with attachment header', async () => {
    const cookies = await signUpAndGetCookies('bk1@example.com');
    const foodId = await getCategoryId('food-beverage');

    await api(cookies, '/api/transactions', {
      method: 'POST',
      body: JSON.stringify({
        type: 'expense',
        amount: 50000,
        categoryId: foodId,
        description: 'Kopi',
        date: '2026-10-15T00:00:00.000Z',
      }),
    });
    await api(cookies, '/api/savings-goals', {
      method: 'POST',
      body: JSON.stringify({ name: 'DP', targetAmount: '1000000' }),
    });
    await api(cookies, '/api/debts', {
      method: 'POST',
      body: JSON.stringify({ type: 'hutang', personName: 'Budi', amount: '200000' }),
    });

    const res = await api(cookies, '/api/backup/export');
    expect(res.status).toBe(200);
    expect(res.headers.get('content-disposition')).toContain('attachment');
    expect(res.headers.get('content-disposition')).toContain('cuan-backup-');

    const body = (await res.json()) as {
      app: string;
      version: number;
      exportedAt: string;
      transactions: unknown[];
      accounts: unknown[];
      categories: unknown[];
      budgets: unknown[];
      recurring: unknown[];
      savings_goals: Array<{ name: string }>;
      debts: Array<{ personName: string }>;
    };
    expect(body.app).toBe('cuan');
    expect(body.version).toBe(1);
    expect(body.exportedAt).toBeTruthy();
    expect(body.transactions.length).toBe(1);
    expect(body.savings_goals.length).toBe(1);
    expect(body.savings_goals[0].name).toBe('DP');
    expect(body.debts.length).toBe(1);
    expect(body.debts[0].personName).toBe('Budi');
  });

  it('returns 401 without auth', async () => {
    const res = await api('', '/api/backup/export');
    expect(res.status).toBe(401);
  });
});
