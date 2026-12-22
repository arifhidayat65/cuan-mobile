import { relations, sql } from 'drizzle-orm';
import { index, integer, sqliteTable, text } from 'drizzle-orm/sqlite-core';
import { user } from '@/modules/auth/auth.schema';

export const debts = sqliteTable(
  'debts',
  {
    id: text('id')
      .$defaultFn(() => crypto.randomUUID())
      .primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => user.id, { onDelete: 'cascade' }),
    // 'hutang' = I owe someone (liability), 'piutang' = someone owes me (receivable)
    type: text('type').$type<'hutang' | 'piutang'>().notNull(),
    personName: text('person_name').notNull(),
    // Exact decimal strings, consistent with ADR-004 (no float arithmetic in JS)
    amount: text('amount').notNull(),
    paidAmount: text('paid_amount').notNull().default('0'),
    description: text('description').notNull().default(''),
    dueDate: integer('due_date', { mode: 'timestamp_ms' }),
    isSettled: integer('is_settled', { mode: 'boolean' }).notNull().default(false),
    createdAt: integer('created_at', { mode: 'timestamp_ms' })
      .default(sql`(cast(unixepoch('subsecond') * 1000 as integer))`)
      .notNull(),
    updatedAt: integer('updated_at', { mode: 'timestamp_ms' })
      .default(sql`(cast(unixepoch('subsecond') * 1000 as integer))`)
      .$onUpdate(() => new Date())
      .notNull(),
  },
  table => [index('debts_user_id_idx').on(table.userId)],
);

export const debtRelations = relations(debts, ({ one }) => ({
  user: one(user, {
    fields: [debts.userId],
    references: [user.id],
  }),
}));

export type Debt = typeof debts.$inferSelect;
export type NewDebt = typeof debts.$inferInsert;
