export type ReceiptScanItem = {
  name: string;
  qty: number;
  /** Line total in IDR. */
  price: number;
};

export type ReceiptScanDraft = {
  type: 'expense';
  amount: number;
  currency: 'IDR';
  date: string;
  merchant: string | null;
  description: string;
  categoryId: number | null;
  categoryName: string | null;
  items: ReceiptScanItem[];
};

export const RECEIPT_SCAN_MIME_TYPES = ['image/jpeg', 'image/png', 'image/webp'] as const;

/** Mirrors the backend limit: decoded image must be at most 5 MB. */
export const RECEIPT_SCAN_MAX_BYTES = 5 * 1024 * 1024;

export function isSupportedReceiptImage(mimeType: string, sizeBytes: number): boolean {
  return (
    (RECEIPT_SCAN_MIME_TYPES as readonly string[]).includes(mimeType) &&
    sizeBytes > 0 &&
    sizeBytes <= RECEIPT_SCAN_MAX_BYTES
  );
}

/** Splits a FileReader data URL into its mime type and raw base64 payload. */
export function parseImageDataUrl(dataUrl: string): { mimeType: string; base64: string } | null {
  const match = /^data:([^;,]+);base64,([\s\S]+)$/.exec(dataUrl);
  if (!match) return null;
  return { mimeType: match[1], base64: match[2] };
}
