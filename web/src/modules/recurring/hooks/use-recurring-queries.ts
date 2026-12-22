import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '@/core/http';
import type {
  CreateRecurringParams,
  RecurringListResponse,
  UpdateRecurringParams,
} from '../types';

function extractError(error: unknown, fallback: string): Error {
  const e = error as { value?: { message?: string }; message?: string };
  return new Error(e?.value?.message || e?.message || fallback);
}

export function useGetRecurringListQuery() {
  return useQuery<RecurringListResponse>({
    queryKey: ['recurring'],
    queryFn: async () => {
      const res = await api.api.recurring.get();
      if (res.error) throw new Error('Failed to fetch recurring transactions');
      return res.data as RecurringListResponse;
    },
  });
}

export function useCreateRecurringMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (params: CreateRecurringParams) => {
      const { data, error } = await api.api.recurring.post(params);
      if (error) throw extractError(error, 'Failed to create recurring transaction');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['recurring'] });
    },
  });
}

export function useUpdateRecurringMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async ({ id, ...params }: UpdateRecurringParams) => {
      const { data, error } = await api.api.recurring({ id }).patch(params);
      if (error) throw extractError(error, 'Failed to update recurring transaction');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['recurring'] });
    },
  });
}

export function useDeleteRecurringMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (id: string) => {
      const { error } = await api.api.recurring({ id }).delete();
      if (error) throw extractError(error, 'Failed to delete recurring transaction');
      return true;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['recurring'] });
    },
  });
}

export function useGenerateRecurringMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async () => {
      const { data, error } = await api.api.recurring.generate.post();
      if (error) throw extractError(error, 'Failed to generate transactions');
      return data as { generated: number; transactionIds: string[] };
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['recurring'] });
      queryClient.invalidateQueries({ queryKey: ['transactions'] });
      queryClient.invalidateQueries({ queryKey: ['dashboard'] });
    },
  });
}
