import Elysia from 'elysia';
import { logger } from '@/middleware/logger';
import { authGuard } from '../auth/auth-guard';
import { ScanReceiptRequestDto, ScanReceiptResponseDto } from './receipt-scan.dto';
import { receiptScanService } from './receipt-scan.service';

export const receiptScanController = new Elysia({ prefix: '/api/receipt-scan' })
  .use(authGuard)
  .post(
    '/',
    async ({ user, body }) => {
      logger.info(
        { event: 'scan_receipt', mimeType: body.mimeType },
        'scanning receipt image into a transaction draft',
      );
      const draft = await receiptScanService.scanReceiptImage(user.id, body);
      return { data: draft };
    },
    {
      auth: true,
      body: ScanReceiptRequestDto,
      response: ScanReceiptResponseDto,
      detail: { tags: ['Receipt Scan'] },
    },
  );
