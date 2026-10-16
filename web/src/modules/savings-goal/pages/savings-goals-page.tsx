import { Button, Skeleton } from '@cuan/ui';
import { Target } from 'lucide-react';
import { useState } from 'react';
import { useTranslation } from 'react-i18next';
import { ConfirmModal } from '@/components/confirm-modal';
import { EmptyState } from '@/components/empty-state';
import { AddFundsDialog } from '../components/add-funds-dialog';
import { SavingsGoalCard } from '../components/savings-goal-card';
import { SavingsGoalDialog } from '../components/savings-goal-dialog';
import {
  useAddFundsMutation,
  useCreateSavingsGoalMutation,
  useDeleteSavingsGoalMutation,
  useGetSavingsGoalListQuery,
  useUpdateSavingsGoalMutation,
} from '../hooks/use-savings-goal-queries';
import type { CreateSavingsGoalParams, SavingsGoal } from '../types';

export function SavingsGoalsPage() {
  const { t } = useTranslation();
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<SavingsGoal | null>(null);
  const [deleting, setDeleting] = useState<SavingsGoal | null>(null);
  const [funding, setFunding] = useState<SavingsGoal | null>(null);
  const [submitError, setSubmitError] = useState<string | null>(null);

  const { data, isLoading, isError } = useGetSavingsGoalListQuery();
  const { mutateAsync: createGoal, isPending: isCreating } = useCreateSavingsGoalMutation();
  const { mutateAsync: updateGoal, isPending: isUpdating } = useUpdateSavingsGoalMutation();
  const { mutateAsync: deleteGoal, isPending: isDeleting } = useDeleteSavingsGoalMutation();
  const { mutateAsync: addFunds, isPending: isFunding } = useAddFundsMutation();

  const goals = data?.data ?? [];

  const openCreate = () => {
    setEditing(null);
    setSubmitError(null);
    setDialogOpen(true);
  };

  const openEdit = (goal: SavingsGoal) => {
    setEditing(goal);
    setSubmitError(null);
    setDialogOpen(true);
  };

  const handleSubmit = async (values: CreateSavingsGoalParams) => {
    try {
      setSubmitError(null);
      if (editing) {
        await updateGoal({ id: editing.id, ...values });
      } else {
        await createGoal(values);
      }
    } catch (err) {
      setSubmitError(err instanceof Error ? err.message : 'Failed to save');
      throw err;
    }
  };

  const handleDelete = async () => {
    if (!deleting) return;
    await deleteGoal(deleting.id);
    setDeleting(null);
  };

  const handleAddFunds = async (values: { id: string; amount: string }) => {
    try {
      await addFunds(values);
    } catch {
      // surfaced via dialog error state
    }
  };

  return (
    <div className="flex flex-col flex-1 min-h-0 overflow-y-auto">
      <div className="px-5 pt-10 pb-28 lg:pb-10 sm:px-8 lg:px-16 xl:px-20 max-w-[1440px] mx-auto w-full flex flex-col gap-8">
        <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-6 pb-3 border-b border-subtle">
          <div>
            <h1 className="display-lg-mobile lg:headline-md text-foreground">
              {t('savingsGoals.title')}
            </h1>
            <p className="body-md text-muted-foreground mt-2 prose-short">
              {t('savingsGoals.subtitle')}
            </p>
          </div>
          <Button onClick={openCreate} disabled={isLoading}>
            + {t('savingsGoals.addGoal')}
          </Button>
        </div>

        {submitError && <p className="text-sm text-destructive font-semibold">{submitError}</p>}

        {isLoading ? (
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
            {[0, 1, 2].map(i => (
              <Skeleton key={i} className="h-48 rounded-xl" />
            ))}
          </div>
        ) : isError ? (
          <div className="rounded-xl border border-border p-10 text-center text-muted-foreground">
            {t('savingsGoals.loadError')}
          </div>
        ) : goals.length === 0 ? (
          <EmptyState
            icon={Target}
            title={t('savingsGoals.emptyTitle')}
            description={t('savingsGoals.emptySubtitle')}
            action={<Button onClick={openCreate}>+ {t('savingsGoals.addGoal')}</Button>}
          />
        ) : (
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
            {goals.map(goal => (
              <SavingsGoalCard
                key={goal.id}
                goal={goal}
                onEdit={openEdit}
                onDelete={setDeleting}
                onAddFunds={setFunding}
              />
            ))}
          </div>
        )}
      </div>

      <SavingsGoalDialog
        open={dialogOpen}
        onOpenChange={setDialogOpen}
        editing={editing}
        onSubmit={handleSubmit}
        isPending={isCreating || isUpdating}
      />

      <AddFundsDialog
        goal={funding}
        onOpenChange={open => !open && setFunding(null)}
        onSubmit={handleAddFunds}
        isPending={isFunding}
      />

      <ConfirmModal
        isOpen={!!deleting}
        title={t('savingsGoals.deleteTitle')}
        description={t('savingsGoals.deleteDescription', { name: deleting?.name ?? '' })}
        onConfirm={handleDelete}
        onCancel={() => setDeleting(null)}
        isPending={isDeleting}
        variant="danger"
      />
    </div>
  );
}
