import { Button, Input, Label, Skeleton } from '@cuan/ui';
import { Receipt, Trash2, Users } from 'lucide-react';
import { useMemo, useState } from 'react';
import { useTranslation } from 'react-i18next';
import { useGetCategoriesQuery } from '@/modules/profile/hooks/use-get-categories-query';
import { useCreateTransactionMutation } from '@/modules/tx/hooks/use-create-transaction-mutation';

function formatIDR(value: number | string): string {
  return new Intl.NumberFormat('id-ID', {
    style: 'currency',
    currency: 'IDR',
    minimumFractionDigits: 0,
  }).format(Number(value));
}

type Person = { id: number; name: string; custom: string };

export function SplitBillPage() {
  const { t } = useTranslation();
  const [total, setTotal] = useState('');
  const [taxPct, setTaxPct] = useState('0');
  const [tipPct, setTipPct] = useState('0');
  const [mode, setMode] = useState<'equal' | 'custom'>('equal');
  const [people, setPeople] = useState<Person[]>([
    { id: 1, name: '', custom: '' },
    { id: 2, name: '', custom: '' },
  ]);
  const [description, setDescription] = useState('');
  const [saved, setSaved] = useState(false);

  const { data: categoriesData } = useGetCategoriesQuery();
  const categories = categoriesData?.data ?? [];
  const { mutateAsync: createTx, isPending: isSaving } = useCreateTransactionMutation();

  const totalNum = Number(total) || 0;
  const taxNum = (Number(taxPct) || 0) / 100;
  const tipNum = (Number(tipPct) || 0) / 100;
  const grandTotal = Math.round(totalNum * (1 + taxNum + tipNum));

  const perPerson = useMemo(() => {
    if (mode === 'equal') {
      const n = people.length || 1;
      const each = Math.round(grandTotal / n);
      return people.map(p => ({ ...p, share: each }));
    }
    // custom: proportional to entered custom amounts
    const customs = people.map(p => Number(p.custom) || 0);
    const sumCustom = customs.reduce((a, b) => a + b, 0);
    return people.map((p, i) => ({
      ...p,
      share: sumCustom > 0 ? Math.round((customs[i] / sumCustom) * grandTotal) : 0,
    }));
  }, [mode, people, grandTotal]);

  const addPerson = () =>
    setPeople(p => [...p, { id: Math.max(...p.map(x => x.id), 0) + 1, name: '', custom: '' }]);

  const removePerson = (id: number) =>
    setPeople(p => (p.length > 1 ? p.filter(x => x.id !== id) : p));

  const updatePerson = (id: number, patch: Partial<Person>) =>
    setPeople(p => p.map(x => (x.id === id ? { ...x, ...patch } : x)));

  const myShare = perPerson[0]?.share ?? 0;

  const handleSave = async () => {
    if (myShare <= 0) return;
    // pick a food-ish category, fallback to first
    const cat = categories.find(c => /makan|food|kuliner/i.test(c.label)) ?? categories[0];
    if (!cat) return;
    await createTx({
      type: 'expense',
      amount: myShare,
      categoryId: cat.id,
      description: description.trim() || t('splitBill.defaultDescription'),
      date: new Date().toISOString().slice(0, 10),
    });
    setSaved(true);
  };

  return (
    <div className="flex flex-col flex-1 min-h-0 overflow-y-auto">
      <div className="px-5 pt-10 pb-28 lg:pb-10 sm:px-8 lg:px-16 xl:px-20 max-w-[960px] mx-auto w-full flex flex-col gap-8">
        <div className="pb-3 border-b border-subtle">
          <h1 className="display-lg-mobile lg:headline-md text-foreground">
            {t('splitBill.title')}
          </h1>
          <p className="body-md text-muted-foreground mt-2 prose-short">
            {t('splitBill.subtitle')}
          </p>
        </div>

        {saved && (
          <div className="rounded-xl border border-success/30 bg-success/5 px-5 py-4 text-sm font-medium text-foreground">
            {t('splitBill.savedMessage', { amount: formatIDR(myShare) })}
          </div>
        )}

        <div className="grid gap-6 lg:grid-cols-2">
          {/* Inputs */}
          <div className="flex flex-col gap-4 rounded-xl border border-border bg-card p-5">
            <div>
              <Label htmlFor="sb-total">{t('splitBill.totalBill')}</Label>
              <Input
                id="sb-total"
                inputMode="decimal"
                placeholder="250000"
                value={total}
                onChange={e => setTotal(e.target.value)}
                className="mt-1.5"
              />
            </div>
            <div className="grid grid-cols-2 gap-3">
              <div>
                <Label htmlFor="sb-tax">{t('splitBill.taxPct')}</Label>
                <Input
                  id="sb-tax"
                  inputMode="decimal"
                  value={taxPct}
                  onChange={e => setTaxPct(e.target.value)}
                  className="mt-1.5"
                />
              </div>
              <div>
                <Label htmlFor="sb-tip">{t('splitBill.tipPct')}</Label>
                <Input
                  id="sb-tip"
                  inputMode="decimal"
                  value={tipPct}
                  onChange={e => setTipPct(e.target.value)}
                  className="mt-1.5"
                />
              </div>
            </div>

            <div>
              <Label>{t('splitBill.mode')}</Label>
              <div className="mt-1.5 grid grid-cols-2 gap-2">
                {(['equal', 'custom'] as const).map(m => (
                  <button
                    key={m}
                    type="button"
                    onClick={() => setMode(m)}
                    className={`rounded-lg border px-3 py-2 text-sm font-medium transition-colors cursor-pointer ${
                      mode === m
                        ? 'border-primary/50 bg-primary/10 text-primary'
                        : 'border-input text-muted-foreground hover:text-foreground'
                    }`}
                  >
                    {t(`splitBill.mode_${m}`)}
                  </button>
                ))}
              </div>
            </div>

            <div>
              <div className="flex items-center justify-between">
                <Label>{t('splitBill.people')}</Label>
                <Button variant="ghost" size="sm" onClick={addPerson}>
                  + {t('splitBill.addPerson')}
                </Button>
              </div>
              <div className="mt-2 flex flex-col gap-2">
                {people.map(p => (
                  <div key={p.id} className="flex items-center gap-2">
                    <Input
                      placeholder={t('splitBill.personName', { n: p.id })}
                      value={p.name}
                      onChange={e => updatePerson(p.id, { name: e.target.value })}
                      className="flex-1"
                    />
                    {mode === 'custom' && (
                      <Input
                        inputMode="decimal"
                        placeholder={t('splitBill.customAmount')}
                        value={p.custom}
                        onChange={e => updatePerson(p.id, { custom: e.target.value })}
                        className="w-28"
                      />
                    )}
                    <Button
                      variant="ghost"
                      size="icon"
                      onClick={() => removePerson(p.id)}
                      disabled={people.length <= 1}
                      aria-label={t('common.delete')}
                      className="text-destructive hover:text-destructive shrink-0"
                    >
                      <Trash2 size={16} />
                    </Button>
                  </div>
                ))}
              </div>
            </div>
          </div>

          {/* Result */}
          <div className="flex flex-col gap-4 rounded-xl border border-border bg-card p-5 h-fit">
            <div className="flex items-center gap-2 text-muted-foreground">
              <Receipt size={16} />
              <span className="text-sm font-medium">{t('splitBill.result')}</span>
            </div>
            <div className="flex items-baseline justify-between">
              <span className="text-sm text-muted-foreground">{t('splitBill.grandTotal')}</span>
              <span className="text-2xl font-bold text-foreground data-mono">
                {formatIDR(grandTotal)}
              </span>
            </div>
            <div className="border-t border-subtle pt-3 flex flex-col gap-2">
              <div className="flex items-center gap-2 text-sm text-muted-foreground">
                <Users size={14} />
                {t('splitBill.perPerson')}
              </div>
              {perPerson.map(p => (
                <div
                  key={p.id}
                  className={`flex items-center justify-between rounded-lg px-3 py-2 ${
                    p.id === perPerson[0]?.id
                      ? 'bg-primary/10 border border-primary/30'
                      : 'bg-muted/40'
                  }`}
                >
                  <span className="text-sm font-medium text-foreground">
                    {p.name || t('splitBill.personName', { n: p.id })}
                    {p.id === perPerson[0]?.id && (
                      <span className="ml-2 text-xs text-primary font-semibold">
                        ({t('splitBill.you')})
                      </span>
                    )}
                  </span>
                  <span className="text-sm font-semibold text-foreground data-mono">
                    {formatIDR(p.share)}
                  </span>
                </div>
              ))}
            </div>

            <div className="border-t border-subtle pt-4 flex flex-col gap-3">
              <div>
                <Label htmlFor="sb-desc">{t('splitBill.expenseDescription')}</Label>
                <Input
                  id="sb-desc"
                  placeholder={t('splitBill.defaultDescription')}
                  value={description}
                  onChange={e => setDescription(e.target.value)}
                  className="mt-1.5"
                />
              </div>
              <Button onClick={handleSave} disabled={isSaving || myShare <= 0}>
                {isSaving
                  ? t('common.loading')
                  : t('splitBill.saveMyShare', { amount: formatIDR(myShare) })}
              </Button>
              <p className="text-xs text-muted-foreground">{t('splitBill.saveHint')}</p>
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}

export function SplitBillSkeleton() {
  return <Skeleton className="h-64 rounded-xl" />;
}
