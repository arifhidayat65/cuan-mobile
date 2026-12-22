import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '@/core/http';
import type { CreateDebtParams, DebtListResponse, DebtType, UpdateDebtParams } from '../types';

function extractError(error: unknown, fallback: string): Error {
  const e = error as { value?: { message?: string }; message?: string };
  return new Error(e?.value?.message || e?.message || fallback);
}

export function useGetDebtListQuery(type?: DebtType) {
  return useQuery<DebtListResponse>({
    queryKey: ['debts', type ?? 'all'],
    queryFn: async () => {
      const res = await api.api.debts.get({ query: type ? { type } : {} });
      if (res.error) throw new Error('Failed to fetch debts');
      return res.data as DebtListResponse;
    },
  });
}

export function useCreateDebtMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (params: CreateDebtParams) => {
      const { data, error } = await api.api.debts.post(params);
      if (error) throw extractError(error, 'Failed to create debt record');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['debts'] });
    },
  });
}

export function useUpdateDebtMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async ({ id, ...params }: UpdateDebtParams) => {
      const { data, error } = await api.api.debts({ id }).patch(params);
      if (error) throw extractError(error, 'Failed to update debt record');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['debts'] });
    },
  });
}

export function useDeleteDebtMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (id: string) => {
      const { error } = await api.api.debts({ id }).delete();
      if (error) throw extractError(error, 'Failed to delete debt record');
      return true;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['debts'] });
    },
  });
}

export function usePayDebtMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async ({ id, amount }: { id: string; amount: string }) => {
      const { data, error } = await api.api.debts({ id }).pay.post({ amount });
      if (error) throw extractError(error, 'Failed to record payment');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['debts'] });
    },
  });
}
