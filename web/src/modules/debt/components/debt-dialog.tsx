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
import type { CreateDebtParams, Debt, DebtType } from '../types';

type DebtDialogProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  editing: Debt | null;
  onSubmit: (values: CreateDebtParams) => Promise<void>;
  isPending: boolean;
};

export function DebtDialog({ open, onOpenChange, editing, onSubmit, isPending }: DebtDialogProps) {
  const { t } = useTranslation();

  const [type, setType] = useState<DebtType>('hutang');
  const [personName, setPersonName] = useState('');
  const [amount, setAmount] = useState('');
  const [description, setDescription] = useState('');
  const [dueDate, setDueDate] = useState('');
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (open) {
      if (editing) {
        setType(editing.type);
        setPersonName(editing.personName);
        setAmount(editing.amount);
        setDescription(editing.description ?? '');
        setDueDate(editing.dueDate ? editing.dueDate.slice(0, 10) : '');
      } else {
        setType('hutang');
        setPersonName('');
        setAmount('');
        setDescription('');
        setDueDate('');
      }
      setError(null);
    }
  }, [open, editing]);

  const handleSubmit = async () => {
    const parsed = Number(amount);
    if (!personName.trim()) {
      setError(t('debts.nameRequired'));
      return;
    }
    if (!Number.isFinite(parsed) || parsed <= 0) {
      setError(t('debts.invalidAmountError'));
      return;
    }
    setError(null);
    await onSubmit({
      type,
      personName: personName.trim(),
      amount: String(parsed),
      description: description.trim() || undefined,
      dueDate: dueDate ? new Date(`${dueDate}T00:00:00`).toISOString() : undefined,
    });
    onOpenChange(false);
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-w-md sm:rounded-2xl p-6 max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle>{editing ? t('debts.editTitle') : t('debts.addTitle')}</DialogTitle>
          <DialogDescription>{t('debts.dialogSubtitle')}</DialogDescription>
        </DialogHeader>

        <div className="flex flex-col gap-4 py-2">
          <div>
            <Label>{t('debts.type')}</Label>
            <div className="mt-1.5 grid grid-cols-2 gap-2">
              {(['hutang', 'piutang'] as DebtType[]).map(tp => (
                <button
                  key={tp}
                  type="button"
                  onClick={() => setType(tp)}
                  disabled={!!editing}
                  className={`rounded-lg border px-3 py-2 text-sm font-medium transition-colors cursor-pointer disabled:opacity-60 ${
                    type === tp
                      ? tp === 'hutang'
                        ? 'border-destructive/50 bg-destructive/10 text-destructive'
                        : 'border-success/50 bg-success/10 text-success'
                      : 'border-input text-muted-foreground hover:text-foreground'
                  }`}
                >
                  {t(`debts.type_${tp}`)}
                </button>
              ))}
            </div>
          </div>

          <div>
            <Label htmlFor="debt-name">{t('debts.personName')}</Label>
            <Input
              id="debt-name"
              placeholder={t('debts.personNamePlaceholder')}
              value={personName}
              onChange={e => setPersonName(e.target.value)}
              className="mt-1.5"
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <Label htmlFor="debt-amount">{t('debts.amount')}</Label>
              <Input
                id="debt-amount"
                inputMode="decimal"
                placeholder="500000"
                value={amount}
                onChange={e => setAmount(e.target.value)}
                className="mt-1.5"
              />
            </div>
            <div>
              <Label htmlFor="debt-due">{t('debts.dueDateOptional')}</Label>
              <Input
                id="debt-due"
                type="date"
                value={dueDate}
                onChange={e => setDueDate(e.target.value)}
                className="mt-1.5"
              />
            </div>
          </div>

          <div>
            <Label htmlFor="debt-desc">{t('common.description')}</Label>
            <Input
              id="debt-desc"
              placeholder={t('debts.descriptionPlaceholder')}
              value={description}
              onChange={e => setDescription(e.target.value)}
              className="mt-1.5"
            />
          </div>

          {error && <p className="text-sm text-destructive font-semibold">{error}</p>}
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
