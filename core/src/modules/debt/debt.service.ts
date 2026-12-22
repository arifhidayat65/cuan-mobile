import { and, eq } from 'drizzle-orm';
import { db } from '@/db';
import { debts } from './debt.schema';
import { addDecimalStrings, type DebtSummary, type DebtType, toSummary } from './debt.types';

export class DebtService {
  async list(userId: string, type?: DebtType): Promise<DebtSummary[]> {
    const rows = await db.query.debts.findMany({
      where: type ? and(eq(debts.userId, userId), eq(debts.type, type)) : eq(debts.userId, userId),
      orderBy: (d, { desc }) => [desc(d.createdAt)],
    });
    return rows.map(toSummary);
  }

  async getById(id: string, userId: string): Promise<DebtSummary | null> {
    const row = await db.query.debts.findFirst({
      where: and(eq(debts.id, id), eq(debts.userId, userId)),
    });
    return row ? toSummary(row) : null;
  }

  async create(data: {
    userId: string;
    type: DebtType;
    personName: string;
    amount: string;
    description?: string;
    dueDate?: Date | null;
  }): Promise<DebtSummary> {
    const [created] = await db
      .insert(debts)
      .values({
        userId: data.userId,
        type: data.type,
        personName: data.personName,
        amount: data.amount,
        description: data.description ?? '',
        dueDate: data.dueDate ?? null,
      })
      .returning();
    const found = await this.getById(created.id, data.userId);
    if (!found) throw new Error('Failed to load created debt');
    return found;
  }

  async update(
    id: string,
    userId: string,
    data: Partial<{
      type: DebtType;
      personName: string;
      amount: string;
      description: string;
      dueDate: Date | null;
      isSettled: boolean;
    }>,
  ): Promise<DebtSummary | null> {
    const [updated] = await db
      .update(debts)
      .set(data)
      .where(and(eq(debts.id, id), eq(debts.userId, userId)))
      .returning();
    if (!updated) return null;
    return this.getById(id, userId);
  }

  async delete(id: string, userId: string) {
    const [deleted] = await db
      .delete(debts)
      .where(and(eq(debts.id, id), eq(debts.userId, userId)))
      .returning();
    return deleted;
  }

  /**
   * Record a repayment. Auto-marks settled when paid >= amount.
   * Returns the updated summary, or null when the debt is not found.
   */
  async addPayment(id: string, userId: string, amount: string): Promise<DebtSummary | null> {
    const row = await db.query.debts.findFirst({
      where: and(eq(debts.id, id), eq(debts.userId, userId)),
    });
    if (!row) return null;

    const newPaid = addDecimalStrings(row.paidAmount, amount);
    const settled = Number(newPaid) >= Number(row.amount);

    await db.update(debts).set({ paidAmount: newPaid, isSettled: settled }).where(eq(debts.id, id));

    return this.getById(id, userId);
  }
}

export const debtService = new DebtService();
