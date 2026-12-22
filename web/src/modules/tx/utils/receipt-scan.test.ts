import { describe, expect, test } from 'bun:test';
import { isSupportedReceiptImage, parseImageDataUrl, RECEIPT_SCAN_MAX_BYTES } from './receipt-scan';

describe('isSupportedReceiptImage', () => {
  test('accepts jpeg, png and webp within the size limit', () => {
    expect(isSupportedReceiptImage('image/jpeg', 1024)).toBe(true);
    expect(isSupportedReceiptImage('image/png', RECEIPT_SCAN_MAX_BYTES)).toBe(true);
    expect(isSupportedReceiptImage('image/webp', 2048)).toBe(true);
  });

  test('rejects unsupported types and oversized or empty files', () => {
    expect(isSupportedReceiptImage('image/gif', 1024)).toBe(false);
    expect(isSupportedReceiptImage('image/png', RECEIPT_SCAN_MAX_BYTES + 1)).toBe(false);
    expect(isSupportedReceiptImage('image/png', 0)).toBe(false);
  });
});

describe('parseImageDataUrl', () => {
  test('splits a data URL into mime type and base64 payload', () => {
    expect(parseImageDataUrl('data:image/png;base64,iVBORw0KGgo=')).toEqual({
      mimeType: 'image/png',
      base64: 'iVBORw0KGgo=',
    });
  });

  test('returns null for non data-URL strings', () => {
    expect(parseImageDataUrl('iVBORw0KGgo=')).toBeNull();
    expect(parseImageDataUrl('')).toBeNull();
  });
});
