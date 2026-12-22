import Elysia, { t } from 'elysia';
import { BadRequestError, NotFoundError } from '@/lib/error';
import { logger } from '@/middleware/logger';
import { authGuard } from '../auth/auth-guard';
import {
  CreateRecurringRequestDto,
  GenerateRecurringResponseDto,
  RecurringResponseDto,
  UpdateRecurringRequestDto,
} from './recurring.dto';
import { recurringService } from './recurring.service';
import { isValidAmountString, isValidFrequency } from './recurring.types';

function parseDate(value: string, field: string): Date {
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) {
    throw new BadRequestError(`Invalid ${field}. Expected ISO 8601 date string.`);
  }
  return d;
}

export const recurringController = new Elysia({ prefix: '/api/recurring' })
  .use(authGuard)
  .get(
    '/',
    async ({ user }) => {
      const data = await recurringService.list(user.id);
      return { data };
    },
    {
      auth: true,
      response: t.Object({ data: t.Array(RecurringResponseDto) }),
      detail: { tags: ['Recurring'] },
    },
  )
  .post(
    '/generate',
    async ({ user }) => {
      logger.info({ event: 'generate_recurring', userId: user.id }, 'generating due recurring');
      const result = await recurringService.generateDue(user.id);
      return result;
    },
    {
      auth: true,
      response: GenerateRecurringResponseDto,
      detail: { tags: ['Recurring'] },
    },
  )
  .post(
    '/',
    async ({ user, body, set }) => {
      if (!isValidAmountString(body.amount)) {
        throw new BadRequestError('Invalid amount. Must be a positive number.');
      }
      if (!isValidFrequency(body.frequency)) {
        throw new BadRequestError('Invalid frequency. Expected daily|weekly|monthly|yearly.');
      }
      const startDate = parseDate(body.startDate, 'startDate');
      const endDate = body.endDate ? parseDate(body.endDate, 'endDate') : null;
      if (endDate && endDate.getTime() < startDate.getTime()) {
        throw new BadRequestError('endDate must be after startDate.');
      }

      const category = await recurringService.resolveCategory(user.id, body.categoryId);
      if (!category) {
        throw new BadRequestError('Category not found');
      }
      if (body.accountId) {
        const account = await recurringService.resolveAccount(user.id, body.accountId);
        if (!account) {
          throw new BadRequestError('Financial account not found');
        }
      }

      logger.info(
        { event: 'create_recurring', categoryId: body.categoryId, frequency: body.frequency },
        'creating recurring transaction',
      );
      const created = await recurringService.create({
        userId: user.id,
        type: body.type,
        amount: body.amount,
        categoryId: body.categoryId,
        description: body.description,
        accountId: body.accountId,
        frequency: body.frequency,
        interval: body.interval,
        startDate,
        endDate,
        isActive: body.isActive,
      });

      set.status = 201;
      return { data: created };
    },
    {
      auth: true,
      body: CreateRecurringRequestDto,
      detail: { tags: ['Recurring'] },
    },
  )
  .get(
    '/:id',
    async ({ user, params: { id } }) => {
      const data = await recurringService.getById(id, user.id);
      if (!data) {
        throw new NotFoundError('Recurring transaction not found');
      }
      return { data };
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      detail: { tags: ['Recurring'] },
    },
  )
  .patch(
    '/:id',
    async ({ user, params: { id }, body }) => {
      const existing = await recurringService.getById(id, user.id);
      if (!existing) {
        throw new NotFoundError('Recurring transaction not found');
      }

      if (body.amount !== undefined && !isValidAmountString(body.amount)) {
        throw new BadRequestError('Invalid amount. Must be a positive number.');
      }
      if (body.frequency !== undefined && !isValidFrequency(body.frequency)) {
        throw new BadRequestError('Invalid frequency. Expected daily|weekly|monthly|yearly.');
      }

      const patch: Parameters<typeof recurringService.update>[2] = {};
      if (body.type !== undefined) patch.type = body.type;
      if (body.amount !== undefined) patch.amount = body.amount;
      if (body.categoryId !== undefined) {
        const category = await recurringService.resolveCategory(user.id, body.categoryId);
        if (!category) throw new BadRequestError('Category not found');
        patch.categoryId = body.categoryId;
      }
      if (body.description !== undefined) patch.description = body.description;
      if (body.accountId !== undefined) {
        if (body.accountId) {
          const account = await recurringService.resolveAccount(user.id, body.accountId);
          if (!account) throw new BadRequestError('Financial account not found');
        }
        patch.accountId = body.accountId;
      }
      if (body.frequency !== undefined) patch.frequency = body.frequency;
      if (body.interval !== undefined) patch.interval = body.interval;
      if (body.startDate !== undefined) patch.startDate = parseDate(body.startDate, 'startDate');
      if (body.endDate !== undefined)
        patch.endDate = body.endDate ? parseDate(body.endDate, 'endDate') : null;
      if (body.isActive !== undefined) patch.isActive = body.isActive;

      const newStart = patch.startDate ?? new Date(existing.startDate);
      const newEnd =
        patch.endDate !== undefined
          ? patch.endDate
          : existing.endDate
            ? new Date(existing.endDate)
            : null;
      if (newEnd && newEnd.getTime() < newStart.getTime()) {
        throw new BadRequestError('endDate must be after startDate.');
      }

      logger.info({ event: 'update_recurring', recurringId: id }, 'updating recurring transaction');
      const updated = await recurringService.update(id, user.id, patch);
      if (!updated) {
        throw new NotFoundError('Recurring transaction not found');
      }
      return { data: updated };
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      body: UpdateRecurringRequestDto,
      detail: { tags: ['Recurring'] },
    },
  )
  .delete(
    '/:id',
    async ({ user, params: { id }, set }) => {
      logger.info({ event: 'delete_recurring', recurringId: id }, 'deleting recurring transaction');
      const deleted = await recurringService.delete(id, user.id);
      if (!deleted) {
        throw new NotFoundError('Recurring transaction not found');
      }
      set.status = 204;
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      detail: { tags: ['Recurring'] },
    },
  );
