import type { LucideIcon } from 'lucide-react';
import type { ReactNode } from 'react';

type EmptyStateProps = {
  /** Lucide icon component to display */
  icon: LucideIcon;
  /** Main title text */
  title: string;
  /** Optional description text */
  description?: string;
  /** Optional call-to-action (button, link, etc.) */
  action?: ReactNode;
  /** Visual variant. Defaults to 'dashed'. */
  variant?: 'dashed' | 'card';
};

/**
 * Standardized empty state: icon + title + description + CTA.
 * Use for all "no data yet" screens to keep visual language consistent.
 */
export function EmptyState({
  icon: Icon,
  title,
  description,
  action,
  variant = 'dashed',
}: EmptyStateProps) {
  const containerClass =
    variant === 'dashed'
      ? 'rounded-xl border border-dashed border-border p-12 text-center'
      : 'rounded-2xl bg-card border border-border shadow-xs flex flex-col items-center justify-center gap-3 py-16 px-4 text-center';

  return (
    <div role="status" className={containerClass}>
      {variant === 'dashed' ? (
        <>
          <Icon size={40} className="mx-auto text-muted-foreground" strokeWidth={1.5} />
          <p className="font-semibold text-foreground mt-4">{title}</p>
          {description && (
            <p className="body-md text-muted-foreground mt-2">{description}</p>
          )}
          {action && <div className="mt-6">{action}</div>}
        </>
      ) : (
        <>
          <div className="p-4 rounded-2xl bg-muted/30 text-muted-foreground">
            <Icon size={32} strokeWidth={1.5} />
          </div>
          <div className="flex flex-col gap-1 max-w-sm">
            <p className="font-semibold text-base text-foreground">{title}</p>
            {description && (
              <p className="text-sm text-muted-foreground prose-short">{description}</p>
            )}
          </div>
          {action && <div className="mt-2">{action}</div>}
        </>
      )}
    </div>
  );
}
