import { afterEach, beforeEach, describe, expect, it, mock } from 'bun:test';

// --- Mock the AI SDK: receipt-scan calls the vision model through generateText.
let mockModelText: string | null = null;
let mockModelError: Error | null = null;
let lastGenerateOptions: { messages?: unknown } | null = null;

mock.module('ai', () => ({
  generateText: async (options: { messages?: unknown }) => {
    lastGenerateOptions = options;
    if (mockModelError) throw mockModelError;
    if (mockModelText === null) throw new Error('Mock model text not set');
    return {
      text: mockModelText,
      usage: { inputTokens: 10, outputTokens: 20, totalTokens: 30 },
    };
  },
  streamText: () => {
    throw new Error('streamText is not used by receipt-scan tests');
  },
  stepCountIs: (count: number) => ({ type: 'step-count', count }),
  tool: (config: unknown) => config,
}));

import { app } from '@/app';
import { db } from '@/db';
import { categories, session, user } from '@/db/schema';
import { auth } from '@/modules/auth';
import {
  buildReceiptDraft,
  extractJsonObject,
  parseIdrAmount,
  ReceiptAiResponseError,
  ReceiptNotDetectedError,
} from '@/modules/receipt-scan/receipt-scan.parser';

// 1x1 transparent PNG (valid PNG magic bytes)
const PNG_BASE64 =
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
// Minimal bytes carrying the JPEG SOI magic (FF D8 FF)
const JPEG_BASE64 = '/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//';
// "hello" in base64 — not an image at all
const TEXT_BASE64 = 'aGVsbG8=';

async function clearDatabase(): Promise<void> {
  await db.delete(categories);
  await db.delete(session);
  await db.delete(user);
  const cats = [
    { name: 'food-beverage', label: 'Makanan & Minuman' },
    { name: 'transport', label: 'Transportasi' },
    { name: 'groceries', label: 'Belanja Bulanan' },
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
      body: JSON.stringify({ email, password: 'password123', name: 'Receipt Test' }),
    }),
  );
  return res.headers.getSetCookie().join('; ');
}

async function scanRequest(cookies: string | null, body: unknown): Promise<Response> {
  const headers: Record<string, string> = { 'Content-Type': 'application/json' };
  if (cookies) headers.Cookie = cookies;
  return app.handle(
    new Request('http://localhost/api/receipt-scan', {
      method: 'POST',
      headers,
      body: JSON.stringify(body),
    }),
  );
}

describe('parseIdrAmount', () => {
  it('parses plain numbers', () => {
    expect(parseIdrAmount(25000)).toBe(25000);
    expect(parseIdrAmount(0)).toBeNull();
    expect(parseIdrAmount(-5)).toBeNull();
  });

  it('parses Indonesian thousand separators', () => {
    expect(parseIdrAmount('25.000')).toBe(25000);
    expect(parseIdrAmount('1.234.567')).toBe(1234567);
    expect(parseIdrAmount('25000')).toBe(25000);
  });

  it('parses Rp prefixes and decimal cents', () => {
    expect(parseIdrAmount('Rp 25.000')).toBe(25000);
    expect(parseIdrAmount('Rp25.000,00')).toBe(25000);
    expect(parseIdrAmount('TOTAL: 157.500')).toBe(157500);
  });

  it('returns null for non-numeric values', () => {
    expect(parseIdrAmount('abc')).toBeNull();
    expect(parseIdrAmount('')).toBeNull();
    expect(parseIdrAmount(null)).toBeNull();
    expect(parseIdrAmount(undefined)).toBeNull();
  });
});

describe('extractJsonObject', () => {
  it('parses raw JSON', () => {
    expect(extractJsonObject('{"a":1}')).toEqual({ a: 1 });
  });

  it('extracts JSON from markdown fences and surrounding prose', () => {
    const text =
      'Berikut hasilnya:\n```json\n{"isReceipt":true,"total":1000}\n```\nSemoga membantu.';
    expect(extractJsonObject(text)).toEqual({ isReceipt: true, total: 1000 });
  });

  it('throws ReceiptAiResponseError on garbage', () => {
    expect(() => extractJsonObject('bukan json sama sekali')).toThrow(ReceiptAiResponseError);
  });
});

describe('buildReceiptDraft', () => {
  const cats = [
    { id: 1, name: 'food-beverage', label: 'Makanan & Minuman' },
    { id: 2, name: 'transport', label: 'Transportasi' },
  ];

  it('builds a draft and normalizes Indonesian number formats', () => {
    const draft = buildReceiptDraft(
      {
        isReceipt: true,
        merchant: 'Indomaret',
        date: '2026-10-23',
        items: [
          { name: 'Kopi Susu', qty: 2, price: '30.000' },
          { name: 'Roti', qty: 1, price: 12000 },
        ],
        total: '42.000',
        categoryName: 'food-beverage',
      },
      cats,
    );
    expect(draft.amount).toBe(42000);
    expect(draft.merchant).toBe('Indomaret');
    expect(draft.description).toBe('Indomaret');
    expect(draft.categoryId).toBe(1);
    expect(draft.items).toEqual([
      { name: 'Kopi Susu', qty: 2, price: 30000 },
      { name: 'Roti', qty: 1, price: 12000 },
    ]);
    expect(draft.date.startsWith('2026-10-23')).toBe(true);
  });

  it('computes the total from items when total is missing', () => {
    const draft = buildReceiptDraft(
      {
        isReceipt: true,
        merchant: 'Warung Tegal',
        items: [
          { name: 'Nasi Campur', qty: 1, price: '25.000' },
          { name: 'Es Teh', qty: 1, price: '5.000' },
        ],
      },
      cats,
    );
    expect(draft.amount).toBe(30000);
  });

  it('matches category by label case-insensitively', () => {
    const draft = buildReceiptDraft(
      { isReceipt: true, total: 10000, categoryName: 'makanan & minuman', items: [] },
      cats,
    );
    expect(draft.categoryId).toBe(1);
  });

  it('leaves category null when the suggestion does not match', () => {
    const draft = buildReceiptDraft(
      { isReceipt: true, total: 10000, categoryName: 'hiburan', items: [] },
      cats,
    );
    expect(draft.categoryId).toBeNull();
    expect(draft.categoryName).toBe('hiburan');
  });

  it('throws ReceiptNotDetectedError when isReceipt is false', () => {
    expect(() => buildReceiptDraft({ isReceipt: false }, cats)).toThrow(ReceiptNotDetectedError);
  });

  it('throws ReceiptAiResponseError when no amount can be determined', () => {
    expect(() => buildReceiptDraft({ isReceipt: true, items: [] }, cats)).toThrow(
      ReceiptAiResponseError,
    );
  });

  it('parses DD/MM/YYYY dates', () => {
    const draft = buildReceiptDraft(
      { isReceipt: true, total: 5000, date: '23/10/2026', items: [] },
      cats,
    );
    expect(draft.date.startsWith('2026-10-23')).toBe(true);
  });
});

describe('Receipt Scan API', () => {
  beforeEach(async () => {
    await clearDatabase();
    mockModelText = null;
    mockModelError = null;
    lastGenerateOptions = null;
  });
  afterEach(async () => {
    await clearDatabase();
    mockModelText = null;
    mockModelError = null;
  });

  it('rejects unauthenticated requests', async () => {
    const res = await scanRequest(null, { imageBase64: PNG_BASE64, mimeType: 'image/png' });
    expect(res.status).toBe(401);
  });

  it('rejects unsupported mime types', async () => {
    const cookies = await signUpAndGetCookies('scan-mime@example.com');
    const res = await scanRequest(cookies, { imageBase64: PNG_BASE64, mimeType: 'image/gif' });
    expect(res.status).toBe(400);
  });

  it('rejects payloads whose bytes do not match the declared image type', async () => {
    const cookies = await signUpAndGetCookies('scan-magic@example.com');
    const res = await scanRequest(cookies, { imageBase64: TEXT_BASE64, mimeType: 'image/png' });
    expect(res.status).toBe(400);
  });

  it('rejects oversized images', async () => {
    const cookies = await signUpAndGetCookies('scan-big@example.com');
    const huge = 'A'.repeat(8_000_000);
    const res = await scanRequest(cookies, { imageBase64: huge, mimeType: 'image/png' });
    expect(res.status).toBe(400);
  });

  it('returns a transaction draft for a valid receipt', async () => {
    mockModelText = JSON.stringify({
      isReceipt: true,
      merchant: 'Alfamart',
      date: '2026-10-23',
      items: [
        { name: 'Susu UHT', qty: 1, price: '19.500' },
        { name: 'Telur 10pcs', qty: 1, price: '28.000' },
      ],
      total: '47.500',
      categoryName: 'groceries',
    });
    const cookies = await signUpAndGetCookies('scan-ok@example.com');
    const res = await scanRequest(cookies, { imageBase64: PNG_BASE64, mimeType: 'image/png' });
    expect(res.status).toBe(200);
    const body = (await res.json()) as {
      data: {
        amount: number;
        merchant: string | null;
        categoryId: number | null;
        items: { name: string; price: number }[];
      };
    };
    expect(body.data.amount).toBe(47500);
    expect(body.data.merchant).toBe('Alfamart');
    expect(body.data.categoryId).not.toBeNull();
    expect(body.data.items).toHaveLength(2);

    // The image must actually be sent to the vision model.
    const messages = lastGenerateOptions?.messages as
      | { role: string; content: { type: string }[] }[]
      | undefined;
    expect(messages?.[0]?.content.some(part => part.type === 'image')).toBe(true);
  });

  it('accepts a JPEG image', async () => {
    mockModelText = JSON.stringify({ isReceipt: true, merchant: 'KFC', total: 55000, items: [] });
    const cookies = await signUpAndGetCookies('scan-jpeg@example.com');
    const res = await scanRequest(cookies, { imageBase64: JPEG_BASE64, mimeType: 'image/jpeg' });
    expect(res.status).toBe(200);
  });

  it('returns 422 when the model says the image is not a receipt', async () => {
    mockModelText = JSON.stringify({ isReceipt: false });
    const cookies = await signUpAndGetCookies('scan-notreceipt@example.com');
    const res = await scanRequest(cookies, { imageBase64: PNG_BASE64, mimeType: 'image/png' });
    expect(res.status).toBe(422);
    const body = (await res.json()) as { code?: string };
    expect(body.code).toBe('NOT_A_RECEIPT');
  });

  it('returns 502 when the model response is not valid JSON', async () => {
    mockModelText = 'Maaf, saya tidak bisa membaca gambar ini.';
    const cookies = await signUpAndGetCookies('scan-garbage@example.com');
    const res = await scanRequest(cookies, { imageBase64: PNG_BASE64, mimeType: 'image/png' });
    expect(res.status).toBe(502);
  });

  it('returns 502 when the AI provider fails', async () => {
    mockModelError = new Error('provider unavailable');
    const cookies = await signUpAndGetCookies('scan-aidown@example.com');
    const res = await scanRequest(cookies, { imageBase64: PNG_BASE64, mimeType: 'image/png' });
    expect(res.status).toBe(502);
  });
});
