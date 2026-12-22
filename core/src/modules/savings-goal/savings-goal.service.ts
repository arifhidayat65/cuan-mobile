import { and, eq } from 'drizzle-orm';
import { db } from '@/db';
import { savingsGoals } from './savings-goal.schema';
import { addDecimalStrings, type SavingsGoalSummary, toSummary } from './savings-goal.types';

export class SavingsGoalService {
  async list(userId: string): Promise<SavingsGoalSummary[]> {
    const rows = await db.query.savingsGoals.findMany({
      where: eq(savingsGoals.userId, userId),
      orderBy: (g, { desc }) => [desc(g.createdAt)],
    });
    return rows.map(toSummary);
  }

  async getById(id: string, userId: string): Promise<SavingsGoalSummary | null> {
    const row = await db.query.savingsGoals.findFirst({
      where: and(eq(savingsGoals.id, id), eq(savingsGoals.userId, userId)),
    });
    return row ? toSummary(row) : null;
  }

  async create(data: {
    userId: string;
    name: string;
    targetAmount: string;
    deadline?: Date | null;
    icon?: string | null;
    color?: string | null;
  }): Promise<SavingsGoalSummary> {
    const [created] = await db
      .insert(savingsGoals)
      .values({
        userId: data.userId,
        name: data.name,
        targetAmount: data.targetAmount,
        deadline: data.deadline ?? null,
        icon: data.icon ?? null,
        color: data.color ?? null,
      })
      .returning();
    const found = await this.getById(created.id, data.userId);
    if (!found) throw new Error('Failed to load created savings goal');
    return found;
  }

  async update(
    id: string,
    userId: string,
    data: Partial<{
      name: string;
      targetAmount: string;
      deadline: Date | null;
      icon: string | null;
      color: string | null;
      isCompleted: boolean;
    }>,
  ): Promise<SavingsGoalSummary | null> {
    const [updated] = await db
      .update(savingsGoals)
      .set(data)
      .where(and(eq(savingsGoals.id, id), eq(savingsGoals.userId, userId)))
      .returning();
    if (!updated) return null;
    return this.getById(id, userId);
  }

  async delete(id: string, userId: string) {
    const [deleted] = await db
      .delete(savingsGoals)
      .where(and(eq(savingsGoals.id, id), eq(savingsGoals.userId, userId)))
      .returning();
    return deleted;
  }

  /**
   * Add funds to a goal. Auto-marks completed when current >= target.
   * Returns the updated summary, or null when the goal is not found.
   */
  async addFunds(id: string, userId: string, amount: string): Promise<SavingsGoalSummary | null> {
    const row = await db.query.savingsGoals.findFirst({
      where: and(eq(savingsGoals.id, id), eq(savingsGoals.userId, userId)),
    });
    if (!row) return null;

    const newCurrent = addDecimalStrings(row.currentAmount, amount);
    const completed = Number(newCurrent) >= Number(row.targetAmount);

    await db
      .update(savingsGoals)
      .set({ currentAmount: newCurrent, isCompleted: completed })
      .where(eq(savingsGoals.id, id));

    return this.getById(id, userId);
  }
}

export const savingsGoalService = new SavingsGoalService();
