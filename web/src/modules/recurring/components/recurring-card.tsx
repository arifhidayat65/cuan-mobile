import { Button, Card } from '@cuan/ui';
import { ArrowDownLeft, ArrowUpRight, Pencil, Repeat, Trash2 } from 'lucide-react';
import { useTranslation } from 'react-i18next';
import { formatDate, formatIDR, type RecurringItem } from '../types';

type RecurringCardProps = {
  item: RecurringItem;
  onEdit: (item: RecurringItem) => void;
  onDelete: (item: RecurringItem) => void;
  onToggle: (item: RecurringItem) => void;
  isToggling: boolean;
};

const frequencyColors: Record<string, string> = {
  daily: 'bg-sky-500/10 text-sky-600 border-sky-500/30',
  weekly: 'bg-violet-500/10 text-violet-600 border-violet-500/30',
  monthly: 'bg-primary/10 text-primary border-primary/30',
  yearly: 'bg-amber-500/10 text-amber-600 border-amber-500/30',
};

export function RecurringCard({
  item,
  onEdit,
  onDelete,
  onToggle,
  isToggling,
}: RecurringCardProps) {
  const { t, i18n } = useTranslation();
  const isExpense = item.type === 'expense';

  return (
    <Card
      className={`p-5 flex flex-col gap-4 transition-opacity ${item.isActive ? '' : 'opacity-60'}`}
    >
      <div className="flex items-start justify-between gap-3">
        <div className="flex items-center gap-3">
          <div
            className={`flex h-10 w-10 items-center justify-center rounded-xl ${
              isExpense ? 'bg-destructive/10 text-destructive' : 'bg-success/10 text-success'
            }`}
          >
            {isExpense ? <ArrowUpRight size={18} /> : <ArrowDownLeft size={18} />}
          </div>
          <div>
            <h3 className="title-lg text-foreground">{item.description || item.categoryLabel}</h3>
            <p className="text-sm text-muted-foreground">
              <span className="font-semibold text-foreground data-mono">
                {formatIDR(item.amount)}
              </span>{' '}
              · {item.categoryLabel}
            </p>
          </div>
        </div>
        <div className="flex gap-1">
          <Button
            variant="ghost"
            size="icon"
            onClick={() => onEdit(item)}
            aria-label={t('common.edit')}
          >
            <Pencil size={16} />
          </Button>
          <Button
            variant="ghost"
            size="icon"
            onClick={() => onDelete(item)}
            aria-label={t('common.delete')}
            className="text-destructive hover:text-destructive"
          >
            <Trash2 size={16} />
          </Button>
        </div>
      </div>

      <div className="flex items-center justify-between border-t border-subtle pt-3">
        <div className="flex items-center gap-2">
          <span
            className={`inline-flex items-center gap-1 rounded-full border px-2.5 py-0.5 text-xs font-medium ${frequencyColors[item.frequency] ?? ''}`}
          >
            <Repeat size={12} />
            {item.interval > 1 ? `${item.interval}x ` : ''}
            {t(`recurring.freq_${item.frequency}`)}
          </span>
          {!item.isActive && (
            <span className="rounded-full bg-muted px-2.5 py-0.5 text-xs font-medium text-muted-foreground">
              {t('recurring.paused')}
            </span>
          )}
        </div>
        <button
          type="button"
          onClick={() => onToggle(item)}
          disabled={isToggling}
          className="relative h-6 w-11 rounded-full bg-muted transition-colors data-[active=true]:bg-primary cursor-pointer disabled:opacity-50"
          data-active={item.isActive}
          role="switch"
          aria-checked={item.isActive}
          aria-label={t('recurring.toggleActive')}
        >
          <span
            className={`absolute top-0.5 h-5 w-5 rounded-full bg-white shadow transition-all ${
              item.isActive ? 'left-[22px]' : 'left-0.5'
            }`}
          />
        </button>
      </div>

      <div className="flex items-center justify-between text-xs text-muted-foreground">
        <span>
          {t('recurring.nextDue')}:{' '}
          <span className="font-medium text-foreground">
            {formatDate(item.nextDue, i18n.language)}
          </span>
        </span>
        {item.accountName && <span>{item.accountName}</span>}
      </div>
    </Card>
  );
}
