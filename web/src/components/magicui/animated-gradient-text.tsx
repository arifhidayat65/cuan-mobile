import { cn } from '@cuan/ui';
import type { ComponentPropsWithoutRef } from 'react';

export interface AnimatedGradientTextProps extends ComponentPropsWithoutRef<'span'> {
  speed?: number;
  colorFrom?: string;
  colorTo?: string;
}

/**
 * Animated gradient text (adapted from Magic UI).
 * Requires the `animate-gradient` utility (keyframes defined in the design system CSS).
 */
export function AnimatedGradientText({
  children,
  className,
  speed = 1,
  colorFrom = '#5eead4',
  colorTo = '#5eead4',
  ...props
}: AnimatedGradientTextProps) {
  return (
    <span
      style={
        {
          '--bg-size': `${speed * 300}%`,
          '--color-from': colorFrom,
          '--color-to': colorTo,
        } as React.CSSProperties
      }
      className={cn(
        'animate-gradient inline bg-linear-to-r from-(--color-from) via-(--color-to) to-(--color-from) bg-size-[var(--bg-size)_100%] bg-clip-text text-transparent',
        className,
      )}
      {...props}
    >
      {children}
    </span>
  );
}
