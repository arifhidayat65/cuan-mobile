import { and, eq, isNull, or } from 'drizzle-orm';
import type { z } from 'zod';
import { db } from '@/db';
import { BadRequestError } from '@/lib/error';
import { logger } from '@/middleware/logger';
import { budgetService } from '@/modules/budget/budget.service';
import {
  isValidAmountString,
  isValidMonthString,
  toMonthString,
} from '@/modules/budget/budget.types';
import { categories } from '@/modules/category/category.schema';
import type { manageBudgetActionSchema } from '../chat.ai-schema';

type ManageBudgetAction = z.infer<typeof manageBudgetActionSchema>;

export async function handleManageBudget(
  args: {
    action: ManageBudgetAction;
    category?: string;
    amount?: number | string;
    month?: string;
  },
  userId: string,
  timezone: string = 'Asia/Jakarta',
) {
  logger.info({ event: 'handle_manage_budget', action: args.action }, 'processing budget action');

  const month = args.month ?? toMonthString(new Date(), timezone);
  if (!isValidMonthString(month)) {
    throw new BadRequestError('Invalid month format. Expected YYYY-MM.');
  }

  switch (args.action) {
    case 'set_budget':
      return setBudget(args, userId, month);
    case 'list_budgets':
      return listBudgets(userId, month);
    case 'check_budget':
      return checkBudget(args, userId, month);
    default:
      throw new BadRequestError('Sorry, budget action not recognized.');
  }
}

async function resolveCategory(categoryName: string, userId: string) {
  const category = await db.query.categories.findFirst({
    where: and(
      eq(categories.name, categoryName),
      or(eq(categories.userId, userId), isNull(categories.userId)),
    ),
  });
  if (!category) {
    throw new BadRequestError(
      `Category '${categoryName}' not found. Use manage_category to see available categories.`,
    );
  }
  return category;
}

async function setBudget(
  args: { category?: string; amount?: number | string },
  userId: string,
  month: string,
) {
  if (!args.category) {
    throw new BadRequestError('Please specify which category the budget is for.');
  }
  if (args.amount === undefined) {
    throw new BadRequestError('Please specify the budget amount.');
  }
  const amountStr = String(args.amount);
  if (!isValidAmountString(amountStr)) {
    throw new BadRequestError('Invalid amount. Must be a positive number.');
  }

  const category = await resolveCategory(args.category, userId);
  const existing = await budgetService.getByCategoryAndMonth(userId, category.id, month);

  if (existing) {
    const updated = await budgetService.update(existing.id, userId, { amount: amountStr });
    return {
      action: 'budget_updated',
      budget: updated,
      category: category.label,
      month,
    };
  }

  const created = await budgetService.create({
    userId,
    categoryId: category.id,
    amount: amountStr,
    month,
  });
  return {
    action: 'budget_created',
    budget: created,
    category: category.label,
    month,
  };
}

async function listBudgets(userId: string, month: string) {
  const budgets = await budgetService.listWithProgress(userId, month);
  return { action: 'budgets_listed', month, budgets };
}

async function checkBudget(args: { category?: string }, userId: string, month: string) {
  const budgets = await budgetService.listWithProgress(userId, month);
  if (args.category) {
    const category = await resolveCategory(args.category, userId);
    const found = budgets.find(b => b.categoryId === category.id);
    if (!found) {
      return {
        action: 'budget_checked',
        month,
        category: category.label,
        budget: null,
        message: `No budget set for '${category.label}' in ${month}.`,
      };
    }
    return { action: 'budget_checked', month, category: category.label, budget: found };
  }
  return { action: 'budget_checked', month, budgets };
}
