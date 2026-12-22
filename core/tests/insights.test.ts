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
    { name: 'salary', label: 'Gaji' },
  ];
  for (const c of cats) {
    await db.insert(categories).values(c);
  }
}

async function signUp(email: string): Promise<{ cookies: string; userId: string }> {
  const res = await auth.handler(
    new Request('http://localhost/api/sign-up/email', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: 'password123', name: 'Insights Test' }),
    }),
  );
  const cookies = res.headers.getSetCookie().join('; ');
  const whoami = await auth.handler(
    new Request('http://localhost/api/get-session', { headers: { Cookie: cookies } }),
  );
  const sessionData = (await whoami.json()) as { user: { id: string } };
  return { cookies, userId: sessionData.user.id };
}

async function seedMonth(
  userId: string,
  txs: Array<{ type: 'income' | 'expense'; amount: string; date: string; cat: string }>,
) {
  const cats = await db.select().from(categories);
  for (const t of txs) {
    const cat = cats.find(c => c.name === t.cat);
    if (!cat) throw new Error(`category ${t.cat} not found`);
    await db.insert(transactions).values({
      userId,
      type: t.type,
      amount: t.amount,
      currency: 'IDR',
      categoryId: cat.id,
      description: `seed ${t.cat}`,
      date: new Date(t.date),
    });
  }
}

describe('Insights API', () => {
  beforeEach(clearDatabase);
  afterEach(clearDatabase);

  it('computes health score for a month with income and expenses', async () => {
    const { cookies, userId } = await signUp('ins1@example.com');
    await seedMonth(userId, [
      { type: 'income', amount: '10000000', date: '2026-09-01T00:00:00.000Z', cat: 'salary' },
      {
        type: 'expense',
        amount: '2000000',
        date: '2026-09-05T00:00:00.000Z',
        cat: 'food-beverage',
      },
      {
        type: 'expense',
        amount: '1000000',
        date: '2026-09-10T00:00:00.000Z',
        cat: 'food-beverage',
      },
    ]);

    const res = await app.handle(
      new Request('http://localhost/api/insights/health-score?month=2026-09', {
        headers: { Cookie: cookies },
      }),
    );
    expect(res.status).toBe(200);
    const body = (await res.json()) as {
      data: {
        month: string;
        score: number;
        grade: string;
        totalIncome: number;
        totalExpense: number;
        savings: number;
        savingsRate: number;
        tips: string[];
      };
    };
    expect(body.data.month).toBe('2026-09');
    expect(body.data.totalIncome).toBe(10000000);
    expect(body.data.totalExpense).toBe(3000000);
    expect(body.data.savings).toBe(7000000);
    expect(body.data.savingsRate).toBe(70);
    // savingsRate capped at 30 -> full 40 pts; no budgets -> 30 pts; 3/30 days -> 3 pts
    expect(body.data.score).toBe(73);
    expect(body.data.grade).toBe('B');
    expect(Array.isArray(body.data.tips)).toBe(true);
  });

  it('penalizes over-budget categories in adherence', async () => {
    const { cookies, userId } = await signUp('ins2@example.com');
    const cats = await db.select().from(categories);
    const food = cats.find(c => c.name === 'food-beverage');
    if (!food) throw new Error('category not found');

    // Budget 1jt for food, spend 1.5jt -> over budget
    await db.insert(budgets).values({
      userId,
      categoryId: food.id,
      amount: '1000000',
      month: '2026-09',
    });
    await seedMonth(userId, [
      { type: 'income', amount: '5000000', date: '2026-09-01T00:00:00.000Z', cat: 'salary' },
      {
        type: 'expense',
        amount: '1500000',
        date: '2026-09-05T00:00:00.000Z',
        cat: 'food-beverage',
      },
    ]);

    const res = await app.handle(
      new Request('http://localhost/api/insights/health-score?month=2026-09', {
        headers: { Cookie: cookies },
      }),
    );
    const body = (await res.json()) as {
      data: { budgetAdherence: number; score: number; tips: string[] };
    };
    expect(body.data.budgetAdherence).toBe(0);
    // savings 70% -> 40, adherence 0 -> 0, consistency 2/30 -> 2
    expect(body.data.score).toBe(42);
    expect(body.data.tips.length).toBeGreaterThan(0);
  });

  it('handles empty month gracefully', async () => {
    const { cookies } = await signUp('ins3@example.com');
    const res = await app.handle(
      new Request('http://localhost/api/insights/health-score?month=2026-09', {
        headers: { Cookie: cookies },
      }),
    );
    expect(res.status).toBe(200);
    const body = (await res.json()) as {
      data: { score: number; grade: string; totalIncome: number };
    };
    expect(body.data.totalIncome).toBe(0);
    // 0 savings + full adherence (no budgets) + 0 consistency = 30
    expect(body.data.score).toBe(30);
    expect(body.data.grade).toBe('D');
  });

  it('rejects invalid month format', async () => {
    const { cookies } = await signUp('ins4@example.com');
    const res = await app.handle(
      new Request('http://localhost/api/insights/health-score?month=september', {
        headers: { Cookie: cookies },
      }),
    );
    expect(res.status).toBe(400);
  });

  it('requires authentication', async () => {
    const res = await app.handle(
      new Request('http://localhost/api/insights/health-score?month=2026-09'),
    );
    expect(res.status).toBe(401);
  });

  it('exports transactions as CSV', async () => {
    const { cookies, userId } = await signUp('ins5@example.com');
    await seedMonth(userId, [
      { type: 'income', amount: '10000000', date: '2026-09-01T00:00:00.000Z', cat: 'salary' },
      { type: 'expense', amount: '50000', date: '2026-09-02T00:00:00.000Z', cat: 'food-beverage' },
    ]);

    const res = await app.handle(
      new Request(
        'http://localhost/api/transactions/export?format=csv&from=2026-09-01&to=2026-09-30',
        { headers: { Cookie: cookies } },
      ),
    );
    expect(res.status).toBe(200);
    expect(res.headers.get('Content-Type')).toContain('text/csv');
    expect(res.headers.get('Content-Disposition')).toContain('attachment');
    const text = await res.text();
    expect(text.charCodeAt(0)).toBe(0xfeff); // UTF-8 BOM for Excel
    const body = text.slice(1);
    const lines = body.trim().split('\n');
    expect(lines[0]).toBe('LAPORAN KEUANGAN BULANAN - CUAN');
    expect(body).toContain('Periode;1 September 2026 - 30 September 2026');
    expect(body).toContain('RINGKASAN');
    expect(body).toContain('Total Pemasukan;Rp 10.000.000');
    expect(body).toContain('Total Pengeluaran;Rp 50.000');
    expect(body).toContain('Arus Kas Bersih;Rp 9.950.000');
    expect(body).toContain('Jumlah Transaksi;2');
    expect(body).toContain('RINCIAN PER KATEGORI');
    expect(body).toContain('Gaji;Pemasukan;10.000.000;1');
    expect(body).toContain('DETAIL TRANSAKSI');
    expect(body).toContain('Tanggal;Tipe;Kategori;Deskripsi;Jumlah (Rp);Akun');
    expect(body).toContain('2026-09-01;Pemasukan');
    expect(body).toContain('2026-09-02;Pengeluaran');
  });

  it('rejects non-csv export format', async () => {
    const { cookies } = await signUp('ins6@example.com');
    const res = await app.handle(
      new Request('http://localhost/api/transactions/export?format=xlsx', {
        headers: { Cookie: cookies },
      }),
    );
    expect(res.status).toBe(400);
  });
});
