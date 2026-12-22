import { relations, sql } from 'drizzle-orm';
import { index, integer, sqliteTable, text } from 'drizzle-orm/sqlite-core';
import { user } from '@/modules/auth/auth.schema';
import { categories } from '@/modules/category/category.schema';
import { financialAccounts } from '@/modules/financial-account/financial-account.schema';

export const recurringTransactions = sqliteTable(
  'recurring_transactions',
  {
    id: text('id')
      .$defaultFn(() => crypto.randomUUID())
      .primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => user.id, { onDelete: 'cascade' }),
    accountId: text('account_id').references(() => financialAccounts.id, {
      onDelete: 'set null',
    }),
    type: text('type').$type<'expense' | 'income'>().notNull(),
    // Exact decimal string, consistent with ADR-004 (no float arithmetic in JS)
    amount: text('amount').notNull(),
    categoryId: integer('category_id')
      .notNull()
      .references(() => categories.id, { onDelete: 'cascade' }),
    description: text('description').notNull().default(''),
    frequency: text('frequency').$type<'daily' | 'weekly' | 'monthly' | 'yearly'>().notNull(),
    // Every N frequency units (e.g. interval=2, frequency=weekly = every 2 weeks)
    interval: integer('interval').notNull().default(1),
    startDate: integer('start_date', { mode: 'timestamp_ms' }).notNull(),
    endDate: integer('end_date', { mode: 'timestamp_ms' }),
    // Last time a transaction was auto-generated from this schedule
    lastGenerated: integer('last_generated', { mode: 'timestamp_ms' }),
    isActive: integer('is_active', { mode: 'boolean' }).notNull().default(true),
    createdAt: integer('created_at', { mode: 'timestamp_ms' })
      .default(sql`(cast(unixepoch('subsecond') * 1000 as integer))`)
      .notNull(),
    updatedAt: integer('updated_at', { mode: 'timestamp_ms' })
      .default(sql`(cast(unixepoch('subsecond') * 1000 as integer))`)
      .$onUpdate(() => new Date())
      .notNull(),
  },
  table => [index('recurring_transactions_user_id_idx').on(table.userId)],
);

export const recurringTransactionRelations = relations(recurringTransactions, ({ one }) => ({
  user: one(user, {
    fields: [recurringTransactions.userId],
    references: [user.id],
  }),
  category: one(categories, {
    fields: [recurringTransactions.categoryId],
    references: [categories.id],
  }),
  financialAccount: one(financialAccounts, {
    fields: [recurringTransactions.accountId],
    references: [financialAccounts.id],
  }),
}));

export type RecurringTransaction = typeof recurringTransactions.$inferSelect;
export type NewRecurringTransaction = typeof recurringTransactions.$inferInsert;
