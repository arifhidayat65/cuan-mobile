import {
  Button,
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
  Input,
  Label,
} from '@cuan/ui';
import { useEffect, useState } from 'react';
import { useTranslation } from 'react-i18next';
import { formatIDR } from '../types';

type AddFundsDialogProps = {
  goal: { id: string; name: string; currentAmount: string } | null;
  onOpenChange: (open: boolean) => void;
  onSubmit: (values: { id: string; amount: string }) => Promise<void>;
  isPending: boolean;
};

export function AddFundsDialog({ goal, onOpenChange, onSubmit, isPending }: AddFundsDialogProps) {
  const { t } = useTranslation();
  const [amount, setAmount] = useState('');
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (goal) {
      setAmount('');
      setError(null);
    }
  }, [goal]);

  const handleSubmit = async () => {
    if (!goal) return;
    const parsed = Number(amount);
    if (!Number.isFinite(parsed) || parsed <= 0) {
      setError(t('savingsGoals.invalidAmountError'));
      return;
    }
    setError(null);
    await onSubmit({ id: goal.id, amount: String(parsed) });
    onOpenChange(false);
  };

  return (
    <Dialog open={!!goal} onOpenChange={onOpenChange}>
      <DialogContent className="max-w-sm sm:rounded-2xl p-6">
        <DialogHeader>
          <DialogTitle>{t('savingsGoals.addFunds')}</DialogTitle>
          <DialogDescription>
            {goal && (
              <>
                {goal.name} · {t('savingsGoals.currentSaved')}: {formatIDR(goal.currentAmount)}
              </>
            )}
          </DialogDescription>
        </DialogHeader>

        <div className="py-2">
          <Label htmlFor="af-amount">{t('savingsGoals.fundAmount')}</Label>
          <Input
            id="af-amount"
            inputMode="decimal"
            placeholder="500000"
            value={amount}
            onChange={e => setAmount(e.target.value)}
            className="mt-1.5"
            autoFocus
          />
          {error && <p className="mt-2 text-sm text-destructive font-semibold">{error}</p>}
        </div>

        <DialogFooter>
          <Button variant="ghost" onClick={() => onOpenChange(false)} disabled={isPending}>
            {t('common.cancel')}
          </Button>
          <Button onClick={handleSubmit} disabled={isPending}>
            {isPending ? t('common.loading') : t('common.save')}
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
