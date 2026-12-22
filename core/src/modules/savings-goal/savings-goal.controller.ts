import Elysia, { t } from 'elysia';
import { BadRequestError, NotFoundError } from '@/lib/error';
import { logger } from '@/middleware/logger';
import { authGuard } from '../auth/auth-guard';
import {
  AddFundsRequestDto,
  CreateSavingsGoalRequestDto,
  SavingsGoalResponseDto,
  UpdateSavingsGoalRequestDto,
} from './savings-goal.dto';
import { savingsGoalService } from './savings-goal.service';
import { isValidAmountString } from './savings-goal.types';

function parseDate(value: string, field: string): Date {
  const d = new Date(value);
  if (Number.isNaN(d.getTime())) {
    throw new BadRequestError(`Invalid ${field}. Expected ISO 8601 date string.`);
  }
  return d;
}

export const savingsGoalController = new Elysia({ prefix: '/api/savings-goals' })
  .use(authGuard)
  .get(
    '/',
    async ({ user }) => {
      const data = await savingsGoalService.list(user.id);
      return { data };
    },
    {
      auth: true,
      response: t.Object({ data: t.Array(SavingsGoalResponseDto) }),
      detail: { tags: ['SavingsGoal'] },
    },
  )
  .post(
    '/',
    async ({ user, body, set }) => {
      if (!isValidAmountString(body.targetAmount)) {
        throw new BadRequestError('Invalid targetAmount. Must be a positive number.');
      }
      const deadline = body.deadline ? parseDate(body.deadline, 'deadline') : null;

      logger.info({ event: 'create_savings_goal', name: body.name }, 'creating savings goal');
      const created = await savingsGoalService.create({
        userId: user.id,
        name: body.name,
        targetAmount: body.targetAmount,
        deadline,
        icon: body.icon,
        color: body.color,
      });

      set.status = 201;
      return { data: created };
    },
    {
      auth: true,
      body: CreateSavingsGoalRequestDto,
      detail: { tags: ['SavingsGoal'] },
    },
  )
  .get(
    '/:id',
    async ({ user, params: { id } }) => {
      const data = await savingsGoalService.getById(id, user.id);
      if (!data) {
        throw new NotFoundError('Savings goal not found');
      }
      return { data };
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      detail: { tags: ['SavingsGoal'] },
    },
  )
  .patch(
    '/:id',
    async ({ user, params: { id }, body }) => {
      const existing = await savingsGoalService.getById(id, user.id);
      if (!existing) {
        throw new NotFoundError('Savings goal not found');
      }
      if (body.targetAmount !== undefined && !isValidAmountString(body.targetAmount)) {
        throw new BadRequestError('Invalid targetAmount. Must be a positive number.');
      }

      const patch: Parameters<typeof savingsGoalService.update>[2] = {};
      if (body.name !== undefined) patch.name = body.name;
      if (body.targetAmount !== undefined) patch.targetAmount = body.targetAmount;
      if (body.deadline !== undefined)
        patch.deadline = body.deadline ? parseDate(body.deadline, 'deadline') : null;
      if (body.icon !== undefined) patch.icon = body.icon;
      if (body.color !== undefined) patch.color = body.color;
      if (body.isCompleted !== undefined) patch.isCompleted = body.isCompleted;

      const updated = await savingsGoalService.update(id, user.id, patch);
      if (!updated) {
        throw new NotFoundError('Savings goal not found');
      }
      return { data: updated };
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      body: UpdateSavingsGoalRequestDto,
      detail: { tags: ['SavingsGoal'] },
    },
  )
  .post(
    '/:id/add-funds',
    async ({ user, params: { id }, body }) => {
      if (!isValidAmountString(body.amount)) {
        throw new BadRequestError('Invalid amount. Must be a positive number.');
      }
      logger.info({ event: 'add_funds', goalId: id, amount: body.amount }, 'adding funds to goal');
      const updated = await savingsGoalService.addFunds(id, user.id, body.amount);
      if (!updated) {
        throw new NotFoundError('Savings goal not found');
      }
      return { data: updated };
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      body: AddFundsRequestDto,
      detail: { tags: ['SavingsGoal'] },
    },
  )
  .delete(
    '/:id',
    async ({ user, params: { id }, set }) => {
      logger.info({ event: 'delete_savings_goal', goalId: id }, 'deleting savings goal');
      const deleted = await savingsGoalService.delete(id, user.id);
      if (!deleted) {
        throw new NotFoundError('Savings goal not found');
      }
      set.status = 204;
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      detail: { tags: ['SavingsGoal'] },
    },
  );
