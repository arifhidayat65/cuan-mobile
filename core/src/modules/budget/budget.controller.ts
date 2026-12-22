import { and, eq, isNull, or } from 'drizzle-orm';
import Elysia, { t } from 'elysia';
import { db } from '@/db';
import { BadRequestError, NotFoundError } from '@/lib/error';
import { logger } from '@/middleware/logger';
import { categories } from '@/modules/category/category.schema';
import { authGuard } from '../auth/auth-guard';
import {
  BudgetListQueryDto,
  BudgetProgressDto,
  CreateBudgetRequestDto,
  RolloverBudgetRequestDto,
  RolloverBudgetResponseDto,
  UpdateBudgetRequestDto,
} from './budget.dto';
import { budgetService } from './budget.service';
import { isValidAmountString, isValidMonthString, toMonthString } from './budget.types';

export const budgetController = new Elysia({ prefix: '/api/budgets' })
  .use(authGuard)
  .get(
    '/',
    async ({ user, query }) => {
      const month = query.month ?? toMonthString();
      if (!isValidMonthString(month)) {
        throw new BadRequestError('Invalid month format. Expected YYYY-MM.');
      }
      logger.info({ event: 'get_budgets', month }, 'fetching budgets with progress');
      const data = await budgetService.listWithProgress(user.id, month);
      return { data, month };
    },
    {
      auth: true,
      query: BudgetListQueryDto,
      response: t.Object({
        data: t.Array(BudgetProgressDto),
        month: t.String(),
      }),
      detail: { tags: ['Budget'] },
    },
  )
  .post(
    '/',
    async ({ user, body, set }) => {
      if (!isValidMonthString(body.month)) {
        throw new BadRequestError('Invalid month format. Expected YYYY-MM.');
      }
      if (!isValidAmountString(body.amount)) {
        throw new BadRequestError('Invalid amount. Must be a positive number.');
      }

      const category = await db.query.categories.findFirst({
        where: and(
          eq(categories.id, body.categoryId),
          or(eq(categories.userId, user.id), isNull(categories.userId)),
        ),
      });
      if (!category) {
        throw new BadRequestError('Category not found');
      }

      const existing = await budgetService.getByCategoryAndMonth(
        user.id,
        body.categoryId,
        body.month,
      );
      if (existing) {
        throw new BadRequestError(`Budget for '${category.label}' in ${body.month} already exists`);
      }

      logger.info(
        { event: 'create_budget', categoryId: body.categoryId, month: body.month },
        'creating budget',
      );
      const created = await budgetService.create({
        userId: user.id,
        categoryId: body.categoryId,
        amount: body.amount,
        month: body.month,
      });

      set.status = 201;
      return { data: created };
    },
    {
      auth: true,
      body: CreateBudgetRequestDto,
      detail: { tags: ['Budget'] },
    },
  )
  .post(
    '/rollover',
    async ({ user, body }) => {
      if (!isValidMonthString(body.fromMonth) || !isValidMonthString(body.toMonth)) {
        throw new BadRequestError('Invalid month format. Expected YYYY-MM.');
      }
      if (body.fromMonth === body.toMonth) {
        throw new BadRequestError('fromMonth and toMonth must be different.');
      }

      logger.info(
        { event: 'rollover_budgets', fromMonth: body.fromMonth, toMonth: body.toMonth },
        'rolling over unspent budgets',
      );
      const data = await budgetService.rollover(user.id, body.fromMonth, body.toMonth);
      return { data, fromMonth: body.fromMonth, toMonth: body.toMonth };
    },
    {
      auth: true,
      body: RolloverBudgetRequestDto,
      response: RolloverBudgetResponseDto,
      detail: { tags: ['Budget'] },
    },
  )
  .patch(
    '/:id',
    async ({ user, params: { id }, body }) => {
      const existing = await budgetService.getById(id, user.id);
      if (!existing) {
        throw new NotFoundError('Budget not found');
      }

      if (body.month !== undefined && !isValidMonthString(body.month)) {
        throw new BadRequestError('Invalid month format. Expected YYYY-MM.');
      }
      if (body.amount !== undefined && !isValidAmountString(body.amount)) {
        throw new BadRequestError('Invalid amount. Must be a positive number.');
      }

      const targetMonth = body.month ?? existing.month;
      if (targetMonth !== existing.month) {
        const conflict = await budgetService.getByCategoryAndMonth(
          user.id,
          existing.categoryId,
          targetMonth,
        );
        if (conflict) {
          throw new BadRequestError(`Budget for this category in ${targetMonth} already exists`);
        }
      }

      logger.info({ event: 'update_budget', budgetId: id }, 'updating budget');
      const updated = await budgetService.update(id, user.id, {
        amount: body.amount,
        month: body.month,
      });
      if (!updated) {
        throw new NotFoundError('Budget not found');
      }
      return { data: updated };
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      body: UpdateBudgetRequestDto,
      detail: { tags: ['Budget'] },
    },
  )
  .delete(
    '/:id',
    async ({ user, params: { id }, set }) => {
      logger.info({ event: 'delete_budget', budgetId: id }, 'deleting budget');
      const deleted = await budgetService.delete(id, user.id);
      if (!deleted) {
        throw new NotFoundError('Budget not found');
      }
      set.status = 204;
    },
    {
      auth: true,
      params: t.Object({ id: t.String() }),
      detail: { tags: ['Budget'] },
    },
  );
