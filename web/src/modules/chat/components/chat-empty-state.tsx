import { Bot } from 'lucide-react';
import { useTranslation } from 'react-i18next';

type ChatEmptyStateProps = {
  onSuggestion: (text: string) => void;
};

export function ChatEmptyState({ onSuggestion }: ChatEmptyStateProps) {
  const { t } = useTranslation();
  const suggestions = [t('chat.suggestion1'), t('chat.suggestion2'), t('chat.suggestion3')];
  return (
    <div
      role="status"
      className="flex flex-col items-center justify-center min-h-[55dvh] gap-4 text-muted-foreground select-none px-4"
    >
      <div className="flex items-center justify-center w-16 h-16 rounded-2xl bg-card border border-primary/20 text-primary">
        <Bot size={28} strokeWidth={1.5} />
      </div>
      <div className="text-center space-y-1">
        <p className="headline-sm text-foreground">{t('chat.emptyGreeting')}</p>
        <p className="body-md text-muted-foreground prose-short">{t('chat.emptyHint')}</p>
      </div>
      <div className="flex flex-col gap-2 mt-2 w-full max-w-[280px]">
        {suggestions.map(suggestion => (
          <button
            key={suggestion}
            type="button"
            onClick={() => onSuggestion(suggestion)}
            className="rounded-xl border border-tertiary/20 bg-transparent px-4 py-3 body-md text-left text-foreground hover:bg-muted/40 hover:border-tertiary/40 transition-all duration-200 cursor-pointer focus-visible:outline-none focus-visible:ring-1 focus-visible:ring-ring"
          >
            {suggestion}
          </button>
        ))}
      </div>
    </div>
  );
}
