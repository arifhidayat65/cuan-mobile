import { Button, Card } from '@cuan/ui';
import { BadgeCheck, Pencil, Trash2, Wallet } from 'lucide-react';
import { useTranslation } from 'react-i18next';
import { type Debt, formatDate, formatIDR, isOverdue } from '../types';

type DebtCardProps = {
  debt: Debt;
  onEdit: (debt: Debt) => void;
  onDelete: (debt: Debt) => void;
  onPay: (debt: Debt) => void;
};

export function DebtCard({ debt, onEdit, onDelete, onPay }: DebtCardProps) {
  const { t, i18n } = useTranslation();
  const pct = Math.min(100, Math.max(0, debt.progress));
  const overdue = isOverdue(debt.dueDate, debt.isSettled);
  const isHutang = debt.type === 'hutang';

  return (
    <Card className={`p-5 flex flex-col gap-4 ${debt.isSettled ? 'opacity-70' : ''}`}>
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-center gap-3">
          <div
            className={`flex h-10 w-10 items-center justify-center rounded-xl ${
              isHutang ? 'bg-destructive/10 text-destructive' : 'bg-success/10 text-success'
            }`}
          >
            <Wallet size={18} />
          </div>
          <div>
            <h3 className="title-lg text-foreground flex items-center gap-2">
              {debt.personName}
              {debt.isSettled && (
                <span className="inline-flex items-center gap-1 rounded-full bg-success/10 border border-success/30 px-2 py-0.5 text-xs font-medium text-success">
                  <BadgeCheck size={12} />
                  {t('debts.settled')}
                </span>
              )}
              {overdue && (
                <span className="inline-flex items-center rounded-full bg-destructive/10 border border-destructive/30 px-2 py-0.5 text-xs font-medium text-destructive">
                  {t('debts.overdue')}
                </span>
              )}
            </h3>
            <p className="text-sm text-muted-foreground">
              {t('debts.remaining')}:{' '}
              <span className="font-semibold text-foreground data-mono">
                {formatIDR(debt.remaining)}
              </span>{' '}
              / {formatIDR(debt.amount)}
            </p>
          </div>
        </div>
        <div className="flex gap-1">
          <Button
            variant="ghost"
            size="icon"
            onClick={() => onEdit(debt)}
            aria-label={t('common.edit')}
          >
            <Pencil size={16} />
          </Button>
          <Button
            variant="ghost"
            size="icon"
            onClick={() => onDelete(debt)}
            aria-label={t('common.delete')}
            className="text-destructive hover:text-destructive"
          >
            <Trash2 size={16} />
          </Button>
        </div>
      </div>

      {debt.description && (
        <p className="text-sm text-muted-foreground line-clamp-2">{debt.description}</p>
      )}

      <div>
        <div className="h-2 w-full overflow-hidden rounded-full bg-muted/60">
          <div
            className="h-full rounded-full bg-primary transition-all"
            style={{ width: `${pct}%` }}
            role="progressbar"
            aria-valuenow={Math.round(debt.progress)}
            aria-valuemin={0}
            aria-valuemax={100}
          />
        </div>
        <div className="mt-2 flex items-center justify-between text-xs text-muted-foreground">
          <span className="font-semibold text-foreground data-mono">
            {Math.round(debt.progress)}%
          </span>
          <span>
            {t('debts.dueDate')}:{' '}
            <span className={`font-medium ${overdue ? 'text-destructive' : 'text-foreground'}`}>
              {formatDate(debt.dueDate, i18n.language)}
            </span>
          </span>
        </div>
      </div>

      {!debt.isSettled && (
        <div className="border-t border-subtle pt-3">
          <Button variant="outline" size="sm" onClick={() => onPay(debt)} className="w-full">
            {isHutang ? t('debts.payNow') : t('debts.receiveNow')}
          </Button>
        </div>
      )}
    </Card>
  );
}
