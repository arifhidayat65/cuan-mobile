/**
 * Shared formatting utilities.
 * Single source of truth for currency and date formatting across all modules.
 */

const idrFormatter = new Intl.NumberFormat('id-ID', {
  style: 'currency',
  currency: 'IDR',
  minimumFractionDigits: 0,
});

/** Format a number as Indonesian Rupiah, e.g. "Rp35.000". */
export function formatIDR(value: number | string): string {
  return idrFormatter.format(Number(value));
}

/** Alias of formatIDR for dashboard components. */
export const formatCurrency = formatIDR;

/**
 * Format an ISO date string as "12 Okt 2026" (id) or "Oct 12, 2026" (en).
 * Returns '—' for null/invalid input.
 */
export function formatDate(iso: string | Date | null, locale = 'id'): string {
  if (!iso) return '—';
  const d = iso instanceof Date ? iso : new Date(iso);
  if (Number.isNaN(d.getTime())) return '—';
  return new Intl.DateTimeFormat(locale === 'id' ? 'id-ID' : 'en-US', {
    day: 'numeric',
    month: 'short',
    year: 'numeric',
  }).format(d);
}
