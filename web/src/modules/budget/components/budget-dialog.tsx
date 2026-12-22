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
import { useGetCategoriesQuery } from '@/modules/profile/hooks/use-get-categories-query';
import type { BudgetProgress } from '../types';

type BudgetDialogProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  month: string;
  editing: BudgetProgress | null;
  onSubmit: (values: { categoryId: number; amount: string; month: string }) => Promise<void>;
  isPending: boolean;
};

export function BudgetDialog({
  open,
  onOpenChange,
  month,
  editing,
  onSubmit,
  isPending,
}: BudgetDialogProps) {
  const { t } = useTranslation();
  const { data: categoriesData } = useGetCategoriesQuery();
  const categories = categoriesData?.data ?? [];

  const [categoryId, setCategoryId] = useState('');
  const [amount, setAmount] = useState('');
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (open) {
      setCategoryId(editing ? String(editing.categoryId) : '');
      setAmount(editing ? editing.amount : '');
      setError(null);
    }
  }, [open, editing]);

  const handleSubmit = async () => {
    const parsed = Number(amount);
    if (!categoryId) {
      setError(t('budgets.selectCategoryError'));
      return;
    }
    if (!Number.isFinite(parsed) || parsed <= 0) {
      setError(t('budgets.invalidAmountError'));
      return;
    }
    setError(null);
    await onSubmit({ categoryId: Number(categoryId), amount: String(parsed), month });
    onOpenChange(false);
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-w-md sm:rounded-2xl p-6">
        <DialogHeader>
          <DialogTitle>{editing ? t('budgets.editBudget') : t('budgets.addBudget')}</DialogTitle>
          <DialogDescription>{t('budgets.dialogSubtitle')}</DialogDescription>
        </DialogHeader>

        <div className="flex flex-col gap-4 py-2">
          <div>
            <Label htmlFor="budget-category">{t('common.category')}</Label>
            <select
              id="budget-category"
              value={categoryId}
              disabled={!!editing}
              onChange={e => setCategoryId(e.target.value)}
              className="mt-1.5 w-full rounded-md border border-input bg-background px-3 py-2 text-sm disabled:opacity-60"
            >
              <option value="">{t('budgets.chooseCategory')}</option>
              {categories
                .filter(c => {
                  // Budgets track spending — exclude income-like categories
                  // (spent only counts expenses, so income budgets show Rp 0).
                  const name = (c.name || c.label || '').toLowerCase();
                  return !/gaji|salary|bonus|pendapatan|income|pemasukan|investasi|hadiah/.test(
                    name,
                  );
                })
                .map(c => (
                  <option key={c.id} value={c.id}>
                    {c.label}
                  </option>
                ))}
            </select>
          </div>
          <div>
            <Label htmlFor="budget-amount">{t('budgets.monthlyLimit')}</Label>
            <Input
              id="budget-amount"
              inputMode="decimal"
              placeholder="500000"
              value={amount}
              onChange={e => setAmount(e.target.value)}
              className="mt-1.5"
              autoFocus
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
