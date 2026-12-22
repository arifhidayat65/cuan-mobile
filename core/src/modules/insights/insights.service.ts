import { and, eq, gte, lte } from 'drizzle-orm';
import { db } from '@/db';
import { budgetService } from '@/modules/budget/budget.service';
import { isValidMonthString, monthToRange } from '@/modules/budget/budget.types';
import { transactions } from '@/modules/transaction/transaction.schema';

export type HealthGrade = 'A' | 'B' | 'C' | 'D';

export type HealthScore = {
  month: string;
  score: number;
  grade: HealthGrade;
  totalIncome: number;
  totalExpense: number;
  savings: number;
  savingsRate: number;
  budgetAdherence: number;
  consistency: number;
  tips: string[];
};

function gradeFor(score: number): HealthGrade {
  if (score >= 80) return 'A';
  if (score >= 60) return 'B';
  if (score >= 40) return 'C';
  return 'D';
}

export class InsightsService {
  /**
   * Monthly financial health score (0-100):
   * - 40% savings rate (capped at 30% = full marks)
   * - 30% budget adherence (share of budgets not over limit)
   * - 30% tracking consistency (days with transactions / days in month)
   */
  async healthScore(userId: string, month: string): Promise<HealthScore> {
    if (!isValidMonthString(month)) {
      throw new Error('Invalid month format. Expected YYYY-MM.');
    }
    const { start, end } = monthToRange(month);
    const daysInMonth = Math.round((end.getTime() - start.getTime()) / 86_400_000);

    const rows = await db
      .select({
        type: transactions.type,
        amount: transactions.amount,
        date: transactions.date,
      })
      .from(transactions)
      .where(
        and(
          eq(transactions.userId, userId),
          gte(transactions.date, start),
          lte(transactions.date, end),
        ),
      );

    let totalIncome = 0;
    let totalExpense = 0;
    const activeDays = new Set<string>();
    for (const row of rows) {
      const amount = Number(row.amount);
      if (row.type === 'income') totalIncome += amount;
      else totalExpense += amount;
      activeDays.add(row.date.toISOString().slice(0, 10));
    }

    const savings = totalIncome - totalExpense;
    const savingsRate = totalIncome > 0 ? (savings / totalIncome) * 100 : 0;

    // Budget adherence: share of monthly budgets that stayed within limit.
    const budgets = await budgetService.listWithProgress(userId, month);
    const budgetAdherence =
      budgets.length === 0
        ? 100
        : (budgets.filter(b => !b.isOverBudget).length / budgets.length) * 100;

    const consistency = daysInMonth > 0 ? (activeDays.size / daysInMonth) * 100 : 0;

    const savingsScore = (Math.min(Math.max(savingsRate, 0), 30) / 30) * 40;
    const budgetScore = (budgetAdherence / 100) * 30;
    const consistencyScore = (Math.min(consistency, 100) / 100) * 30;
    const score = Math.round(savingsScore + budgetScore + consistencyScore);

    const tips = this.buildTips(savingsRate, budgetAdherence, consistency, budgets.length);

    return {
      month,
      score,
      grade: gradeFor(score),
      totalIncome: Math.round(totalIncome * 100) / 100,
      totalExpense: Math.round(totalExpense * 100) / 100,
      savings: Math.round(savings * 100) / 100,
      savingsRate: Math.round(savingsRate * 100) / 100,
      budgetAdherence: Math.round(budgetAdherence * 100) / 100,
      consistency: Math.round(consistency * 100) / 100,
      tips,
    };
  }

  private buildTips(
    savingsRate: number,
    budgetAdherence: number,
    consistency: number,
    budgetCount: number,
  ): string[] {
    const tips: string[] = [];
    if (savingsRate < 10) {
      tips.push(
        'Tingkat tabunganmu di bawah 10%. Coba sisihkan minimal 10% pemasukan di awal bulan sebelum belanja.',
      );
    } else if (savingsRate < 20) {
      tips.push(
        'Tabunganmu sudah positif. Naikkan sedikit ke 20% dengan memangkas langganan yang jarang dipakai.',
      );
    }
    if (budgetAdherence < 100 && budgetCount > 0) {
      tips.push(
        'Ada budget kategori yang jebol bulan ini. Cek kategori terbesar dan batasi pengeluaran minggu depan.',
      );
    } else if (budgetCount === 0) {
      tips.push(
        'Kamu belum punya budget bulan ini. Buat budget untuk 2-3 kategori terbesar agar pengeluaran terkendali.',
      );
    }
    if (consistency < 50) {
      tips.push(
        'Pencatatanmu belum konsisten. Catat tiap ada transaksi — bisa juga lewat chat Cuan biar cepat.',
      );
    }
    return tips.slice(0, 3);
  }
}

export const insightsService = new InsightsService();
