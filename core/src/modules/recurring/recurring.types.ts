import type { RecurringTransaction } from './recurring.schema';

export type RecurringFrequency = 'daily' | 'weekly' | 'monthly' | 'yearly';
export type RecurringType = 'expense' | 'income';

export const RECURRING_FREQUENCIES: RecurringFrequency[] = ['daily', 'weekly', 'monthly', 'yearly'];

export type RecurringSummary = Pick<
  RecurringTransaction,
  | 'id'
  | 'userId'
  | 'accountId'
  | 'type'
  | 'amount'
  | 'categoryId'
  | 'description'
  | 'frequency'
  | 'interval'
  | 'isActive'
> & {
  categoryName: string;
  categoryLabel: string;
  accountName: string | null;
  startDate: string;
  endDate: string | null;
  lastGenerated: string | null;
  /** Next scheduled generation time (ISO string) or null when inactive/ended. */
  nextDue: string | null;
};

export function isValidAmountString(amount: string): boolean {
  return /^\d+(\.\d{1,2})?$/.test(amount) && Number(amount) > 0;
}

export function isValidFrequency(f: string): f is RecurringFrequency {
  return (RECURRING_FREQUENCIES as string[]).includes(f);
}

/** Add interval*frequency to a date (calendar-aware for monthly/yearly). */
export function addFrequency(date: Date, frequency: RecurringFrequency, interval: number): Date {
  const d = new Date(date.getTime());
  switch (frequency) {
    case 'daily':
      d.setUTCDate(d.getUTCDate() + interval);
      break;
    case 'weekly':
      d.setUTCDate(d.getUTCDate() + interval * 7);
      break;
    case 'monthly':
      d.setUTCMonth(d.getUTCMonth() + interval);
      break;
    case 'yearly':
      d.setUTCFullYear(d.getUTCFullYear() + interval);
      break;
  }
  return d;
}

/**
 * Compute the next due date for a recurring schedule.
 * Anchor is lastGenerated ?? startDate; if anchor is in the past, advance
 * forward until it is strictly after `now` (catch-up is handled separately).
 */
export function nextDueDate(
  startDate: Date,
  lastGenerated: Date | null,
  frequency: RecurringFrequency,
  interval: number,
  now: Date = new Date(),
): Date {
  let due = lastGenerated ? addFrequency(lastGenerated, frequency, interval) : startDate;
  // Safety bound: never loop more than ~10 years of daily occurrences.
  let guard = 0;
  while (due.getTime() <= now.getTime() && guard < 4000) {
    due = addFrequency(due, frequency, interval);
    guard++;
  }
  return due;
}

/** True when at least one occurrence is due at `now`. */
export function isDue(
  startDate: Date,
  lastGenerated: Date | null,
  frequency: RecurringFrequency,
  interval: number,
  endDate: Date | null,
  now: Date = new Date(),
): boolean {
  if (endDate && now.getTime() > endDate.getTime()) return false;
  const anchor = lastGenerated ?? startDate;
  if (anchor.getTime() > now.getTime()) return false;
  const next = lastGenerated ? addFrequency(lastGenerated, frequency, interval) : startDate;
  return next.getTime() <= now.getTime();
}
