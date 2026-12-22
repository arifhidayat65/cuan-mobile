export type RecurringFrequency = 'daily' | 'weekly' | 'monthly' | 'yearly';
export type RecurringType = 'expense' | 'income';

export type RecurringItem = {
  id: string;
  userId: string;
  accountId: string | null;
  type: RecurringType;
  amount: string;
  categoryId: number;
  categoryName: string;
  categoryLabel: string;
  accountName: string | null;
  description: string;
  frequency: RecurringFrequency;
  interval: number;
  isActive: boolean;
  startDate: string;
  endDate: string | null;
  lastGenerated: string | null;
  nextDue: string | null;
};

export type RecurringListResponse = {
  data: RecurringItem[];
};

export type CreateRecurringParams = {
  type: RecurringType;
  amount: string;
  categoryId: number;
  description?: string;
  accountId?: string;
  frequency: RecurringFrequency;
  interval?: number;
  startDate: string;
  endDate?: string;
  isActive?: boolean;
};

export type UpdateRecurringParams = Partial<CreateRecurringParams> & {
  id: string;
};



export function toInputDate(d: Date): string {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(
    d.getDate(),
  ).padStart(2, '0')}`;
}

export { formatIDR, formatDate } from '../../core/utils/format';
