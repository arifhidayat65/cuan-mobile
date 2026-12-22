import { t } from 'elysia';

/**
 * The image travels as base64 JSON, consistent with the rest of the API.
 * 8,000,000 chars of base64 ≈ 6 MB decoded — the service enforces the real
 * 5 MB limit on the decoded bytes and the declared mime type.
 */
export const ScanReceiptRequestDto = t.Object({
  imageBase64: t.String({ minLength: 1, maxLength: 8_000_000 }),
  mimeType: t.String({ minLength: 1, maxLength: 32 }),
});
export type ScanReceiptRequest = typeof ScanReceiptRequestDto.static;

export const ReceiptItemDto = t.Object({
  name: t.String(),
  qty: t.Number(),
  price: t.Number(),
});

export const ReceiptDraftDto = t.Object({
  type: t.Literal('expense'),
  amount: t.Number(),
  currency: t.Literal('IDR'),
  date: t.String(),
  merchant: t.Union([t.String(), t.Null()]),
  description: t.String(),
  categoryId: t.Union([t.Number(), t.Null()]),
  categoryName: t.Union([t.String(), t.Null()]),
  items: t.Array(ReceiptItemDto),
});

export const ScanReceiptResponseDto = t.Object({
  data: ReceiptDraftDto,
});
export type ScanReceiptResponse = typeof ScanReceiptResponseDto.static;
