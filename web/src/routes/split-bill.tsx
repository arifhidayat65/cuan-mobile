import { createFileRoute, redirect } from '@tanstack/react-router';
import { authClient } from '@/core/http';
import { SplitBillPage } from '@/modules/split-bill/pages/split-bill-page';

export const Route = createFileRoute('/split-bill')({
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
  component: SplitBillPage,
});
