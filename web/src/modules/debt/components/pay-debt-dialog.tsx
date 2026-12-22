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
import { formatIDR, type Debt } from '../types';

type PayDebtDialogProps = {
  debt: Debt | null;
  onOpenChange: (open: boolean) => void;
  onSubmit: (values: { id: string; amount: string }) => Promise<void>;
  isPending: boolean;
};

export function PayDebtDialog({ debt, onOpenChange, onSubmit, isPending }: PayDebtDialogProps) {
  const { t } = useTranslation();
  const [amount, setAmount] = useState('');
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (debt) {
      setAmount('');
      setError(null);
    }
  }, [debt]);

  const handleSubmit = async () => {
    if (!debt) return;
    const parsed = Number(amount);
    if (!Number.isFinite(parsed) || parsed <= 0) {
      setError(t('debts.invalidAmountError'));
      return;
    }
    setError(null);
    await onSubmit({ id: debt.id, amount: String(parsed) });
    onOpenChange(false);
  };

  const isHutang = debt?.type === 'hutang';

  return (
    <Dialog open={!!debt} onOpenChange={onOpenChange}>
      <DialogContent className="max-w-sm sm:rounded-2xl p-6">
        <DialogHeader>
          <DialogTitle>{isHutang ? t('debts.payTitle') : t('debts.receiveTitle')}</DialogTitle>
          <DialogDescription>
            {debt && (
              <>
                {debt.personName} · {t('debts.remaining')}: {formatIDR(debt.remaining)}
              </>
            )}
          </DialogDescription>
        </DialogHeader>

        <div className="py-2">
          <Label htmlFor="pd-amount">
            {isHutang ? t('debts.payAmount') : t('debts.receiveAmount')}
          </Label>
          <Input
            id="pd-amount"
            inputMode="decimal"
            placeholder="100000"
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
