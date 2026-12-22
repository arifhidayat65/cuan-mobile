import { useCallback, useState } from 'react';

export type DashboardWidgetId =
  | 'summary'
  | 'spending-trend'
  | 'category-breakdown'
  | 'budget-overview'
  | 'health-score'
  | 'recent-transactions';

export const ALL_WIDGETS: { id: DashboardWidgetId; labelKey: string }[] = [
  { id: 'summary', labelKey: 'dashboard.widgets.summary' },
  { id: 'spending-trend', labelKey: 'dashboard.widgets.spendingTrend' },
  { id: 'category-breakdown', labelKey: 'dashboard.widgets.categoryBreakdown' },
  { id: 'budget-overview', labelKey: 'dashboard.widgets.budgetOverview' },
  { id: 'health-score', labelKey: 'dashboard.widgets.healthScore' },
  { id: 'recent-transactions', labelKey: 'dashboard.widgets.recentTransactions' },
];

export const DEFAULT_MOBILE_WIDGETS: DashboardWidgetId[] = [
  'summary',
  'spending-trend',
  'recent-transactions',
];

const STORAGE_KEY = 'cuan-mobile-widgets';
export const MAX_MOBILE_WIDGETS = 3;

function load(): DashboardWidgetId[] {
  try {
    const raw = localStorage.getItem(STORAGE_KEY);
    if (!raw) return DEFAULT_MOBILE_WIDGETS;
    const parsed = JSON.parse(raw) as string[];
    const valid = parsed.filter((id): id is DashboardWidgetId =>
      ALL_WIDGETS.some(w => w.id === id),
    );
    // Ensure exactly 3, fill with defaults if needed
    const result = valid.slice(0, MAX_MOBILE_WIDGETS);
    for (const def of DEFAULT_MOBILE_WIDGETS) {
      if (result.length >= MAX_MOBILE_WIDGETS) break;
      if (!result.includes(def)) result.push(def);
    }
    return result;
  } catch {
    return DEFAULT_MOBILE_WIDGETS;
  }
}

export function useWidgetPreferences() {
  const [mobileWidgets, setMobileWidgets] = useState<DashboardWidgetId[]>(load);

  const toggleWidget = useCallback((id: DashboardWidgetId) => {
    setMobileWidgets(prev => {
      let next: DashboardWidgetId[];
      if (prev.includes(id)) {
        // Don't allow going below 1
        if (prev.length <= 1) return prev;
        next = prev.filter(w => w !== id);
      } else {
        // Don't allow more than MAX
        if (prev.length >= MAX_MOBILE_WIDGETS) return prev;
        next = [...prev, id];
      }
      try {
        localStorage.setItem(STORAGE_KEY, JSON.stringify(next));
      } catch {
        // ignore
      }
      return next;
    });
  }, []);

  const resetWidgets = useCallback(() => {
    setMobileWidgets(DEFAULT_MOBILE_WIDGETS);
    try {
      localStorage.setItem(STORAGE_KEY, JSON.stringify(DEFAULT_MOBILE_WIDGETS));
    } catch {
      // ignore
    }
  }, []);

  return { mobileWidgets, toggleWidget, resetWidgets };
}
