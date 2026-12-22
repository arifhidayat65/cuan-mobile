export type SavingsGoal = {
  id: string;
  userId: string;
  name: string;
  targetAmount: string;
  currentAmount: string;
  deadline: string | null;
  icon: string | null;
  color: string | null;
  isCompleted: boolean;
  progress: number;
  remaining: string;
};

export type SavingsGoalListResponse = {
  data: SavingsGoal[];
};

export type CreateSavingsGoalParams = {
  name: string;
  targetAmount: string;
  deadline?: string;
  icon?: string;
  color?: string;
};

export type UpdateSavingsGoalParams = Partial<CreateSavingsGoalParams> & {
  id: string;
};



export function toInputDate(d: Date): string {
  return `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(
    d.getDate(),
  ).padStart(2, '0')}`;
}

export function daysLeft(deadline: string | null): number | null {
  if (!deadline) return null;
  const d = new Date(deadline);
  if (Number.isNaN(d.getTime())) return null;
  const now = new Date();
  now.setHours(0, 0, 0, 0);
  d.setHours(0, 0, 0, 0);
  return Math.ceil((d.getTime() - now.getTime()) / 86400000);
}

export { formatIDR, formatDate } from '../../core/utils/format';
