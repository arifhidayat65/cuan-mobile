import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query';
import { api } from '@/core/http';
import type {
  CreateSavingsGoalParams,
  SavingsGoalListResponse,
  UpdateSavingsGoalParams,
} from '../types';

function extractError(error: unknown, fallback: string): Error {
  const e = error as { value?: { message?: string }; message?: string };
  return new Error(e?.value?.message || e?.message || fallback);
}

export function useGetSavingsGoalListQuery() {
  return useQuery<SavingsGoalListResponse>({
    queryKey: ['savings-goals'],
    queryFn: async () => {
      const res = await api.api['savings-goals'].get();
      if (res.error) throw new Error('Failed to fetch savings goals');
      return res.data as SavingsGoalListResponse;
    },
  });
}

export function useCreateSavingsGoalMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (params: CreateSavingsGoalParams) => {
      const { data, error } = await api.api['savings-goals'].post(params);
      if (error) throw extractError(error, 'Failed to create savings goal');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['savings-goals'] });
    },
  });
}

export function useUpdateSavingsGoalMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async ({ id, ...params }: UpdateSavingsGoalParams) => {
      const { data, error } = await api.api['savings-goals']({ id }).patch(params);
      if (error) throw extractError(error, 'Failed to update savings goal');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['savings-goals'] });
    },
  });
}

export function useDeleteSavingsGoalMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async (id: string) => {
      const { error } = await api.api['savings-goals']({ id }).delete();
      if (error) throw extractError(error, 'Failed to delete savings goal');
      return true;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['savings-goals'] });
    },
  });
}

export function useAddFundsMutation() {
  const queryClient = useQueryClient();
  return useMutation({
    mutationFn: async ({ id, amount }: { id: string; amount: string }) => {
      const { data, error } = await api.api['savings-goals']({ id })['add-funds'].post({
        amount,
      });
      if (error) throw extractError(error, 'Failed to add funds');
      return data;
    },
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ['savings-goals'] });
    },
  });
}
