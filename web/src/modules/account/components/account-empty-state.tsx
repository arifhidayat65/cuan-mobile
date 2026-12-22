import { Link } from '@tanstack/react-router';
import { Wallet } from 'lucide-react';
import { useTranslation } from 'react-i18next';
import { EmptyState } from '@/components/empty-state';

export function AccountEmptyState() {
  const { t } = useTranslation();
  return (
    <EmptyState
      variant="card"
      icon={Wallet}
      title={t('accounts.emptyTitle')}
      description={t('accounts.emptyBody')}
      action={
        <Link
          to="/chat"
          className="mt-1 inline-flex items-center justify-center rounded-md bg-primary px-5 py-2 text-sm font-semibold text-primary-foreground transition-all hover:brightness-110 active:scale-[0.98]"
        >
          {t('accounts.addAccount')}
        </Link>
      }
    />
  );
}
