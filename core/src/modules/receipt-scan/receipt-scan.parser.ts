import { z } from 'zod';
import { AppError, BadRequestError } from '@/lib/error';
import type { CategoryOption, ReceiptDraft, ReceiptMimeType } from './receipt-scan.types';
import { RECEIPT_MAX_IMAGE_BYTES, RECEIPT_SUPPORTED_MIME_TYPES } from './receipt-scan.types';

/** The image does not appear to be a receipt (HTTP 422). */
export class ReceiptNotDetectedError extends AppError {
  constructor(message = 'Gambar tidak terdeteksi sebagai struk belanja.') {
    super(422, message, 'NOT_A_RECEIPT');
  }
}

/** The vision model returned something we cannot turn into a draft (HTTP 502). */
export class ReceiptAiResponseError extends AppError {
  constructor(
    message = 'Hasil pembacaan struk tidak valid. Coba foto ulang dengan pencahayaan lebih baik.',
  ) {
    super(502, message, 'AI_RESPONSE_INVALID');
  }
}

/**
 * Parses an amount that may be a number or an Indonesian-formatted string
 * ("25.000", "Rp 25.000,00", "TOTAL: 157.500") into an integer IDR value.
 * Returns null when no positive amount can be determined.
 */
export function parseIdrAmount(value: unknown): number | null {
  if (typeof value === 'number') {
    if (!Number.isFinite(value) || value <= 0) return null;
    return Math.round(value);
  }
  if (typeof value !== 'string') return null;

  const match = value.replace(/\s+/g, '').match(/\d[\d.,]*/);
  if (!match) return null;

  let token = match[0].replace(/[.,]+$/, '');
  if (token.includes(',')) {
    // Indonesian format: '.' groups thousands, ',' is the decimal separator.
    token = token.replace(/\./g, '').replace(',', '.');
  } else if (/^\d{1,3}(\.\d{3})+$/.test(token)) {
    // "25.000" / "1.234.567" — dots are thousand separators.
    token = token.replace(/\./g, '');
  }

  const num = Number.parseFloat(token);
  if (!Number.isFinite(num) || num <= 0) return null;
  return Math.round(num);
}

function parseQty(value: unknown): number {
  if (typeof value === 'number' && Number.isFinite(value) && value > 0) return value;
  if (typeof value === 'string') {
    const num = Number.parseFloat(value.replace(',', '.'));
    if (Number.isFinite(num) && num > 0) return num;
  }
  return 1;
}

/** Extracts the first JSON object from raw model output (tolerates markdown fences/prose). */
export function extractJsonObject(text: string): Record<string, unknown> {
  const start = text.indexOf('{');
  const end = text.lastIndexOf('}');
  if (start === -1 || end === -1 || end <= start) {
    throw new ReceiptAiResponseError();
  }
  try {
    const parsed: unknown = JSON.parse(text.slice(start, end + 1));
    if (typeof parsed !== 'object' || parsed === null || Array.isArray(parsed)) {
      throw new ReceiptAiResponseError();
    }
    return parsed as Record<string, unknown>;
  } catch (err) {
    if (err instanceof ReceiptAiResponseError) throw err;
    throw new ReceiptAiResponseError();
  }
}

const rawReceiptItemSchema = z.object({
  name: z.string(),
  qty: z.union([z.number(), z.string()]).optional(),
  price: z.union([z.number(), z.string()]),
});

const rawReceiptSchema = z.object({
  isReceipt: z.boolean().optional(),
  merchant: z.string().nullable().optional(),
  date: z.string().nullable().optional(),
  items: z.array(rawReceiptItemSchema).optional(),
  total: z.union([z.number(), z.string()]).nullable().optional(),
  categoryName: z.string().nullable().optional(),
});

/** Normalizes a model-provided date into an ISO string; falls back to "now" for drafts. */
export function normalizeReceiptDate(value: string | null | undefined): string {
  if (!value) return new Date().toISOString();
  const trimmed = value.trim();

  const isoDateOnly = trimmed.match(/^(\d{4}-\d{2}-\d{2})/);
  if (isoDateOnly) {
    const parsed = new Date(`${isoDateOnly[1]}T00:00:00.000Z`);
    if (!Number.isNaN(parsed.getTime())) return parsed.toISOString();
  }

  const dmy = trimmed.match(/^(\d{1,2})[/-](\d{1,2})[/-](\d{4})/);
  if (dmy) {
    const [, d, m, y] = dmy;
    const parsed = new Date(`${y}-${m.padStart(2, '0')}-${d.padStart(2, '0')}T00:00:00.000Z`);
    if (!Number.isNaN(parsed.getTime())) return parsed.toISOString();
  }

  const parsed = new Date(trimmed);
  if (!Number.isNaN(parsed.getTime())) return parsed.toISOString();
  return new Date().toISOString();
}

/**
 * Validates raw model output and builds an editable transaction draft.
 * Throws ReceiptNotDetectedError when the model says it is not a receipt and
 * ReceiptAiResponseError when no trustworthy amount can be derived.
 */
export function buildReceiptDraft(raw: unknown, categories: CategoryOption[]): ReceiptDraft {
  const parsed = rawReceiptSchema.safeParse(raw);
  if (!parsed.success) {
    throw new ReceiptAiResponseError();
  }
  const data = parsed.data;

  if (data.isReceipt === false) {
    throw new ReceiptNotDetectedError();
  }

  const items: ReceiptDraft['items'] = [];
  for (const item of data.items ?? []) {
    const name = item.name.trim();
    if (!name) continue;
    const price = parseIdrAmount(item.price);
    if (price === null) continue;
    items.push({ name, qty: parseQty(item.qty), price });
  }

  let amount = parseIdrAmount(data.total ?? null);
  if (amount === null && items.length > 0) {
    amount = items.reduce((sum, item) => sum + item.price, 0);
  }
  if (amount === null || amount <= 0) {
    throw new ReceiptAiResponseError('Total belanja tidak ditemukan pada struk.');
  }

  const merchant = data.merchant?.trim() ? data.merchant.trim() : null;

  let categoryId: number | null = null;
  let categoryName: string | null = null;
  const suggestion = data.categoryName?.trim();
  if (suggestion) {
    categoryName = suggestion;
    const lower = suggestion.toLowerCase();
    const matched = categories.find(
      c => c.name.toLowerCase() === lower || c.label.toLowerCase() === lower,
    );
    if (matched) {
      categoryId = matched.id;
      categoryName = matched.name;
    }
  }

  return {
    type: 'expense',
    amount,
    currency: 'IDR',
    date: normalizeReceiptDate(data.date),
    merchant,
    description: merchant ?? items[0]?.name ?? 'Struk belanja',
    categoryId,
    categoryName,
    items,
  };
}

/** Detects the real image type from magic bytes; null when unrecognized. */
export function detectImageMimeType(bytes: Uint8Array): ReceiptMimeType | null {
  if (bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return 'image/jpeg';
  }
  if (
    bytes.length >= 4 &&
    bytes[0] === 0x89 &&
    bytes[1] === 0x50 &&
    bytes[2] === 0x4e &&
    bytes[3] === 0x47
  ) {
    return 'image/png';
  }
  if (
    bytes.length >= 12 &&
    bytes[0] === 0x52 && // R
    bytes[1] === 0x49 && // I
    bytes[2] === 0x46 && // F
    bytes[3] === 0x46 && // F
    bytes[8] === 0x57 && // W
    bytes[9] === 0x45 && // E
    bytes[10] === 0x42 && // B
    bytes[11] === 0x50 // P
  ) {
    return 'image/webp';
  }
  return null;
}

function decodeBase64(base64: string): Uint8Array {
  const binary = atob(base64);
  const bytes = new Uint8Array(binary.length);
  for (let i = 0; i < binary.length; i++) {
    bytes[i] = binary.charCodeAt(i);
  }
  return bytes;
}

/**
 * Validates an uploaded receipt image (declared type, base64 integrity, size
 * limit, magic bytes) and returns the cleaned base64 payload for the model.
 * Throws BadRequestError (400) with a specific code on any violation.
 */
export function validateReceiptImage(imageBase64: string, mimeType: string): string {
  if (!RECEIPT_SUPPORTED_MIME_TYPES.includes(mimeType as ReceiptMimeType)) {
    throw new BadRequestError(
      'Format gambar tidak didukung. Gunakan JPEG, PNG, atau WebP.',
      'UNSUPPORTED_IMAGE_TYPE',
    );
  }

  const cleaned = imageBase64.includes(',')
    ? imageBase64.slice(imageBase64.indexOf(',') + 1)
    : imageBase64;
  const compact = cleaned.replace(/\s+/g, '');

  const maxBase64Length = Math.ceil(RECEIPT_MAX_IMAGE_BYTES / 3) * 4;
  if (compact.length > maxBase64Length) {
    throw new BadRequestError('Ukuran gambar melebihi batas 5 MB.', 'IMAGE_TOO_LARGE');
  }
  if (compact.length === 0 || !/^[A-Za-z0-9+/]+={0,2}$/.test(compact)) {
    throw new BadRequestError('Data gambar tidak valid.', 'INVALID_IMAGE_DATA');
  }

  let bytes: Uint8Array;
  try {
    bytes = decodeBase64(compact);
  } catch {
    throw new BadRequestError('Data gambar tidak valid.', 'INVALID_IMAGE_DATA');
  }
  if (bytes.length === 0) {
    throw new BadRequestError('Data gambar tidak valid.', 'INVALID_IMAGE_DATA');
  }
  if (bytes.length > RECEIPT_MAX_IMAGE_BYTES) {
    throw new BadRequestError('Ukuran gambar melebihi batas 5 MB.', 'IMAGE_TOO_LARGE');
  }

  const detected = detectImageMimeType(bytes);
  if (detected !== mimeType) {
    throw new BadRequestError(
      'Isi file tidak cocok dengan tipe gambar yang dinyatakan.',
      'IMAGE_TYPE_MISMATCH',
    );
  }

  return compact;
}
