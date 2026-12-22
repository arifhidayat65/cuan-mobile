import { createFileRoute, redirect } from '@tanstack/react-router';
import { authClient } from '@/core/http';
import { RecurringPage } from '@/modules/recurring/pages/recurring-page';

export const Route = createFileRoute('/recurring')({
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
  component: RecurringPage,
});
