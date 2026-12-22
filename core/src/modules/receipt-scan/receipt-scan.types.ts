export type ReceiptMimeType = 'image/jpeg' | 'image/png' | 'image/webp';

export type ReceiptItem = {
  name: string;
  qty: number;
  /** Line total for this item (qty × unit price) in IDR, as printed on the receipt. */
  price: number;
};

export type ReceiptDraft = {
  type: 'expense';
  amount: number;
  currency: 'IDR';
  /** ISO-8601 datetime string. */
  date: string;
  merchant: string | null;
  description: string;
  /** Matched category id from the user's categories, or null when no match. */
  categoryId: number | null;
  /** The model's category suggestion (canonical category name when matched). */
  categoryName: string | null;
  items: ReceiptItem[];
};

export type CategoryOption = {
  id: number;
  name: string;
  label: string;
};

export type ScanReceiptInput = {
  /** Raw base64 image data (a data-URL prefix is tolerated and stripped). */
  imageBase64: string;
  mimeType: string;
};

/** Maximum decoded image size accepted by the receipt scanner: 5 MB. */
export const RECEIPT_MAX_IMAGE_BYTES = 5 * 1024 * 1024;

export const RECEIPT_SUPPORTED_MIME_TYPES: readonly ReceiptMimeType[] = [
  'image/jpeg',
  'image/png',
  'image/webp',
];
