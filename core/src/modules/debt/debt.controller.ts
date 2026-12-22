import Elysia, { t } from 'elysia';
import { BadRequestError, NotFoundError } from '@/lib/error';
import { logger } from '@/middleware/logger';
import { authGuard } from '../auth/auth-guard';
import {
  CreateDebtRequestDto,
  DebtListQueryDto,
  DebtResponseDto,
  PayDebtRequestDto,
  UpdateDebtRequestDto,
} from './debt.dto';
import { debtService } from './debt.service';
import { isValidAmountString, isValidDebtType } from './debt.types';

function parseDate(value: string, field: string): Date {
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) {
    throw new BadRequestError(`Invalid ${field}. Expected ISO 8601 date string.`);
  }
  return d;
}

export const debtController = new Elysia({ prefix: '/api/debts' })
  .use(authGuard)
  .get(
    '/',
    async ({ user, query }) => {
      const data = await debtService.list(user.id, query.type);
      return { data };
    },
    {
      auth: true,
      query: DebtListQueryDto,
      response: t.Object({ data: t.Array(DebtResponseDto) }),
      detail: { tags: ['Debt'] },
    },
  )
  .post(
    '/',
    async ({ user, body, set }) => {
      if (!isValidDebtType(body.type)) {
        throw new BadRequestError('Invalid type. Expected hutang|piutang.');
      }
      if (!isValidAmountString(body.amount)) {
        throw new BadRequestError('Invalid amount. Must be a positive number.');
      }
      const dueDate = body.dueDate ? parseDate(body.dueDate, 'dueDate') : null;

      logger.info(
        { event: 'create_debt', type: body.type, personName: body.personName },
        'creating debt record',
      );
      const created = await debtService.create({
        userId: user.id,
        type: body.type,
        personName: body.personName,
        amount: body.amount,
        description: body.description,
        dueDate,
      });

      set.status = 201;
      return { data: created };
    },
    {
      auth: true,
      body: CreateDebtRequestDto,
      detail: { tags: ['Debt'] },
    },
  )
  .get(
    '/:id',
    async ({ user, params: { id } }) => {
      const data = await debtService.getById(id, user.id);
      if (!data) {
        throw new NotFoundError('Debt record not found');
      }
      return { data };
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      detail: { tags: ['Debt'] },
    },
  )
  .patch(
    '/:id',
    async ({ user, params: { id }, body }) => {
      const existing = await debtService.getById(id, user.id);
      if (!existing) {
        throw new NotFoundError('Debt record not found');
      }
      if (body.type !== undefined && !isValidDebtType(body.type)) {
        throw new BadRequestError('Invalid type. Expected hutang|piutang.');
      }
      if (body.amount !== undefined && !isValidAmountString(body.amount)) {
        throw new BadRequestError('Invalid amount. Must be a positive number.');
      }

      const patch: Parameters<typeof debtService.update>[2] = {};
      if (body.type !== undefined) patch.type = body.type;
      if (body.personName !== undefined) patch.personName = body.personName;
      if (body.amount !== undefined) patch.amount = body.amount;
      if (body.description !== undefined) patch.description = body.description;
      if (body.dueDate !== undefined)
        patch.dueDate = body.dueDate ? parseDate(body.dueDate, 'dueDate') : null;
      if (body.isSettled !== undefined) patch.isSettled = body.isSettled;

      const updated = await debtService.update(id, user.id, patch);
      if (!updated) {
        throw new NotFoundError('Debt record not found');
      }
      return { data: updated };
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      body: UpdateDebtRequestDto,
      detail: { tags: ['Debt'] },
    },
  )
  .post(
    '/:id/pay',
    async ({ user, params: { id }, body }) => {
      if (!isValidAmountString(body.amount)) {
        throw new BadRequestError('Invalid amount. Must be a positive number.');
      }
      logger.info({ event: 'pay_debt', debtId: id, amount: body.amount }, 'recording debt payment');
      const updated = await debtService.addPayment(id, user.id, body.amount);
      if (!updated) {
        throw new NotFoundError('Debt record not found');
      }
      return { data: updated };
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      body: PayDebtRequestDto,
      detail: { tags: ['Debt'] },
    },
  )
  .delete(
    '/:id',
    async ({ user, params: { id }, set }) => {
      logger.info({ event: 'delete_debt', debtId: id }, 'deleting debt record');
      const deleted = await debtService.delete(id, user.id);
      if (!deleted) {
        throw new NotFoundError('Debt record not found');
      }
      set.status = 204;
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      detail: { tags: ['Debt'] },
    },
  );
