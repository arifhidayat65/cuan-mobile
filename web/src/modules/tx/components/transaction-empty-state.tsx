import { Button } from '@cuan/ui';
import { Link } from '@tanstack/react-router';
import { FilterX, Plus, ReceiptText, RotateCcw } from 'lucide-react';
import { useTranslation } from 'react-i18next';
import { EmptyState } from '@/components/empty-state';

type Props = {
  isFiltered?: boolean;
  onResetFilters?: () => void;
  onAddTransaction?: () => void;
};

export function TransactionEmptyState({
  isFiltered = false,
  onResetFilters,
  onAddTransaction,
}: Props) {
  const { t } = useTranslation();

  if (isFiltered) {
    return (
      <EmptyState
        variant="card"
        icon={FilterX}
        title={t('transactions.noFilterMatchesTitle', 'No matching transactions')}
        description={t(
          'transactions.noFilterMatchesBody',
          'No records match your selected filters or search query. Try relaxing or resetting your filters.',
        )}
        action={
          onResetFilters ? (
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={onResetFilters}
              className="inline-flex items-center gap-1.5 cursor-pointer shadow-xs"
            >
              <RotateCcw size={14} />
              <span>{t('transactions.resetAllFilters', 'Clear All Filters')}</span>
            </Button>
          ) : undefined
        }
      />
    );
  }

  return (
    <EmptyState
      variant="card"
      icon={ReceiptText}
      title={t('transactions.emptyTitle')}
      description={t('transactions.emptyBody')}
      action={
        <div className="flex items-center gap-2">
          {onAddTransaction && (
            <Button
              type="button"
              onClick={onAddTransaction}
              size="sm"
              className="inline-flex items-center gap-1.5 cursor-pointer shadow-xs"
            >
              <Plus size={14} />
              <span>{t('transactions.addTransaction')}</span>
            </Button>
          )}
          <Link
            to="/chat"
            className="inline-flex items-center justify-center rounded-md bg-muted px-4 py-1.5 text-xs font-semibold text-foreground transition-all hover:bg-muted/80 active:scale-[0.98]"
          >
            {t('nav.assistant')}
          </Link>
        </div>
      }
    />
  );
}
