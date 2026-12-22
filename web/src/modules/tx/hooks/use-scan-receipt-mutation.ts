import { useMutation } from '@tanstack/react-query';
import { api } from '@/core/http';
import type { ReceiptScanDraft } from '../utils/receipt-scan';

export type ScanReceiptParams = {
  imageBase64: string;
  mimeType: string;
};

export function useScanReceiptMutation() {
  return useMutation({
    mutationFn: async (params: ScanReceiptParams): Promise<ReceiptScanDraft> => {
      const { data, error } = await api.api['receipt-scan'].post(params);
      if (error) {
        const value = error as {
          value?: { error?: string; message?: string };
          message?: string;
        };
        throw new Error(
          value.value?.error || value.value?.message || value.message || 'Failed to scan receipt',
        );
      }
      return (data as { data: ReceiptScanDraft }).data;
    },
  });
}
