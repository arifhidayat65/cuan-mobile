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
import {
  toInputDate,
  type CreateSavingsGoalParams,
  type SavingsGoal,
} from '../types';

type SavingsGoalDialogProps = {
  open: boolean;
  onOpenChange: (open: boolean) => void;
  editing: SavingsGoal | null;
  onSubmit: (values: CreateSavingsGoalParams) => Promise<void>;
  isPending: boolean;
};

const emojiOptions = ['🎯', '🏠', '🚗', '✈️', '💍', '🎓', '📱', '💰', '🏖️', '🐶'];
const colorOptions = ['#5EEAD4', '#7DD3FC', '#C4B5FD', '#FB7185', '#FBBF24', '#A3E635'];

export function SavingsGoalDialog({
  open,
  onOpenChange,
  editing,
  onSubmit,
  isPending,
}: SavingsGoalDialogProps) {
  const { t } = useTranslation();

  const [name, setName] = useState('');
  const [targetAmount, setTargetAmount] = useState('');
  const [deadline, setDeadline] = useState('');
  const [icon, setIcon] = useState(emojiOptions[0]);
  const [color, setColor] = useState(colorOptions[0]);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (open) {
      if (editing) {
        setName(editing.name);
        setTargetAmount(editing.targetAmount);
        setDeadline(editing.deadline ? editing.deadline.slice(0, 10) : '');
        setIcon(editing.icon ?? emojiOptions[0]);
        setColor(editing.color ?? colorOptions[0]);
      } else {
        setName('');
        setTargetAmount('');
        setDeadline('');
        setIcon(emojiOptions[0]);
        setColor(colorOptions[0]);
      }
      setError(null);
    }
  }, [open, editing]);

  const handleSubmit = async () => {
    const parsed = Number(targetAmount);
    if (!name.trim()) {
      setError(t('savingsGoals.nameRequired'));
      return;
    }
    if (!Number.isFinite(parsed) || parsed <= 0) {
      setError(t('savingsGoals.invalidAmountError'));
      return;
    }
    setError(null);
    await onSubmit({
      name: name.trim(),
      targetAmount: String(parsed),
      deadline: deadline ? new Date(`${deadline}T00:00:00`).toISOString() : undefined,
      icon,
      color,
    });
    onOpenChange(false);
  };

  return (
    <Dialog open={open} onOpenChange={onOpenChange}>
      <DialogContent className="max-w-md sm:rounded-2xl p-6 max-h-[90vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle>
            {editing ? t('savingsGoals.editTitle') : t('savingsGoals.addTitle')}
          </DialogTitle>
          <DialogDescription>{t('savingsGoals.dialogSubtitle')}</DialogDescription>
        </DialogHeader>

        <div className="flex flex-col gap-4 py-2">
          <div>
            <Label htmlFor="sg-name">{t('savingsGoals.name')}</Label>
            <Input
              id="sg-name"
              placeholder={t('savingsGoals.namePlaceholder')}
              value={name}
              onChange={e => setName(e.target.value)}
              className="mt-1.5"
            />
          </div>

          <div className="grid grid-cols-2 gap-3">
            <div>
              <Label htmlFor="sg-target">{t('savingsGoals.target')}</Label>
              <Input
                id="sg-target"
                inputMode="decimal"
                placeholder="5000000"
                value={targetAmount}
                onChange={e => setTargetAmount(e.target.value)}
                className="mt-1.5"
              />
            </div>
            <div>
              <Label htmlFor="sg-deadline">{t('savingsGoals.deadlineOptional')}</Label>
              <Input
                id="sg-deadline"
                type="date"
                value={deadline}
                min={toInputDate(new Date())}
                onChange={e => setDeadline(e.target.value)}
                className="mt-1.5"
              />
            </div>
          </div>

          <div>
            <Label>{t('savingsGoals.icon')}</Label>
            <div className="mt-1.5 flex flex-wrap gap-2">
              {emojiOptions.map(e => (
                <button
                  key={e}
                  type="button"
                  onClick={() => setIcon(e)}
                  className={`flex h-10 w-10 items-center justify-center rounded-xl border text-xl transition-all cursor-pointer ${
                    icon === e
                      ? 'border-primary bg-primary/10 scale-110'
                      : 'border-input hover:border-primary/50'
                  }`}
                >
                  {e}
                </button>
              ))}
            </div>
          </div>

          <div>
            <Label>{t('savingsGoals.color')}</Label>
            <div className="mt-1.5 flex flex-wrap gap-2">
              {colorOptions.map(c => (
                <button
                  key={c}
                  type="button"
                  onClick={() => setColor(c)}
                  aria-label={c}
                  className={`h-9 w-9 rounded-full transition-all cursor-pointer ${
                    color === c ? 'ring-2 ring-offset-2 ring-primary scale-110' : ''
                  }`}
                  style={{ backgroundColor: c }}
                />
              ))}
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
