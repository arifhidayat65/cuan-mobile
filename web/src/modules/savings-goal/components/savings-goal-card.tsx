import { Button, Card } from '@cuan/ui';
import { BadgeCheck, Pencil, PiggyBank, Plus, Trash2 } from 'lucide-react';
import { useTranslation } from 'react-i18next';
import { daysLeft, formatDate, formatIDR, type SavingsGoal } from '../types';

type SavingsGoalCardProps = {
  goal: SavingsGoal;
  onEdit: (goal: SavingsGoal) => void;
  onDelete: (goal: SavingsGoal) => void;
  onAddFunds: (goal: SavingsGoal) => void;
};

const pctColor = (p: number) => (p >= 100 ? 'bg-success' : p >= 50 ? 'bg-primary' : 'bg-amber-500');

export function SavingsGoalCard({ goal, onEdit, onDelete, onAddFunds }: SavingsGoalCardProps) {
  const { t, i18n } = useTranslation();
  const pct = Math.min(100, Math.max(0, goal.progress));
  const left = daysLeft(goal.deadline);

  return (
    <Card className="p-5 flex flex-col gap-4">
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-center gap-3">
          <div
            className="flex h-10 w-10 items-center justify-center rounded-xl text-xl"
            style={{
              backgroundColor: `${goal.color || '#5EEAD4'}22`,
              color: goal.color || '#5EEAD4',
            }}
            aria-hidden
          >
            {goal.icon ? <span>{goal.icon}</span> : <PiggyBank size={18} />}
          </div>
          <div>
            <h3 className="title-lg text-foreground flex items-center gap-2">
              {goal.name}
              {goal.isCompleted && (
                <span className="inline-flex items-center gap-1 rounded-full bg-success/10 border border-success/30 px-2 py-0.5 text-xs font-medium text-success">
                  <BadgeCheck size={12} />
                  {t('savingsGoals.completed')}
                </span>
              )}
            </h3>
            <p className="text-sm text-muted-foreground">
              <span className="font-semibold text-foreground data-mono">
                {formatIDR(goal.currentAmount)}
              </span>{' '}
              / {formatIDR(goal.targetAmount)}
            </p>
          </div>
        </div>
        <div className="flex gap-1">
          <Button
            variant="ghost"
            size="icon"
            onClick={() => onEdit(goal)}
            aria-label={t('common.edit')}
          >
            <Pencil size={16} />
          </Button>
          <Button
            variant="ghost"
            size="icon"
            onClick={() => onDelete(goal)}
            aria-label={t('common.delete')}
            className="text-destructive hover:text-destructive"
          >
            <Trash2 size={16} />
          </Button>
        </div>
      </div>

      <div>
        <div className="h-2.5 w-full overflow-hidden rounded-full bg-muted/60">
          <div
            className={`h-full rounded-full transition-all ${pctColor(goal.progress)}`}
            style={{ width: `${pct}%` }}
            role="progressbar"
            aria-valuenow={Math.round(goal.progress)}
            aria-valuemin={0}
            aria-valuemax={100}
          />
        </div>
        <div className="mt-2 flex items-center justify-between text-xs text-muted-foreground">
          <span className="font-semibold text-foreground data-mono">
            {Math.round(goal.progress)}%
          </span>
          <span>
            {t('savingsGoals.remaining')}:{' '}
            <span className="font-medium text-foreground data-mono">
              {formatIDR(goal.remaining)}
            </span>
          </span>
        </div>
      </div>

      <div className="flex items-center justify-between border-t border-subtle pt-3">
        <span className="text-xs text-muted-foreground">
          {t('savingsGoals.deadline')}:{' '}
          <span className="font-medium text-foreground">
            {formatDate(goal.deadline, i18n.language)}
          </span>
          {left !== null && left >= 0 && (
            <span className="ml-1">({t('savingsGoals.daysLeft', { count: left })})</span>
          )}
        </span>
        {!goal.isCompleted && (
          <Button variant="outline" size="sm" onClick={() => onAddFunds(goal)}>
            <Plus size={14} />
            {t('savingsGoals.addFunds')}
          </Button>
        )}
      </div>
    </Card>
  );
}
