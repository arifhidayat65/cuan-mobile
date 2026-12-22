export type BudgetProgress = {
  id: string;
  userId: string;
  categoryId: number;
  categoryName: string;
  categoryLabel: string;
  amount: string;
  month: string;
  spent: number;
  remaining: number;
  percentUsed: number;
  isOverBudget: boolean;
};

export type BudgetListResponse = {
  data: BudgetProgress[];
  month: string;
};


export function currentMonthString(): string {
  const now = new Date();
  return `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}`;
}

export function shiftMonth(month: string, delta: number): string {
  const [y, m] = month.split('-').map(Number);
  const d = new Date(y, m - 1 + delta, 1);
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
}

export function monthLabel(month: string, locale: string): string {
  const [y, m] = month.split('-').map(Number);
  return new Intl.DateTimeFormat(locale === 'id' ? 'id-ID' : 'en-US', {
    month: 'long',
    year: 'numeric',
  }).format(new Date(y, m - 1, 1));
}

export { formatIDR } from '../../core/utils/format';
