import { and, eq, gte, lt, sum } from 'drizzle-orm';
import { db } from '@/db';
import { BadRequestError } from '@/lib/error';
import { categories } from '@/modules/category/category.schema';
import { transactions } from '@/modules/transaction/transaction.schema';
import { budgets } from './budget.schema';
import { addDecimalAmount, type BudgetWithProgress, monthToRange } from './budget.types';

export class BudgetService {
  async list(userId: string, month: string) {
    return db
      .select({
        id: budgets.id,
        userId: budgets.userId,
        categoryId: budgets.categoryId,
        categoryName: categories.name,
        categoryLabel: categories.label,
        amount: budgets.amount,
        month: budgets.month,
      })
      .from(budgets)
      .innerJoin(categories, eq(budgets.categoryId, categories.id))
      .where(and(eq(budgets.userId, userId), eq(budgets.month, month)))
      .orderBy(categories.label);
  }

  async listWithProgress(userId: string, month: string): Promise<BudgetWithProgress[]> {
    const rows = await this.list(userId, month);
    const { start, end } = monthToRange(month);

    return Promise.all(
      rows.map(async row => {
        const [result] = await db
          .select({ total: sum(transactions.amount) })
          .from(transactions)
          .where(
            and(
              eq(transactions.userId, userId),
              eq(transactions.categoryId, row.categoryId),
              eq(transactions.type, 'expense'),
              gte(transactions.date, start),
              lt(transactions.date, end),
            ),
          );

        const spent = Number(result?.total ?? 0);
        const limit = Number(row.amount);
        const remaining = limit - spent;

        return {
          ...row,
          spent,
          remaining,
          percentUsed: limit > 0 ? (spent / limit) * 100 : 0,
          isOverBudget: spent > limit,
        };
      }),
    );
  }

  async getById(id: string, userId: string) {
    return db.query.budgets.findFirst({
      where: and(eq(budgets.id, id), eq(budgets.userId, userId)),
    });
  }

  async getByCategoryAndMonth(userId: string, categoryId: number, month: string) {
    return db.query.budgets.findFirst({
      where: and(
        eq(budgets.userId, userId),
        eq(budgets.categoryId, categoryId),
        eq(budgets.month, month),
      ),
    });
  }

  async create(data: { userId: string; categoryId: number; amount: string; month: string }) {
    // Budgets only make sense for expense categories — income categories
    // would always show Rp0 spent (spent sums expenses only).
    // Matches the frontend filter in budget-dialog.tsx.
    const rows = await db
      .select({ name: categories.name })
      .from(categories)
      .where(and(eq(categories.id, data.categoryId), eq(categories.userId, data.userId)))
      .limit(1);
    const name = rows[0]?.name ?? '';
    if (/gaji|salary|bonus|pendapatan|income|pemasukan|investasi|hadiah/i.test(name)) {
      throw new BadRequestError('Budget hanya bisa dibuat untuk kategori pengeluaran');
    }
    const [created] = await db.insert(budgets).values(data).returning();
    return created;
  }

  async update(id: string, userId: string, data: { amount?: string; month?: string }) {
    const [updated] = await db
      .update(budgets)
      .set(data)
      .where(and(eq(budgets.id, id), eq(budgets.userId, userId)))
      .returning();
    return updated;
  }

  async delete(id: string, userId: string) {
    const [deleted] = await db
      .delete(budgets)
      .where(and(eq(budgets.id, id), eq(budgets.userId, userId)))
      .returning();
    return deleted;
  }

  /**
   * Rollover unspent budget from one month to the next.
   * For every budget in fromMonth with remaining > 0, the next month's budget
   * for that category gets amount = original amount + remaining
   * (created fresh when none exists yet).
   */
  async rollover(
    userId: string,
    fromMonth: string,
    toMonth: string,
  ): Promise<Array<{ categoryId: number; amount: string; created: boolean }>> {
    const progress = await this.listWithProgress(userId, fromMonth);
    const rolled: Array<{ categoryId: number; amount: string; created: boolean }> = [];

    for (const b of progress) {
      if (b.remaining <= 0) continue;
      const newAmount = addDecimalAmount(b.amount, b.remaining);
      const existing = await this.getByCategoryAndMonth(userId, b.categoryId, toMonth);
      if (existing) {
        await this.update(existing.id, userId, { amount: newAmount });
        rolled.push({ categoryId: b.categoryId, amount: newAmount, created: false });
      } else {
        await this.create({ userId, categoryId: b.categoryId, amount: newAmount, month: toMonth });
        rolled.push({ categoryId: b.categoryId, amount: newAmount, created: true });
      }
    }

    return rolled;
  }
}

export const budgetService = new BudgetService();
