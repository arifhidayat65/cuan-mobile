import { useQuery } from '@tanstack/react-query';
import { api } from '@/core/http';
import type { BudgetListResponse } from '../types';

export function useGetBudgetListQuery(month: string) {
  return useQuery<BudgetListResponse>({
    queryKey: ['budgets', month],
    queryFn: async () => {
      const res = await api.api.budgets.get({ query: { month } });
      if (res.error) throw new Error('Failed to fetch budgets');
      return res.data as BudgetListResponse;
    },
  });
}
