import { createFileRoute, redirect } from '@tanstack/react-router';
import { authClient } from '@/core/http';
import { BudgetsPage } from '@/modules/budget/pages/budgets-page';

export const Route = createFileRoute('/budgets')({
  beforeLoad: async () => {
    try {
      const { data: session } = await authClient.getSession();
      if (!session) {
        throw redirect({ to: '/login' });
      }
    } catch {
      throw redirect({ to: '/login' });
    }
  },
  component: BudgetsPage,
});
