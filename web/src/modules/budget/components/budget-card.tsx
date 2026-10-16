import { Button, Card } from '@cuan/ui';
import { Pencil, Trash2 } from 'lucide-react';
import { useTranslation } from 'react-i18next';
import { type BudgetProgress, formatIDR } from '../types';

type BudgetCardProps = {
  budget: BudgetProgress;
  onEdit: (budget: BudgetProgress) => void;
  onDelete: (budget: BudgetProgress) => void;
};

export function BudgetCard({ budget, onEdit, onDelete }: BudgetCardProps) {
  const { t } = useTranslation();
  const percent = Math.min(budget.percentUsed, 100);
  const barColor = budget.isOverBudget
    ? 'bg-destructive'
    : percent >= 80
      ? 'bg-amber-500'
      : 'bg-primary';

  return (
    <Card className="p-5 flex flex-col gap-4">
      <div className="flex items-start justify-between gap-3">
        <div>
          <h3 className="title-lg text-foreground">{budget.categoryLabel}</h3>
          <p className="text-sm text-muted-foreground">
            {t('budgets.budgetLimit')}:{' '}
            <span className="font-semibold text-foreground data-mono">
              {formatIDR(budget.amount)}
            </span>
          </p>
        </div>
        <div className="flex gap-1">
          <Button
            variant="ghost"
            size="icon"
            onClick={() => onEdit(budget)}
            aria-label={t('common.edit')}
          >
            <Pencil size={16} />
          </Button>
          <Button
            variant="ghost"
            size="icon"
            onClick={() => onDelete(budget)}
            aria-label={t('common.delete')}
            className="text-destructive hover:text-destructive"
          >
            <Trash2 size={16} />
          </Button>
        </div>
      </div>

      <div>
        <div className="h-2.5 w-full rounded-full bg-muted overflow-hidden">
          <div
            className={`h-full rounded-full transition-all ${barColor}`}
            style={{ width: `${percent}%` }}
          />
        </div>
        <div className="mt-2 flex items-center justify-between text-sm">
          <span className="text-muted-foreground">
            {t('budgets.spent')}:{' '}
            <span className="font-semibold text-foreground">{formatIDR(budget.spent)}</span>
          </span>
          <span
            className={`font-semibold ${budget.isOverBudget ? 'text-destructive' : 'text-muted-foreground'}`}
          >
            {budget.isOverBudget
              ? t('budgets.overBy', { amount: formatIDR(Math.abs(budget.remaining)) })
              : t('budgets.remaining', { amount: formatIDR(budget.remaining) })}
          </span>
        </div>
      </div>

      <div className="flex items-center justify-between border-t border-subtle pt-3">
        <span className="text-xs text-muted-foreground">{t('budgets.used')}</span>
        <span
          className={`text-sm font-bold ${budget.isOverBudget ? 'text-destructive' : 'text-foreground'}`}
        >
          {budget.percentUsed.toFixed(0)}%
        </span>
      </div>
    </Card>
  );
}
