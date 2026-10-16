import { Button, Skeleton } from '@cuan/ui';
import { ChevronLeft, ChevronRight, CornerUpRight, Wallet } from 'lucide-react';
import { useState } from 'react';
import { useTranslation } from 'react-i18next';
import { ConfirmModal } from '@/components/confirm-modal';
import { EmptyState } from '@/components/empty-state';
import { BudgetCard } from '../components/budget-card';
import { BudgetDialog } from '../components/budget-dialog';
import {
  useCreateBudgetMutation,
  useDeleteBudgetMutation,
  useUpdateBudgetMutation,
} from '../hooks/use-create-budget-mutation';
import { useGetBudgetListQuery } from '../hooks/use-get-budget-list-query';
import { useRolloverBudgetMutation } from '../hooks/use-rollover-budget-mutation';
import { type BudgetProgress, currentMonthString, monthLabel, shiftMonth } from '../types';

export function BudgetsPage() {
  const { t, i18n } = useTranslation();
  const [month, setMonth] = useState(currentMonthString());
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<BudgetProgress | null>(null);
  const [deleting, setDeleting] = useState<BudgetProgress | null>(null);
  const [submitError, setSubmitError] = useState<string | null>(null);

  const { data, isLoading, isError } = useGetBudgetListQuery(month);
  const { mutateAsync: createBudget, isPending: isCreating } = useCreateBudgetMutation();
  const { mutateAsync: updateBudget, isPending: isUpdating } = useUpdateBudgetMutation();
  const { mutateAsync: deleteBudget, isPending: isDeleting } = useDeleteBudgetMutation();
  const { mutateAsync: rollover, isPending: isRollingOver } = useRolloverBudgetMutation();
  const [rolloverResult, setRolloverResult] = useState<string | null>(null);

  const budgets = data?.data ?? [];
  const overBudgetCount = budgets.filter(b => b.isOverBudget).length;

  const openCreate = () => {
    setEditing(null);
    setSubmitError(null);
    setDialogOpen(true);
  };

  const openEdit = (budget: BudgetProgress) => {
    setEditing(budget);
    setSubmitError(null);
    setDialogOpen(true);
  };

  const handleSubmit = async (values: { categoryId: number; amount: string; month: string }) => {
    try {
      setSubmitError(null);
      if (editing) {
        await updateBudget({ id: editing.id, amount: values.amount });
      } else {
        await createBudget(values);
      }
    } catch (err) {
      setSubmitError(err instanceof Error ? err.message : 'Failed to save budget');
      throw err;
    }
  };

  const handleDelete = async () => {
    if (!deleting) return;
    await deleteBudget(deleting.id);
    setDeleting(null);
  };

  return (
    <div className="flex flex-col flex-1 min-h-0 overflow-y-auto">
      <div className="px-5 pt-10 pb-28 lg:pb-10 sm:px-8 lg:px-16 xl:px-20 max-w-[1440px] mx-auto w-full flex flex-col gap-8">
        <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-6 pb-3 border-b border-border">
          <div>
            <h1 className="display-lg-mobile lg:headline-md text-foreground">
              {t('budgets.title')}
            </h1>
            <p className="body-md text-muted-foreground mt-2 prose-short">
              {t('budgets.subtitle')}
            </p>
          </div>
          <Button onClick={openCreate} disabled={isLoading}>
            + {t('budgets.addBudget')}
          </Button>
        </div>

        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Button
              variant="ghost"
              size="icon"
              onClick={() => setMonth(shiftMonth(month, -1))}
              aria-label={t('budgets.prevMonth')}
            >
              <ChevronLeft size={18} />
            </Button>
            <span className="min-w-40 text-center font-semibold">
              {monthLabel(month, i18n.language)}
            </span>
            <Button
              variant="ghost"
              size="icon"
              onClick={() => setMonth(shiftMonth(month, 1))}
              aria-label={t('budgets.nextMonth')}
            >
              <ChevronRight size={18} />
            </Button>
          </div>
          <div className="flex items-center gap-2">
            {month !== currentMonthString() && (
              <Button variant="ghost" size="sm" onClick={() => setMonth(currentMonthString())}>
                {t('budgets.thisMonth')}
              </Button>
            )}
            <Button
              variant="outline"
              size="sm"
              onClick={async () => {
                try {
                  const res = await rollover({
                    fromMonth: month,
                    toMonth: shiftMonth(month, 1),
                  });
                  const createdCount = res.data.filter(i => i.created).length;
                  setRolloverResult(
                    t('budgets.rolloverDone', {
                      count: createdCount,
                      month: monthLabel(shiftMonth(month, 1), i18n.language),
                    }),
                  );
                } catch (err) {
                  setRolloverResult(
                    err instanceof Error ? err.message : t('budgets.rolloverError'),
                  );
                }
              }}
              disabled={isLoading || isRollingOver || budgets.length === 0}
            >
              <CornerUpRight size={14} className={isRollingOver ? 'animate-spin' : ''} />
              {t('budgets.rollover')}
            </Button>
          </div>
        </div>

        {rolloverResult && (
          <div className="rounded-xl border border-primary/30 bg-primary/5 px-5 py-4 text-sm font-medium text-foreground">
            {rolloverResult}
          </div>
        )}

        {submitError && <p className="text-sm text-destructive font-semibold">{submitError}</p>}

        {isLoading ? (
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
            {[0, 1, 2].map(i => (
              <Skeleton key={i} className="h-48 rounded-xl" />
            ))}
          </div>
        ) : isError ? (
          <div className="rounded-xl border border-border p-10 text-center text-muted-foreground">
            {t('budgets.loadError')}
          </div>
        ) : budgets.length === 0 ? (
          <EmptyState
            icon={Wallet}
            title={t('budgets.emptyTitle')}
            description={t('budgets.emptySubtitle')}
            action={<Button onClick={openCreate}>+ {t('budgets.addBudget')}</Button>}
          />
        ) : (
          <>
            {overBudgetCount > 0 && (
              <div className="rounded-xl border border-destructive/30 bg-destructive/5 px-5 py-4 text-sm font-medium text-destructive">
                {t('budgets.overBudgetWarning', { count: overBudgetCount })}
              </div>
            )}
            <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
              {budgets.map(b => (
                <BudgetCard key={b.id} budget={b} onEdit={openEdit} onDelete={setDeleting} />
              ))}
            </div>
          </>
        )}
      </div>

      <BudgetDialog
        open={dialogOpen}
        onOpenChange={setDialogOpen}
        month={month}
        editing={editing}
        onSubmit={handleSubmit}
        isPending={isCreating || isUpdating}
      />

      <ConfirmModal
        isOpen={!!deleting}
        title={t('budgets.deleteTitle')}
        description={t('budgets.deleteDescription', { name: deleting?.categoryLabel ?? '' })}
        onConfirm={handleDelete}
        onCancel={() => setDeleting(null)}
        isPending={isDeleting}
        variant="danger"
      />
    </div>
  );
}
