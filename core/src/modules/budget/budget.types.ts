import type { Budget } from './budget.schema';

export type BudgetSummary = Pick<Budget, 'id' | 'userId' | 'categoryId' | 'amount' | 'month'> & {
  categoryName: string;
  categoryLabel: string;
};

export type BudgetWithProgress = BudgetSummary & {
  /** Total expense spent in the budget month, as a plain number for display. */
  spent: number;
  /** amount - spent, can be negative when over budget. */
  remaining: number;
  /** spent / amount * 100, capped display-side. */
  percentUsed: number;
  /** True when spent exceeds the budgeted amount. */
  isOverBudget: boolean;
};

export type MonthRange = {
  start: Date;
  end: Date;
};

/** Parse a YYYY-MM string into an inclusive-start / exclusive-end UTC month range. */
export function monthToRange(month: string): MonthRange {
  const [y, m] = month.split('-').map(Number);
  return {
    start: new Date(Date.UTC(y, m - 1, 1, 0, 0, 0, 0)),
    end: new Date(Date.UTC(y, m, 1, 0, 0, 0, 0)),
  };
}

/** Format a Date as YYYY-MM in the given timezone (defaults to Asia/Jakarta). */
export function toMonthString(date: Date = new Date(), timeZone = 'Asia/Jakarta'): string {
  const fmt = new Intl.DateTimeFormat('en-CA', {
    timeZone,
    year: 'numeric',
    month: '2-digit',
  });
  return fmt.format(date);
}

export function isValidMonthString(month: string): boolean {
  return /^\d{4}-(0[1-9]|1[0-2])$/.test(month);
}

export function isValidAmountString(amount: string): boolean {
  return /^\d+(\.\d{1,2})?$/.test(amount) && Number(amount) > 0;
}

/**
 * Add a decimal amount string and a numeric delta with exact precision (ADR-004).
 * The delta is rounded to 2 decimals first to kill float dust.
 */
export function addDecimalAmount(amount: string, delta: number): string {
  const rounded = Math.round(delta * 100) / 100;
  const toCents = (s: string): bigint => {
    const [whole, frac = ''] = s.split('.');
    const cents = (frac + '00').slice(0, 2);
    return BigInt(whole || '0') * 100n + BigInt(cents || '0');
  };
  const total = toCents(amount) + BigInt(Math.round(rounded * 100));
  const whole = total / 100n;
  const cents = total % 100n;
  return cents === 0n ? whole.toString() : `${whole}.${cents.toString().padStart(2, '0')}`;
}
