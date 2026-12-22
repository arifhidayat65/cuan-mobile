import { createFileRoute, redirect } from '@tanstack/react-router';
import { authClient } from '@/core/http';
import { DebtsPage } from '@/modules/debt/pages/debts-page';

export const Route = createFileRoute('/debts')({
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
  component: DebtsPage,
});
