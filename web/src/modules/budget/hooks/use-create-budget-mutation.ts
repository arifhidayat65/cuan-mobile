import { useMutation, useQueryClient } from '@tanstack/react-query';
import { api } from '@/core/http';

type CreateBudgetParams = {
  categoryId: number;
  amount: string;
  month: string;
};

function extractError(error: unknown, fallback: string): Error {
  const e = error as { value?: { message?: string }; message?: string };
  return new Error(e?.value?.message || e?.message || fallback);
}

export function useCreateBudgetMutation() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (params: CreateBudgetParams) => {
      const { data, error } = await api.api.budgets.post(params);
      if (error) throw extractError(error, 'Failed to create budget');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['budgets'] });
    },
  });
}

export function useUpdateBudgetMutation() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (params: { id: string; amount?: string; month?: string }) => {
      const { data, error } = await api.api
        .budgets({ id: params.id })
        .patch({ amount: params.amount, month: params.month });
      if (error) throw extractError(error, 'Failed to update budget');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['budgets'] });
    },
  });
}

export function useDeleteBudgetMutation() {
  const queryClient = useQueryClient();

  return useMutation({
    mutationFn: async (id: string) => {
      const { error } = await api.api.budgets({ id }).delete();
      if (error) throw extractError(error, 'Failed to delete budget');
      return true;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['budgets'] });
    },
  });
}
