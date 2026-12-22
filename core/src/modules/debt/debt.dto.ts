import { t } from 'elysia';

const debtTypeEnum = t.Union([t.Literal('hutang'), t.Literal('piutang')]);

export const CreateDebtRequestDto = t.Object({
  type: debtTypeEnum,
  personName: t.String({ minLength: 1, maxLength: 200 }),
  // Decimal string, e.g. "500000" or "500000.50"
  amount: t.String({ minLength: 1, maxLength: 20 }),
  description: t.Optional(t.String({ maxLength: 500 })),
  dueDate: t.Optional(t.String({ minLength: 1 })),
});

export const UpdateDebtRequestDto = t.Partial(
  t.Object({
    type: debtTypeEnum,
    personName: t.String({ minLength: 1, maxLength: 200 }),
    amount: t.String({ minLength: 1, maxLength: 20 }),
    description: t.String({ maxLength: 500 }),
    dueDate: t.Union([t.String({ minLength: 1 }), t.Null()]),
    isSettled: t.Boolean(),
  }),
);

export const PayDebtRequestDto = t.Object({
  amount: t.String({ minLength: 1, maxLength: 20 }),
});

export const DebtListQueryDto = t.Object({
  type: t.Optional(debtTypeEnum),
});

export const DebtResponseDto = t.Object({
  id: t.String(),
  userId: t.String(),
  type: debtTypeEnum,
  personName: t.String(),
  amount: t.String(),
  paidAmount: t.String(),
  remaining: t.String(),
  description: t.String(),
  dueDate: t.Union([t.String(), t.Null()]),
  isSettled: t.Boolean(),
  progress: t.Number(),
});
