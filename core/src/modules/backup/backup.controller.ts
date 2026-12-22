import { eq } from 'drizzle-orm';
import Elysia from 'elysia';
import { db } from '@/db';
import { logger } from '@/middleware/logger';
import { user as userTable } from '@/modules/auth/auth.schema';
import { budgets } from '@/modules/budget/budget.schema';
import { categories } from '@/modules/category/category.schema';
import { debts } from '@/modules/debt/debt.schema';
import { financialAccounts } from '@/modules/financial-account/financial-account.schema';
import { recurringTransactions } from '@/modules/recurring/recurring.schema';
import { savingsGoals } from '@/modules/savings-goal/savings-goal.schema';
import { transactions } from '@/modules/transaction/transaction.schema';
import { authGuard } from '../auth/auth-guard';

export const backupController = new Elysia({ prefix: '/api/backup' }).use(authGuard).get(
  '/export',
  async ({ user, set }) => {
    logger.info({ event: 'backup_export', userId: user.id }, 'exporting user data backup');

    const userId = user.id;
    const profile = await db.query.user.findFirst({
      where: eq(userTable.id, userId),
    });

    const [txs, accts, cats, bdgs, recs, goals, dbts] = await Promise.all([
      db.query.transactions.findMany({ where: eq(transactions.userId, userId) }),
      db.query.financialAccounts.findMany({ where: eq(financialAccounts.userId, userId) }),
      db.query.categories.findMany({ where: eq(categories.userId, userId) }),
      db.query.budgets.findMany({ where: eq(budgets.userId, userId) }),
      db.query.recurringTransactions.findMany({
        where: eq(recurringTransactions.userId, userId),
      }),
      db.query.savingsGoals.findMany({ where: eq(savingsGoals.userId, userId) }),
      db.query.debts.findMany({ where: eq(debts.userId, userId) }),
    ]);

    const exportedAt = new Date().toISOString();
    const stamp = exportedAt.slice(0, 10);
    set.headers['Content-Type'] = 'application/json';
    set.headers['Content-Disposition'] = `attachment; filename="cuan-backup-${stamp}.json"`;

    return {
      exportedAt,
      app: 'cuan',
      version: 1,
      profile: profile ? { id: profile.id, email: profile.email, name: profile.name } : null,
      transactions: txs,
      accounts: accts,
      categories: cats,
      budgets: bdgs,
      recurring: recs,
      savings_goals: goals,
      debts: dbts,
    };
  },
  {
    auth: true,
    detail: { tags: ['Backup'] },
  },
);
