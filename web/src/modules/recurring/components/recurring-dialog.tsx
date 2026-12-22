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
import { useGetAccountListQuery } from '@/modules/account/hooks/use-get-account-list-query';
import { useGetCategoriesQuery } from '@/modules/profile/hooks/use-get-categories-query';
import {
  toInputDate,
  type CreateRecurringParams,
  type RecurringFrequency,
  type RecurringItem,
  type RecurringType,
} from '../types';

type RecurringDialogProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  editing: RecurringItem | null;
  onSubmit: (values: CreateRecurringParams) => Promise<void>;
  isPending: boolean;
};

const frequencies: RecurringFrequency[] = ['daily', 'weekly', 'monthly', 'yearly'];

export function RecurringDialog({
  open,
  onOpenChange,
  editing,
  onSubmit,
  isPending,
}: RecurringDialogProps) {
  const { t } = useTranslation();
  const { data: categoriesData } = useGetCategoriesQuery();
  const { data: accountsData } = useGetAccountListQuery();
  const categories = categoriesData?.data ?? [];
  const accounts = accountsData?.data ?? [];

  const [type, setType] = useState<RecurringType>('expense');
  const [amount, setAmount] = useState('');
  const [categoryId, setCategoryId] = useState('');
  const [accountId, setAccountId] = useState('');
  const [description, setDescription] = useState('');
  const [frequency, setFrequency] = useState<RecurringFrequency>('monthly');
  const [interval, setInterval] = useState('1');
  const [startDate, setStartDate] = useState(toInputDate(new Date()));
  const [endDate, setEndDate] = useState('');
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (open) {
      if (editing) {
        setType(editing.type);
        setAmount(editing.amount);
        setCategoryId(String(editing.categoryId));
        setAccountId(editing.accountId ?? '');
        setDescription(editing.description);
        setFrequency(editing.frequency);
        setInterval(String(editing.interval));
        setStartDate(editing.startDate.slice(0, 10));
        setEndDate(editing.endDate ? editing.endDate.slice(0, 10) : '');
      } else {
        setType('expense');
        setAmount('');
        setCategoryId('');
        setAccountId('');
        setDescription('');
        setFrequency('monthly');
        setInterval('1');
        setStartDate(toInputDate(new Date()));
        setEndDate('');
      }
      setError(null);
    }
  }, [open, editing]);

  const handleSubmit = async () => {
    const parsed = Number(amount);
    if (!categoryId) {
      setError(t('recurring.selectCategoryError'));
      return;
    }
    if (!Number.isFinite(parsed) || parsed <= 0) {
      setError(t('recurring.invalidAmountError'));
      return;
    }
    const intervalNum = Number(interval);
    if (!Number.isInteger(intervalNum) || intervalNum < 1) {
      setError(t('recurring.invalidIntervalError'));
      return;
    }
    setError(null);
    await onSubmit({
      type,
      amount: String(parsed),
      categoryId: Number(categoryId),
      description: description.trim() || undefined,
      accountId: accountId || undefined,
      frequency,
      interval: intervalNum,
      startDate: new Date(`${startDate}T00:00:00`).toISOString(),
      endDate: endDate ? new Date(`${endDate}T00:00:00`).toISOString() : undefined,
    });
    onOpenChange(false);
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-w-md sm:rounded-2xl p-6 max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle>
            {editing ? t('recurring.editTitle') : t('recurring.addTitle')}
          </DialogTitle>
          <DialogDescription>{t('recurring.dialogSubtitle')}</DialogDescription>
        </DialogHeader>

        <div className="flex flex-col gap-4 py-2">
          <div>
            <Label>{t('common.type')}</Label>
            <div className="mt-1.5 grid grid-cols-2 gap-2">
              {(['expense', 'income'] as RecurringType[]).map(tp => (
                <button
                  key={tp}
                  type="button"
                  onClick={() => setType(tp)}
                  className={`rounded-lg border px-3 py-2 text-sm font-medium transition-colors cursor-pointer ${
                    type === tp
                      ? tp === 'expense'
                        ? 'border-destructive/50 bg-destructive/10 text-destructive'
                        : 'border-success/50 bg-success/10 text-success'
                      : 'border-input text-muted-foreground hover:text-foreground'
                  }`}
                >
                  {t(`transactions.type${tp === 'expense' ? 'Expense' : 'Income'}`)}
                </button>
              ))}
            </div>
          </div>

          <div>
            <Label htmlFor="rec-desc">{t('common.description')}</Label>
            <Input
              id="rec-desc"
              placeholder={t('recurring.descriptionPlaceholder')}
              value={description}
              onChange={e => setDescription(e.target.value)}
              className="mt-1.5"
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <Label htmlFor="rec-amount">{t('recurring.amount')}</Label>
              <Input
                id="rec-amount"
                inputMode="decimal"
                placeholder="500000"
                value={amount}
                onChange={e => setAmount(e.target.value)}
                className="mt-1.5"
              />
            </div>
            <div>
              <Label htmlFor="rec-category">{t('common.category')}</Label>
              <select
                id="rec-category"
                value={categoryId}
                onChange={e => setCategoryId(e.target.value)}
                className="mt-1.5 w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
              >
                <option value="">{t('recurring.chooseCategory')}</option>
                {categories.map(c => (
                  <option key={c.id} value={c.id}>
                    {c.label}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div>
            <Label htmlFor="rec-account">{t('transactions.filterAccount')}</Label>
            <select
              id="rec-account"
              value={accountId}
              onChange={e => setAccountId(e.target.value)}
              className="mt-1.5 w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
            >
              <option value="">{t('recurring.defaultAccount')}</option>
              {accounts.map(a => (
                <option key={a.id} value={a.id}>
                  {a.name}
                </option>
              ))}
            </select>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <Label htmlFor="rec-freq">{t('recurring.frequency')}</Label>
              <select
                id="rec-freq"
                value={frequency}
                onChange={e => setFrequency(e.target.value as RecurringFrequency)}
                className="mt-1.5 w-full rounded-md border border-input bg-background px-3 py-2 text-sm"
              >
                {frequencies.map(f => (
                  <option key={f} value={f}>
                    {t(`recurring.freq_${f}`)}
                  </option>
                ))}
              </select>
            </div>
            <div>
              <Label htmlFor="rec-interval">{t('recurring.every')}</Label>
              <Input
                id="rec-interval"
                type="number"
                min={1}
                max={365}
                value={interval}
                onChange={e => setInterval(e.target.value)}
                className="mt-1.5"
              />
            </div>
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <Label htmlFor="rec-start">{t('recurring.startDate')}</Label>
              <Input
                id="rec-start"
                type="date"
                value={startDate}
                onChange={e => setStartDate(e.target.value)}
                className="mt-1.5"
              />
            </div>
            <div>
              <Label htmlFor="rec-end">{t('recurring.endDateOptional')}</Label>
              <Input
                id="rec-end"
                type="date"
                value={endDate}
                onChange={e => setEndDate(e.target.value)}
                className="mt-1.5"
              />
            </div>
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
