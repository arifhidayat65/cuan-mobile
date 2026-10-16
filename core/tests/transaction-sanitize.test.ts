import { afterEach, beforeEach, describe, expect, it } from 'bun:test';
import { app } from '@/app';
import { db } from '@/db';
import {
  account,
  categories,
  financialAccounts,
  session,
  transactions,
  user,
  verification,
} from '@/db/schema';
import { stripHtmlTags } from '@/lib/sanitize';
import { auth } from '@/modules/auth';

async function clearDatabase(): Promise<void> {
  await db.delete(transactions);
  await db.delete(financialAccounts);
  await db.delete(session);
  await db.delete(account);
  await db.delete(verification);
  await db.delete(user);
}

async function getAuthCookies(email: string): Promise<string> {
  const res = await auth.handler(
    new Request('http://localhost/api/sign-up/email', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password: 'password123', name: 'Sanitize Test' }),
    }),
  );
  return res.headers.getSetCookie().join('; ');
}

async function ensureCategory(): Promise<number> {
  let cat = await db.query.categories.findFirst({ where: (c, { eq }) => eq(c.name, 'coffee') });
  if (!cat) {
    [cat] = await db.insert(categories).values({ name: 'coffee', label: 'Coffee' }).returning();
  }
  return cat.id;
}

describe('stripHtmlTags helper', () => {
  it('strips script tags but keeps inner text', () => {
    expect(stripHtmlTags('<script>alert(1)</script>')).toBe('alert(1)');
  });

  it('strips multiple tags and keeps plain text intact', () => {
    expect(stripHtmlTags('<b>bold</b> and <i>italic</i> text')).toBe('bold and italic text');
    expect(stripHtmlTags('plain text, no tags')).toBe('plain text, no tags');
  });

  it('handles empty and tag-only input', () => {
    expect(stripHtmlTags('')).toBe('');
    expect(stripHtmlTags('<img src=x onerror=alert(1)>')).toBe('');
  });
});

describe('Transaction HTML sanitization', () => {
  beforeEach(clearDatabase);
  afterEach(clearDatabase);

  it('strips HTML tags from description on create', async () => {
    const cookies = await getAuthCookies(`sanitize-create-${Date.now()}@example.com`);
    const categoryId = await ensureCategory();

    const res = await app.handle(
      new Request('http://localhost/api/transactions', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({
          type: 'expense',
          amount: 25000,
          categoryId,
          description: '<script>alert(1)</script>',
          date: new Date().toISOString(),
        }),
      }),
    );
    expect(res.status).toBe(201);
    const body = (await res.json()) as { data: { description: string } };
    expect(body.data.description).toBe('alert(1)');
  });

  it('strips HTML tags from description on update', async () => {
    const cookies = await getAuthCookies(`sanitize-update-${Date.now()}@example.com`);
    const categoryId = await ensureCategory();

    const createRes = await app.handle(
      new Request('http://localhost/api/transactions', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({
          type: 'expense',
          amount: 25000,
          categoryId,
          description: 'Clean description',
          date: new Date().toISOString(),
        }),
      }),
    );
    expect(createRes.status).toBe(201);
    const created = (await createRes.json()) as { data: { id: string } };

    const updateRes = await app.handle(
      new Request(`http://localhost/api/transactions/${created.data.id}`, {
        method: 'PATCH',
        headers: { 'Content-Type': 'application/json', Cookie: cookies },
        body: JSON.stringify({ description: '<b>bold</b> <script>alert(1)</script>' }),
      }),
    );
    expect(updateRes.status).toBe(200);
    const updated = (await updateRes.json()) as { data: { description: string } };
    expect(updated.data.description).toBe('bold alert(1)');
  });
});
