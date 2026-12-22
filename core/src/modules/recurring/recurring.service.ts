import { and, eq, isNull, or } from 'drizzle-orm';
import { db } from '@/db';
import { categories } from '@/modules/category/category.schema';
import { financialAccounts } from '@/modules/financial-account/financial-account.schema';
import { transactionService } from '@/modules/transaction/transaction.service';
import { recurringTransactions } from './recurring.schema';
import {
  addFrequency,
  isDue,
  nextDueDate,
  type RecurringFrequency,
  type RecurringSummary,
} from './recurring.types';

function toSummary(
  row: typeof recurringTransactions.$inferSelect,
  category: { name: string; label: string } | null,
  accountName: string | null,
): RecurringSummary {
  const startDate = row.startDate;
  const lastGenerated = row.lastGenerated;
  const endDate = row.endDate;
  const nextDue =
    row.isActive && (!endDate || endDate.getTime() > Date.now())
      ? nextDueDate(startDate, lastGenerated, row.frequency, row.interval)
      : null;
  return {
    id: row.id,
    userId: row.userId,
    accountId: row.accountId,
    type: row.type,
    amount: row.amount,
    categoryId: row.categoryId,
    categoryName: category?.name ?? '',
    categoryLabel: category?.label ?? '',
    accountName,
    description: row.description,
    frequency: row.frequency,
    interval: row.interval,
    isActive: row.isActive,
    startDate: startDate.toISOString(),
    endDate: endDate ? endDate.toISOString() : null,
    lastGenerated: lastGenerated ? lastGenerated.toISOString() : null,
    nextDue: nextDue ? nextDue.toISOString() : null,
  };
}

export class RecurringService {
  async list(userId: string): Promise<RecurringSummary[]> {
    const rows = await db.query.recurringTransactions.findMany({
      where: eq(recurringTransactions.userId, userId),
      with: { category: true, financialAccount: true },
      orderBy: (rt, { desc }) => [desc(rt.createdAt)],
    });
    return rows.map(r =>
      toSummary(r, r.category, r.financialAccount ? r.financialAccount.name : null),
    );
  }

  async getById(id: string, userId: string): Promise<RecurringSummary | null> {
    const row = await db.query.recurringTransactions.findFirst({
      where: and(eq(recurringTransactions.id, id), eq(recurringTransactions.userId, userId)),
      with: { category: true, financialAccount: true },
    });
    if (!row) return null;
    return toSummary(row, row.category, row.financialAccount ? row.financialAccount.name : null);
  }

  async create(data: {
    userId: string;
    type: 'expense' | 'income';
    amount: string;
    categoryId: number;
    description?: string;
    accountId?: string;
    frequency: RecurringFrequency;
    interval?: number;
    startDate: Date;
    endDate?: Date | null;
    isActive?: boolean;
  }): Promise<RecurringSummary> {
    const [created] = await db
      .insert(recurringTransactions)
      .values({
        userId: data.userId,
        type: data.type,
        amount: data.amount,
        categoryId: data.categoryId,
        description: data.description ?? '',
        accountId: data.accountId ?? null,
        frequency: data.frequency,
        interval: data.interval ?? 1,
        startDate: data.startDate,
        endDate: data.endDate ?? null,
        isActive: data.isActive ?? true,
      })
      .returning();
    const found = await this.getById(created.id, data.userId);
    if (!found) throw new Error('Failed to load created recurring transaction');
    return found;
  }

  async update(
    id: string,
    userId: string,
    data: Partial<{
      type: 'expense' | 'income';
      amount: string;
      categoryId: number;
      description: string;
      accountId: string | null;
      frequency: RecurringFrequency;
      interval: number;
      startDate: Date;
      endDate: Date | null;
      isActive: boolean;
    }>,
  ): Promise<RecurringSummary | null> {
    const [updated] = await db
      .update(recurringTransactions)
      .set(data)
      .where(and(eq(recurringTransactions.id, id), eq(recurringTransactions.userId, userId)))
      .returning();
    if (!updated) return null;
    return this.getById(id, userId);
  }

  async delete(id: string, userId: string) {
    const [deleted] = await db
      .delete(recurringTransactions)
      .where(and(eq(recurringTransactions.id, id), eq(recurringTransactions.userId, userId)))
      .returning();
    return deleted;
  }

  /**
   * Generate transactions for all due recurring schedules.
   * Each due occurrence creates one transaction dated at its scheduled time;
   * lastGenerated advances to the most recent generated occurrence.
   */
  async generateDue(
    userId: string,
    now: Date = new Date(),
  ): Promise<{ generated: number; transactionIds: string[] }> {
    const rows = await db.query.recurringTransactions.findMany({
      where: and(
        eq(recurringTransactions.userId, userId),
        eq(recurringTransactions.isActive, true),
      ),
    });

    const transactionIds: string[] = [];
    for (const row of rows) {
      if (!isDue(row.startDate, row.lastGenerated, row.frequency, row.interval, row.endDate, now)) {
        continue;
      }

      // Walk every missed occurrence from the anchor up to now.
      let dueDate = row.lastGenerated
        ? addFrequency(row.lastGenerated, row.frequency, row.interval)
        : row.startDate;
      let lastOk: Date | null = null;
      let guard = 0;
      while (dueDate.getTime() <= now.getTime() && guard < 4000) {
        if (row.endDate && dueDate.getTime() > row.endDate.getTime()) break;
        try {
          const created = await transactionService.create({
            userId,
            type: row.type,
            amount: Number(row.amount),
            currency: 'IDR',
            categoryId: row.categoryId,
            description: row.description || 'Recurring',
            date: dueDate,
            accountId: row.accountId ?? undefined,
          });
          transactionIds.push(created.id);
          lastOk = dueDate;
        } catch {
          // Skip failed occurrences (e.g. deleted category) but keep going.
          break;
        }
        dueDate = addFrequency(dueDate, row.frequency, row.interval);
        guard++;
      }

      if (lastOk) {
        await db
          .update(recurringTransactions)
          .set({ lastGenerated: lastOk })
          .where(eq(recurringTransactions.id, row.id));
      }
    }

    return { generated: transactionIds.length, transactionIds };
  }

  /** Validate that an account belongs to the user (null = no account). */
  async resolveAccount(userId: string, accountId?: string | null) {
    if (!accountId) return null;
    const acct = await db.query.financialAccounts.findFirst({
      where: and(eq(financialAccounts.id, accountId), eq(financialAccounts.userId, userId)),
    });
    return acct;
  }

  /** Validate that a category is visible to the user (own or global). */
  async resolveCategory(userId: string, categoryId: number) {
    return db.query.categories.findFirst({
      where: and(
        eq(categories.id, categoryId),
        or(eq(categories.userId, userId), isNull(categories.userId)),
      ),
    });
  }

  /** Distinct user IDs that have at least one active recurring schedule. */
  async usersWithActiveSchedules(): Promise<string[]> {
    const rows = await db
      .selectDistinct({ userId: recurringTransactions.userId })
      .from(recurringTransactions)
      .where(eq(recurringTransactions.isActive, true));
    return rows.map(r => r.userId);
  }
}

export const recurringService = new RecurringService();
