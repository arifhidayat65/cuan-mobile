import { createFileRoute, redirect } from '@tanstack/react-router';
import { authClient } from '@/core/http';
import { SavingsGoalsPage } from '@/modules/savings-goal/pages/savings-goals-page';

export const Route = createFileRoute('/savings-goals')({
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
  component: SavingsGoalsPage,
});
