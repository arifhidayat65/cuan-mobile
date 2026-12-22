import { Camera, Loader2 } from 'lucide-react';
import { useRef, useState } from 'react';
import { useTranslation } from 'react-i18next';
import { useScanReceiptMutation } from '../hooks/use-scan-receipt-mutation';
import {
  isSupportedReceiptImage,
  parseImageDataUrl,
  type ReceiptScanDraft,
} from '../utils/receipt-scan';

type Props = {
  onDraft: (draft: ReceiptScanDraft) => void;
};

const priceFormatter = new Intl.NumberFormat('id-ID');

/**
 * "Scan Struk" picker: the user photographs/uploads a receipt, the backend
 * vision model turns it into a draft, and the parent form is prefilled for
 * review. Nothing is saved until the user submits the form itself.
 */
export function ReceiptScanInput({ onDraft }: Props) {
  const { t } = useTranslation();
  const inputRef = useRef<HTMLInputElement>(null);
  const { mutateAsync: scanReceipt, isPending } = useScanReceiptMutation();

  const [previewUrl, setPreviewUrl] = useState<string | null>(null);
  const [items, setItems] = useState<ReceiptScanDraft['items']>([]);
  const [error, setError] = useState<string | null>(null);
  const [success, setSuccess] = useState(false);

  // Receipts can repeat identical lines; suffix duplicates so keys stay unique.
  const itemKeys = (() => {
    const seen = new Map<string, number>();
    return items.map(item => {
      const base = `${item.name}|${item.qty}|${item.price}`;
      const occurrence = (seen.get(base) ?? 0) + 1;
      seen.set(base, occurrence);
      return `${base}|${occurrence}`;
    });
  })();

  const handleFile = (file: File) => {
    setError(null);
    setSuccess(false);
    setItems([]);

    if (!isSupportedReceiptImage(file.type, file.size)) {
      setError(t('transactions.scanReceiptInvalidFile'));
      return;
    }

    const reader = new FileReader();
    reader.onload = async () => {
      const dataUrl = typeof reader.result === 'string' ? reader.result : null;
      if (!dataUrl) {
        setError(t('transactions.scanReceiptFailed'));
        return;
      }
      setPreviewUrl(dataUrl);
      const parsed = parseImageDataUrl(dataUrl);
      if (!parsed) {
        setError(t('transactions.scanReceiptFailed'));
        return;
      }
      try {
        const draft = await scanReceipt({
          imageBase64: parsed.base64,
          mimeType: parsed.mimeType,
        });
        setItems(draft.items);
        setSuccess(true);
        onDraft(draft);
      } catch (err) {
        setError(err instanceof Error ? err.message : t('transactions.scanReceiptFailed'));
      }
    };
    reader.onerror = () => setError(t('transactions.scanReceiptFailed'));
    reader.readAsDataURL(file);
  };

  return (
    <div className="flex flex-col gap-3 rounded-xl border border-dashed border-border bg-muted/30 p-4">
      <div className="flex items-center justify-between gap-3">
        <div className="flex flex-col gap-0.5">
          <span className="text-sm font-medium text-foreground">
            {t('transactions.scanReceipt')}
          </span>
          <span className="text-xs text-muted-foreground">{t('transactions.scanReceiptHint')}</span>
        </div>
        <button
          type="button"
          disabled={isPending}
          onClick={() => inputRef.current?.click()}
          className="inline-flex shrink-0 items-center gap-1.5 rounded-md bg-primary px-3 py-2 text-xs font-semibold text-primary-foreground transition-all hover:bg-primary/90 active:scale-[0.98] disabled:cursor-not-allowed disabled:opacity-50"
        >
          {isPending ? <Loader2 size={14} className="animate-spin" /> : <Camera size={14} />}
          {isPending ? t('transactions.scanningReceipt') : t('transactions.scanReceipt')}
        </button>
        <input
          ref={inputRef}
          type="file"
          accept="image/jpeg,image/png,image/webp"
          capture="environment"
          className="hidden"
          onChange={e => {
            const file = e.target.files?.[0];
            if (file) handleFile(file);
            e.target.value = '';
          }}
        />
      </div>

      {previewUrl && (
        <img
          src={previewUrl}
          alt={t('transactions.scanReceipt')}
          className="max-h-44 w-auto self-start rounded-lg border border-border object-contain"
        />
      )}

      {success && items.length > 0 && (
        <div className="flex flex-col gap-1">
          <p className="text-xs font-medium text-foreground">
            {t('transactions.scanReceiptItems', { count: items.length })}
          </p>
          <ul className="flex flex-col gap-0.5">
            {items.map((item, idx) => (
              <li
                key={itemKeys[idx]}
                className="flex items-baseline justify-between gap-3 text-xs text-muted-foreground"
              >
                <span>
                  {item.name} × {item.qty}
                </span>
                <span className="data-mono">Rp {priceFormatter.format(item.price)}</span>
              </li>
            ))}
          </ul>
        </div>
      )}

      {success && (
        <p className="text-xs text-muted-foreground">{t('transactions.scanReceiptSuccess')}</p>
      )}

      {error && (
        <p className="text-sm text-destructive font-medium bg-destructive/10 p-3 rounded-lg">
          {error}
        </p>
      )}
    </div>
  );
}
