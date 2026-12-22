import type { SavingsGoal } from './savings-goal.schema';

export type SavingsGoalSummary = Pick<
  SavingsGoal,
  'id' | 'userId' | 'name' | 'targetAmount' | 'currentAmount' | 'icon' | 'color' | 'isCompleted'
> & {
  deadline: string | null;
  /** Progress percentage 0-100 (capped at 100). */
  progress: number;
  /** Remaining amount as decimal string (never negative). */
  remaining: string;
};

export function isValidAmountString(amount: string): boolean {
  return /^\d+(\.\d{1,2})?$/.test(amount) && Number(amount) > 0;
}

/**
 * Add two decimal strings with exact precision (ADR-004).
 * Supports up to 2 decimal places; returns normalized string.
 */
export function addDecimalStrings(a: string, b: string): string {
  const toCents = (s: string): bigint => {
    const [whole, frac = ''] = s.split('.');
    const cents = (frac + '00').slice(0, 2);
    return BigInt(whole || '0') * 100n + BigInt(cents || '0');
  };
  const total = toCents(a) + toCents(b);
  const whole = total / 100n;
  const cents = total % 100n;
  return cents === 0n ? whole.toString() : `${whole}.${cents.toString().padStart(2, '0')}`;
}

/** Subtract decimal strings; clamps at zero. */
export function subDecimalStrings(a: string, b: string): string {
  const toCents = (s: string): bigint => {
    const [whole, frac = ''] = s.split('.');
    const cents = (frac + '00').slice(0, 2);
    return BigInt(whole || '0') * 100n + BigInt(cents || '0');
  };
  const diff = toCents(a) - toCents(b);
  if (diff <= 0n) return '0';
  const whole = diff / 100n;
  const cents = diff % 100n;
  return cents === 0n ? whole.toString() : `${whole}.${cents.toString().padStart(2, '0')}`;
}

export function toSummary(row: SavingsGoal): SavingsGoalSummary {
  const target = Number(row.targetAmount);
  const current = Number(row.currentAmount);
  const progress = target > 0 ? Math.min(100, (current / target) * 100) : 0;
  return {
    id: row.id,
    userId: row.userId,
    name: row.name,
    targetAmount: row.targetAmount,
    currentAmount: row.currentAmount,
    deadline: row.deadline ? row.deadline.toISOString() : null,
    icon: row.icon,
    color: row.color,
    isCompleted: row.isCompleted,
    progress: Math.round(progress * 100) / 100,
    remaining: subDecimalStrings(row.targetAmount, row.currentAmount),
  };
}
