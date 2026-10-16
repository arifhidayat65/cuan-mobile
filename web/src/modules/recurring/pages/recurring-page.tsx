import { Button, Skeleton } from '@cuan/ui';
import { RefreshCw, Repeat } from 'lucide-react';
import { useState } from 'react';
import { useTranslation } from 'react-i18next';
import { ConfirmModal } from '@/components/confirm-modal';
import { EmptyState } from '@/components/empty-state';
import { RecurringCard } from '../components/recurring-card';
import { RecurringDialog } from '../components/recurring-dialog';
import {
  useCreateRecurringMutation,
  useDeleteRecurringMutation,
  useGenerateRecurringMutation,
  useGetRecurringListQuery,
  useUpdateRecurringMutation,
} from '../hooks/use-recurring-queries';
import type { CreateRecurringParams, RecurringItem } from '../types';

export function RecurringPage() {
  const { t } = useTranslation();
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<RecurringItem | null>(null);
  const [deleting, setDeleting] = useState<RecurringItem | null>(null);
  const [submitError, setSubmitError] = useState<string | null>(null);

  const { data, isLoading, isError } = useGetRecurringListQuery();
  const { mutateAsync: createRecurring, isPending: isCreating } = useCreateRecurringMutation();
  const { mutateAsync: updateRecurring, isPending: isUpdating } = useUpdateRecurringMutation();
  const { mutateAsync: deleteRecurring, isPending: isDeleting } = useDeleteRecurringMutation();
  const { mutateAsync: generate, isPending: isGenerating } = useGenerateRecurringMutation();
  const [generateResult, setGenerateResult] = useState<number | null>(null);

  const items = data?.data ?? [];
  const activeCount = items.filter(i => i.isActive).length;

  const openCreate = () => {
    setEditing(null);
    setSubmitError(null);
    setDialogOpen(true);
  };

  const openEdit = (item: RecurringItem) => {
    setEditing(item);
    setSubmitError(null);
    setDialogOpen(true);
  };

  const handleSubmit = async (values: CreateRecurringParams) => {
    try {
      setSubmitError(null);
      if (editing) {
        await updateRecurring({ id: editing.id, ...values });
      } else {
        await createRecurring(values);
      }
    } catch (err) {
      setSubmitError(err instanceof Error ? err.message : 'Failed to save');
      throw err;
    }
  };

  const handleToggle = async (item: RecurringItem) => {
    try {
      await updateRecurring({ id: item.id, isActive: !item.isActive });
    } catch {
      // error surfaced via toast/query error state
    }
  };

  const handleDelete = async () => {
    if (!deleting) return;
    await deleteRecurring(deleting.id);
    setDeleting(null);
  };

  const handleGenerate = async () => {
    try {
      const res = await generate();
      setGenerateResult(res.generated);
    } catch {
      setGenerateResult(null);
    }
  };

  return (
    <div className="flex flex-col flex-1 min-h-0 overflow-y-auto">
      <div className="px-5 pt-10 pb-28 lg:pb-10 sm:px-8 lg:px-16 xl:px-20 max-w-[1440px] mx-auto w-full flex flex-col gap-8">
        <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-6 pb-3 border-b border-subtle">
          <div>
            <h1 className="display-lg-mobile lg:headline-md text-foreground">
              {t('recurring.title')}
            </h1>
            <p className="body-md text-muted-foreground mt-2 prose-short">
              {t('recurring.subtitle')}
            </p>
          </div>
          <div className="flex gap-2">
            <Button variant="outline" onClick={handleGenerate} disabled={isGenerating || isLoading}>
              <RefreshCw size={16} className={isGenerating ? 'animate-spin' : ''} />
              {t('recurring.generateNow')}
            </Button>
            <Button onClick={openCreate} disabled={isLoading}>
              + {t('recurring.addRecurring')}
            </Button>
          </div>
        </div>

        {generateResult !== null && (
          <div className="rounded-xl border border-primary/30 bg-primary/5 px-5 py-4 text-sm font-medium text-foreground">
            {t('recurring.generatedCount', { count: generateResult })}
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
            {t('recurring.loadError')}
          </div>
        ) : items.length === 0 ? (
          <EmptyState
            icon={Repeat}
            title={t('recurring.emptyTitle')}
            description={t('recurring.emptySubtitle')}
            action={<Button onClick={openCreate}>+ {t('recurring.addRecurring')}</Button>}
          />
        ) : (
          <>
            <p className="text-sm text-muted-foreground">
              {t('recurring.activeCount', { count: activeCount, total: items.length })}
            </p>
            <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
              {items.map(item => (
                <RecurringCard
                  key={item.id}
                  item={item}
                  onEdit={openEdit}
                  onDelete={setDeleting}
                  onToggle={handleToggle}
                  isToggling={isUpdating}
                />
              ))}
            </div>
          </>
        )}
      </div>

      <RecurringDialog
        open={dialogOpen}
        onOpenChange={setDialogOpen}
        editing={editing}
        onSubmit={handleSubmit}
        isPending={isCreating || isUpdating}
      />

      <ConfirmModal
        isOpen={!!deleting}
        title={t('recurring.deleteTitle')}
        description={t('recurring.deleteDescription', {
          name: deleting?.description || deleting?.categoryLabel || '',
        })}
        onConfirm={handleDelete}
        onCancel={() => setDeleting(null)}
        isPending={isDeleting}
        variant="danger"
      />
    </div>
  );
}
