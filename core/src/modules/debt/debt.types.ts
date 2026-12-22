import type { Debt } from './debt.schema';

export type DebtType = 'hutang' | 'piutang';
export const DEBT_TYPES: DebtType[] = ['hutang', 'piutang'];

export type DebtSummary = Pick<
  Debt,
  'id' | 'userId' | 'type' | 'personName' | 'amount' | 'paidAmount' | 'description' | 'isSettled'
> & {
  dueDate: string | null;
  /** Remaining amount as decimal string (never negative). */
  remaining: string;
  /** Repayment progress 0-100 (capped at 100). */
  progress: number;
};

export function isValidAmountString(amount: string): boolean {
  return /^\d+(\.\d{1,2})?$/.test(amount) && Number(amount) > 0;
}

export function isValidDebtType(t: string): t is DebtType {
  return (DEBT_TYPES as string[]).includes(t);
}

const toCents = (s: string): bigint => {
  const [whole, frac = ''] = s.split('.');
  const cents = (frac + '00').slice(0, 2);
  return BigInt(whole || '0') * 100n + BigInt(cents || '0');
};

const fromCents = (total: bigint): string => {
  const whole = total / 100n;
  const cents = total % 100n;
  return cents === 0n ? whole.toString() : `${whole}.${cents.toString().padStart(2, '0')}`;
};

/** Add two decimal strings with exact precision (ADR-004). */
export function addDecimalStrings(a: string, b: string): string {
  return fromCents(toCents(a) + toCents(b));
}

/** Subtract decimal strings; clamps at zero. */
export function subDecimalStrings(a: string, b: string): string {
  const diff = toCents(a) - toCents(b);
  return diff <= 0n ? '0' : fromCents(diff);
}

export function toSummary(row: Debt): DebtSummary {
  const total = Number(row.amount);
  const paid = Number(row.paidAmount);
  const progress = total > 0 ? Math.min(100, (paid / total) * 100) : 0;
  return {
    id: row.id,
    userId: row.userId,
    type: row.type,
    personName: row.personName,
    amount: row.amount,
    paidAmount: row.paidAmount,
    remaining: subDecimalStrings(row.amount, row.paidAmount),
    description: row.description,
    dueDate: row.dueDate ? row.dueDate.toISOString() : null,
    isSettled: row.isSettled,
    progress: Math.round(progress * 100) / 100,
  };
}
