import { t } from 'elysia';

export const CreateSavingsGoalRequestDto = t.Object({
  name: t.String({ minLength: 1, maxLength: 200 }),
  // Decimal string, e.g. "5000000" or "5000000.50"
  targetAmount: t.String({ minLength: 1, maxLength: 20 }),
  deadline: t.Optional(t.String({ minLength: 1 })),
  icon: t.Optional(t.String({ maxLength: 50 })),
  color: t.Optional(t.String({ maxLength: 20 })),
});

export const UpdateSavingsGoalRequestDto = t.Partial(
  t.Object({
    name: t.String({ minLength: 1, maxLength: 200 }),
    targetAmount: t.String({ minLength: 1, maxLength: 20 }),
    deadline: t.Union([t.String({ minLength: 1 }), t.Null()]),
    icon: t.Union([t.String({ maxLength: 50 }), t.Null()]),
    color: t.Union([t.String({ maxLength: 20 }), t.Null()]),
    isCompleted: t.Boolean(),
  }),
);

export const AddFundsRequestDto = t.Object({
  amount: t.String({ minLength: 1, maxLength: 20 }),
});

export const SavingsGoalResponseDto = t.Object({
  id: t.String(),
  userId: t.String(),
  name: t.String(),
  targetAmount: t.String(),
  currentAmount: t.String(),
  deadline: t.Union([t.String(), t.Null()]),
  icon: t.Union([t.String(), t.Null()]),
  color: t.Union([t.String(), t.Null()]),
  isCompleted: t.Boolean(),
  progress: t.Number(),
  remaining: t.String(),
});
