import { Button, Skeleton } from '@cuan/ui';
import { HandCoins } from 'lucide-react';
import { useState } from 'react';
import { useTranslation } from 'react-i18next';
import { ConfirmModal } from '@/components/confirm-modal';
import { EmptyState } from '@/components/empty-state';
import { DebtCard } from '../components/debt-card';
import { DebtDialog } from '../components/debt-dialog';
import { PayDebtDialog } from '../components/pay-debt-dialog';
import {
  useCreateDebtMutation,
  useDeleteDebtMutation,
  useGetDebtListQuery,
  usePayDebtMutation,
  useUpdateDebtMutation,
} from '../hooks/use-debt-queries';
import { type CreateDebtParams, type Debt, type DebtType, formatIDR } from '../types';

export function DebtsPage() {
  const { t } = useTranslation();
  const [tab, setTab] = useState<DebtType>('hutang');
  const [dialogOpen, setDialogOpen] = useState(false);
  const [editing, setEditing] = useState<Debt | null>(null);
  const [deleting, setDeleting] = useState<Debt | null>(null);
  const [paying, setPaying] = useState<Debt | null>(null);
  const [submitError, setSubmitError] = useState<string | null>(null);

  const { data, isLoading, isError } = useGetDebtListQuery(tab);
  const { mutateAsync: createDebt, isPending: isCreating } = useCreateDebtMutation();
  const { mutateAsync: updateDebt, isPending: isUpdating } = useUpdateDebtMutation();
  const { mutateAsync: deleteDebt, isPending: isDeleting } = useDeleteDebtMutation();
  const { mutateAsync: payDebt, isPending: isPaying } = usePayDebtMutation();

  const debts = data?.data ?? [];
  const totalRemaining = debts
    .filter(d => !d.isSettled)
    .reduce((sum, d) => sum + Number(d.remaining), 0);

  const openCreate = () => {
    setEditing(null);
    setSubmitError(null);
    setDialogOpen(true);
  };

  const openEdit = (debt: Debt) => {
    setEditing(debt);
    setSubmitError(null);
    setDialogOpen(true);
  };

  const handleSubmit = async (values: CreateDebtParams) => {
    try {
      setSubmitError(null);
      if (editing) {
        await updateDebt({ id: editing.id, ...values });
      } else {
        await createDebt(values);
      }
    } catch (err) {
      setSubmitError(err instanceof Error ? err.message : 'Failed to save');
      throw err;
    }
  };

  const handleDelete = async () => {
    if (!deleting) return;
    await deleteDebt(deleting.id);
    setDeleting(null);
  };

  const handlePay = async (values: { id: string; amount: string }) => {
    await payDebt(values);
  };

  return (
    <div className="flex flex-col flex-1 min-h-0 overflow-y-auto">
      <div className="px-5 pt-10 pb-28 lg:pb-10 sm:px-8 lg:px-16 xl:px-20 max-w-[1440px] mx-auto w-full flex flex-col gap-8">
        <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-6 pb-3 border-b border-subtle">
          <div>
            <h1 className="display-lg-mobile lg:headline-md text-foreground">{t('debts.title')}</h1>
            <p className="body-md text-muted-foreground mt-2 prose-short">{t('debts.subtitle')}</p>
          </div>
          <Button onClick={openCreate} disabled={isLoading}>
            + {t('debts.addDebt')}
          </Button>
        </div>

        <div className="flex items-center justify-between">
          <div className="flex items-center p-1 rounded-lg bg-card border border-border shadow-xs">
            {(['hutang', 'piutang'] as DebtType[]).map(tp => (
              <button
                key={tp}
                type="button"
                onClick={() => setTab(tp)}
                className={`px-4 py-1.5 text-sm font-medium rounded-md transition-all cursor-pointer ${
                  tab === tp
                    ? 'bg-primary text-primary-foreground shadow-xs font-semibold'
                    : 'text-muted-foreground hover:text-foreground'
                }`}
              >
                {t(`debts.type_${tp}`)}
              </button>
            ))}
          </div>
          {!isLoading && debts.length > 0 && (
            <p className="text-sm text-muted-foreground">
              {t('debts.totalRemaining')}:{' '}
              <span className="font-semibold text-foreground data-mono">
                {formatIDR(totalRemaining)}
              </span>
            </p>
          )}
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
            {t('debts.loadError')}
          </div>
        ) : debts.length === 0 ? (
          <EmptyState
            icon={HandCoins}
            title={t(tab === 'hutang' ? 'debts.emptyHutangTitle' : 'debts.emptyPiutangTitle')}
            description={t('debts.emptySubtitle')}
            action={<Button onClick={openCreate}>+ {t('debts.addDebt')}</Button>}
          />
        ) : (
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
            {debts.map(debt => (
              <DebtCard
                key={debt.id}
                debt={debt}
                onEdit={openEdit}
                onDelete={setDeleting}
                onPay={setPaying}
              />
            ))}
          </div>
        )}
      </div>

      <DebtDialog
        open={dialogOpen}
        onOpenChange={setDialogOpen}
        editing={editing}
        onSubmit={handleSubmit}
        isPending={isCreating || isUpdating}
      />

      <PayDebtDialog
        debt={paying}
        onOpenChange={open => !open && setPaying(null)}
        onSubmit={handlePay}
        isPending={isPaying}
      />

      <ConfirmModal
        isOpen={!!deleting}
        title={t('debts.deleteTitle')}
        description={t('debts.deleteDescription', { name: deleting?.personName ?? '' })}
        onConfirm={handleDelete}
        onCancel={() => setDeleting(null)}
        isPending={isDeleting}
        variant="danger"
      />
    </div>
  );
}
