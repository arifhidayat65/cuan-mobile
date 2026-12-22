import { useQuery } from '@tanstack/react-query';
import { api } from '@/core/http';

export type HealthScoreData = {
  month: string;
  score: number;
  grade: 'A' | 'B' | 'C' | 'D';
  totalIncome: number;
  totalExpense: number;
  savings: number;
  savingsRate: number;
  budgetAdherence: number;
  consistency: number;
  tips: string[];
};

export function useHealthScoreQuery(month: string) {
  return useQuery<{ data: HealthScoreData }>({
    queryKey: ['health-score', month],
    queryFn: async () => {
      const res = await api.api.insights['health-score'].get({ query: { month } });
      if (res.error) throw new Error('Failed to fetch health score');
      return res.data as { data: HealthScoreData };
    },
  });
}
