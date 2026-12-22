import { generateText } from 'ai';
import { getVisionLanguageModel, getVisionModelName } from '@/lib/ai-provider';
import { AppError } from '@/lib/error';
import { logger } from '@/lib/logger';
import { metrics } from '@/lib/metrics';
import { categoryService } from '../category/category.service';
import { buildReceiptDraft, extractJsonObject, validateReceiptImage } from './receipt-scan.parser';
import { buildReceiptScanPrompt } from './receipt-scan.prompt';
import type { ReceiptDraft, ScanReceiptInput } from './receipt-scan.types';

/**
 * Scans a receipt image with the vision model and returns an editable
 * transaction draft. Nothing is persisted here — the client confirms the
 * draft and saves it through the regular transaction endpoint.
 */
async function scanReceiptImage(userId: string, input: ScanReceiptInput): Promise<ReceiptDraft> {
  const imageBase64 = validateReceiptImage(input.imageBase64, input.mimeType);

  const categories = await categoryService.getUserCategories(userId);
  const prompt = buildReceiptScanPrompt(categories);

  const start = performance.now();
  let text: string;
  try {
    const result = await generateText({
      model: getVisionLanguageModel(),
      messages: [
        {
          role: 'user',
          content: [
            { type: 'text', text: prompt },
            { type: 'image', image: imageBase64 },
          ],
        },
      ],
    });
    text = result.text;
    metrics.recordAiGeneration({
      model: getVisionModelName(),
      inputTokens: result.usage?.inputTokens ?? 0,
      outputTokens: result.usage?.outputTokens ?? 0,
      totalTokens:
        result.usage?.totalTokens ??
        (result.usage?.inputTokens ?? 0) + (result.usage?.outputTokens ?? 0),
      durationMs: Math.round(performance.now() - start),
    });
  } catch (err) {
    logger.error({ event: 'receipt_scan_ai_failed', userId, err }, 'vision model call failed');
    throw new AppError(
      502,
      'Layanan AI gagal memproses gambar. Coba lagi beberapa saat.',
      'AI_PROVIDER_ERROR',
    );
  }

  const raw = extractJsonObject(text);
  const draft = buildReceiptDraft(raw, categories);
  logger.info(
    { event: 'receipt_scan_success', userId, amount: draft.amount, items: draft.items.length },
    'receipt scanned into transaction draft',
  );
  return draft;
}

export const receiptScanService = { scanReceiptImage };
