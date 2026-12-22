import { Card, CardContent, CardHeader, CardTitle, Skeleton } from '@cuan/ui';
import { HeartPulse, Lightbulb } from 'lucide-react';
import { useTranslation } from 'react-i18next';
import { useHealthScoreQuery } from '../hooks/use-health-score-query';

const gradeStyles: Record<string, string> = {
  A: 'bg-success/15 text-success border-success/30',
  B: 'bg-primary/15 text-primary border-primary/30',
  C: 'bg-amber-500/15 text-amber-600 border-amber-500/30',
  D: 'bg-destructive/15 text-destructive border-destructive/30',
};

function scoreColor(score: number): string {
  if (score >= 80) return 'text-success';
  if (score >= 60) return 'text-primary';
  if (score >= 40) return 'text-amber-500';
  return 'text-destructive';
}

export function HealthScoreCard({ month }: { month: string }) {
  const { t } = useTranslation();
  const { data, isLoading, isError } = useHealthScoreQuery(month);
  const hs = data?.data;

  if (isLoading) {
    return (
      <Card className="flex flex-col h-full">
        <CardHeader>
          <Skeleton className="h-6 w-48" />
        </CardHeader>
        <CardContent>
          <Skeleton className="h-20 w-full" />
        </CardContent>
      </Card>
    );
  }

  if (isError || !hs) {
    return (
      <Card className="flex flex-col h-full">
        <CardContent className="flex-1 flex items-center justify-center">
          <p className="text-sm text-muted-foreground text-center py-8">
            {t('healthScore.loadError')}
          </p>
        </CardContent>
      </Card>
    );
  }

  return (
    <Card className="flex flex-col h-full">
      <CardHeader className="flex flex-row items-center justify-between space-y-0">
        <div className="flex items-center gap-2">
          <HeartPulse size={18} className="text-primary" />
          <CardTitle className="title-lg">{t('healthScore.title')}</CardTitle>
        </div>
        <span
          className={`rounded-full border px-3 py-1 text-sm font-bold ${gradeStyles[hs.grade]}`}
        >
          {hs.grade}
        </span>
      </CardHeader>

      <CardContent className="flex flex-col gap-5 flex-1">
        <div className="flex items-center gap-6">
          <div className={`text-5xl font-bold tabular-nums tracking-tight ${scoreColor(hs.score)}`}>
            {hs.score}
          </div>
          <div className="flex flex-col gap-2 text-sm flex-1">
            <div className="flex justify-between">
              <span className="text-muted-foreground">{t('healthScore.savingsRate')}</span>
              <span className="font-semibold tabular-nums">{hs.savingsRate.toFixed(1)}%</span>
            </div>
            <div className="flex justify-between">
              <span className="text-muted-foreground">{t('healthScore.budgetAdherence')}</span>
              <span className="font-semibold tabular-nums">{hs.budgetAdherence.toFixed(0)}%</span>
            </div>
            <div className="flex justify-between">
              <span className="text-muted-foreground">{t('healthScore.consistency')}</span>
              <span className="font-semibold tabular-nums">{hs.consistency.toFixed(0)}%</span>
            </div>
          </div>
        </div>

        {hs.tips.length > 0 && (
          <div className="border-t border-border/10 pt-4">
            <p className="label-caps text-muted-foreground mb-2 flex items-center gap-1.5">
              <Lightbulb size={13} />
              {t('healthScore.tipsTitle')}
            </p>
            <ul className="flex flex-col gap-1.5">
              {hs.tips.map(tip => (
                <li key={tip.slice(0, 32)} className="text-sm text-foreground/90 leading-relaxed">
                  • {tip}
                </li>
              ))}
            </ul>
          </div>
        )}
      </CardContent>
    </Card>
  );
}
