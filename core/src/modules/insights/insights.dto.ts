import { t } from 'elysia';

export const HealthScoreQueryDto = t.Object({
  month: t.Optional(t.String()),
});

export const HealthScoreResponseDto = t.Object({
  data: t.Object({
    month: t.String(),
    score: t.Number(),
    grade: t.Union([t.Literal('A'), t.Literal('B'), t.Literal('C'), t.Literal('D')]),
    totalIncome: t.Number(),
    totalExpense: t.Number(),
    savings: t.Number(),
    savingsRate: t.Number(),
    budgetAdherence: t.Number(),
    consistency: t.Number(),
    tips: t.Array(t.String()),
  }),
});
