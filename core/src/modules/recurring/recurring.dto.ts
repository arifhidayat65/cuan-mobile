import { t } from 'elysia';

const frequencyEnum = t.Union([
  t.Literal('daily'),
  t.Literal('weekly'),
  t.Literal('monthly'),
  t.Literal('yearly'),
]);

const typeEnum = t.Union([t.Literal('expense'), t.Literal('income')]);

export const CreateRecurringRequestDto = t.Object({
  type: typeEnum,
  // Decimal string, e.g. "150000" or "150000.50"
  amount: t.String({ minLength: 1, maxLength: 20 }),
  categoryId: t.Number({ minimum: 1 }),
  description: t.Optional(t.String({ maxLength: 500 })),
  accountId: t.Optional(t.String({ minLength: 1 })),
  frequency: frequencyEnum,
  interval: t.Optional(t.Number({ minimum: 1, maximum: 365 })),
  // ISO 8601 date strings
  startDate: t.String({ minLength: 1 }),
  endDate: t.Optional(t.String({ minLength: 1 })),
  isActive: t.Optional(t.Boolean()),
});

export const UpdateRecurringRequestDto = t.Partial(
  t.Object({
    type: typeEnum,
    amount: t.String({ minLength: 1, maxLength: 20 }),
    categoryId: t.Number({ minimum: 1 }),
    description: t.String({ maxLength: 500 }),
    accountId: t.Union([t.String({ minLength: 1 }), t.Null()]),
    frequency: frequencyEnum,
    interval: t.Number({ minimum: 1, maximum: 365 }),
    startDate: t.String({ minLength: 1 }),
    endDate: t.Union([t.String({ minLength: 1 }), t.Null()]),
    isActive: t.Boolean(),
  }),
);

export const RecurringResponseDto = t.Object({
  id: t.String(),
  userId: t.String(),
  accountId: t.Union([t.String(), t.Null()]),
  type: typeEnum,
  amount: t.String(),
  categoryId: t.Number(),
  categoryName: t.String(),
  categoryLabel: t.String(),
  accountName: t.Union([t.String(), t.Null()]),
  description: t.String(),
  frequency: frequencyEnum,
  interval: t.Number(),
  isActive: t.Boolean(),
  startDate: t.String(),
  endDate: t.Union([t.String(), t.Null()]),
  lastGenerated: t.Union([t.String(), t.Null()]),
  nextDue: t.Union([t.String(), t.Null()]),
});

export const GenerateRecurringResponseDto = t.Object({
  generated: t.Number(),
  transactionIds: t.Array(t.String()),
});
