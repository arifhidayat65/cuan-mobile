import { relations, sql } from 'drizzle-orm';
import { index, integer, sqliteTable, text } from 'drizzle-orm/sqlite-core';
import { user } from '@/modules/auth/auth.schema';

export const savingsGoals = sqliteTable(
  'savings_goals',
  {
    id: text('id')
      .$defaultFn(() => crypto.randomUUID())
      .primaryKey(),
    userId: text('user_id')
      .notNull()
      .references(() => user.id, { onDelete: 'cascade' }),
    name: text('name').notNull(),
    // Exact decimal strings, consistent with ADR-004 (no float arithmetic in JS)
    targetAmount: text('target_amount').notNull(),
    currentAmount: text('current_amount').notNull().default('0'),
    deadline: integer('deadline', { mode: 'timestamp_ms' }),
    icon: text('icon'),
    color: text('color'),
    isCompleted: integer('is_completed', { mode: 'boolean' }).notNull().default(false),
    createdAt: integer('created_at', { mode: 'timestamp_ms' })
      .default(sql`(cast(unixepoch('subsecond') * 1000 as integer))`)
      .notNull(),
    updatedAt: integer('updated_at', { mode: 'timestamp_ms' })
      .default(sql`(cast(unixepoch('subsecond') * 1000 as integer))`)
      .$onUpdate(() => new Date())
      .notNull(),
  },
  table => [index('savings_goals_user_id_idx').on(table.userId)],
);

export const savingsGoalRelations = relations(savingsGoals, ({ one }) => ({
  user: one(user, {
    fields: [savingsGoals.userId],
    references: [user.id],
  }),
}));

export type SavingsGoal = typeof savingsGoals.$inferSelect;
export type NewSavingsGoal = typeof savingsGoals.$inferInsert;
