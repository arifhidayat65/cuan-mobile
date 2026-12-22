import { Card, CardContent, CardHeader, CardTitle, Skeleton } from '@cuan/ui';
import { Link } from '@tanstack/react-router';
import { useTranslation } from 'react-i18next';
import { useGetBudgetListQuery } from '@/modules/budget/hooks/use-get-budget-list-query';
import { currentMonthString, formatIDR } from '@/modules/budget/types';

export function BudgetOverview() {
  const { t } = useTranslation();
  const { data, isLoading } = useGetBudgetListQuery(currentMonthString());
  const budgets = (data?.data ?? []).slice(0, 4);

  return (
    <Card className="flex flex-col h-full">
      <CardHeader className="flex flex-row items-center justify-between space-y-0">
        <CardTitle className="title-lg">{t('budgets.widgetTitle')}</CardTitle>
        <Link
          to="/budgets"
          className="text-xs font-medium text-primary hover:text-primary/80 transition-colors"
        >
          {t('budgets.widgetViewAll')}
        </Link>
      </CardHeader>

      <CardContent className="flex flex-col gap-4 flex-1">
        {isLoading ? (
          <div className="flex flex-col gap-3">
            {[0, 1, 2].map(i => (
              <Skeleton key={i} className="h-10 w-full" />
            ))}
          </div>
        ) : budgets.length === 0 ? (
          <div className="flex-1 flex flex-col items-center justify-center py-4 gap-2">
            <p className="text-sm font-medium text-foreground">{t('budgets.widgetEmpty')}</p>
            <Link
              to="/budgets"
              className="text-xs font-medium text-primary hover:underline underline-offset-4 transition-colors"
            >
              {t('budgets.widgetViewAll')}
            </Link>
          </div>
        ) : (
          <div className="flex flex-col gap-4">
            {budgets.map(b => {
              const percent = Math.min(b.percentUsed, 100);
              const barColor = b.isOverBudget
                ? 'bg-destructive'
                : percent >= 80
                  ? 'bg-amber-500'
                  : 'bg-primary';
              return (
                <div key={b.id}>
                  <div className="flex items-center justify-between text-sm mb-1.5">
                    <span className="font-medium text-foreground">{b.categoryLabel}</span>
                    <span className="text-muted-foreground tabular-nums">
                      {formatIDR(b.spent)} <span className="text-xs">/ {formatIDR(b.amount)}</span>
                    </span>
                  </div>
                  <div className="h-2 w-full rounded-full bg-muted overflow-hidden">
                    <div
                      className={`h-full rounded-full ${barColor}`}
                      style={{ width: `${percent}%` }}
                    />
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </CardContent>
    </Card>
  );
}
