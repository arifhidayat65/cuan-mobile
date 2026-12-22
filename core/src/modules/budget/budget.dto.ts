import { t } from 'elysia';

export const BudgetDto = t.Object({
  id: t.String(),
  userId: t.String(),
  categoryId: t.Number(),
  categoryName: t.String(),
  categoryLabel: t.String(),
  amount: t.String(),
  month: t.String(),
});

export const BudgetProgressDto = t.Object({
  id: t.String(),
  userId: t.String(),
  categoryId: t.Number(),
  categoryName: t.String(),
  categoryLabel: t.String(),
  amount: t.String(),
  month: t.String(),
  spent: t.Number(),
  remaining: t.Number(),
  percentUsed: t.Number(),
  isOverBudget: t.Boolean(),
});

export const CreateBudgetRequestDto = t.Object({
  categoryId: t.Number({ minimum: 1 }),
  amount: t.String({ minLength: 1, maxLength: 20 }),
  month: t.String({ minLength: 7, maxLength: 7 }),
});

export const UpdateBudgetRequestDto = t.Partial(
  t.Object({
    amount: t.String({ minLength: 1, maxLength: 20 }),
    month: t.String({ minLength: 7, maxLength: 7 }),
  }),
);

export const BudgetListQueryDto = t.Object({
  month: t.Optional(t.String({ minLength: 7, maxLength: 7 })),
});

export const RolloverBudgetRequestDto = t.Object({
  fromMonth: t.String({ minLength: 7, maxLength: 7 }),
  toMonth: t.String({ minLength: 7, maxLength: 7 }),
});

export const RolloverBudgetResponseDto = t.Object({
  data: t.Array(
    t.Object({
      categoryId: t.Number(),
      amount: t.String(),
      created: t.Boolean(),
    }),
  ),
  fromMonth: t.String(),
  toMonth: t.String(),
});
