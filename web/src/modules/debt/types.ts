export type DebtType = 'hutang' | 'piutang';

export type Debt = {
  id: string;
  userId: string;
  type: DebtType;
  personName: string;
  amount: string;
  paidAmount: string;
  remaining: string;
  description: string;
  dueDate: string | null;
  isSettled: boolean;
  progress: number;
};

export type DebtListResponse = {
  data: Debt[];
};

export type CreateDebtParams = {
  type: DebtType;
  personName: string;
  amount: string;
  description?: string;
  dueDate?: string;
};

export type UpdateDebtParams = Partial<CreateDebtParams> & {
  id: string;
};



export function isOverdue(dueDate: string | null, settled: boolean): boolean {
  if (!dueDate || settled) return false;
  const d = new Date(dueDate);
  if (Number.isNaN(d.getTime())) return false;
  const now = new Date();
  now.setHours(0, 0, 0, 0);
  d.setHours(0, 0, 0, 0);
  return d.getTime() < now.getTime();
}

export { formatIDR, formatDate } from '../../core/utils/format';
