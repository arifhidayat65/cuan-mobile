import { useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '@/core/http';

function extractError(error: unknown, fallback: string): Error {
  const e = error as { value?: { message?: string }; message?: string };
  return new Error(e?.value?.message || e?.message || fallback);
}

export type RolloverItem = {
  categoryId: number;
  amount: string;
  created: boolean;
};

export type RolloverResult = {
  data: RolloverItem[];
  fromMonth: string;
  toMonth: string;
};

export function useRolloverBudgetMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async ({ fromMonth, toMonth }: { fromMonth: string; toMonth: string }) => {
      const { data, error } = await api.api.budgets.rollover.post({ fromMonth, toMonth });
      if (error) throw extractError(error, 'Failed to rollover budgets');
      return data as RolloverResult;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['budgets'] });
    },
  });
}
