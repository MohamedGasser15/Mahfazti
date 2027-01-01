import React from 'react';

interface BadgeProps {
  children: React.ReactNode;
  variant?: 'success' | 'danger' | 'warning' | 'info' | 'purple' | 'default';
  className?: string;
}

export const Badge: React.FC<BadgeProps> = ({
  children,
  variant = 'default',
  className = '',
}) => {
  const variantStyles = {
    success:
      'border-[#008233]/25 bg-[#00C853]/12 text-[#008233] dark:border-[#00C853]/30 dark:bg-[#00C853]/15 dark:text-[#00C853]',
    danger:
      'border-[#C62828]/25 bg-[#D32F2F]/10 text-[#C62828] dark:border-[#D32F2F]/35 dark:bg-[#D32F2F]/15 dark:text-[#EF5350]',
    warning:
      'border-[#735C00]/25 bg-[#FFD600]/20 text-[#735C00] dark:border-[#FFD600]/30 dark:bg-[#FFD600]/12 dark:text-[#FFD600]',
    info:
      'border-[#2962FF]/25 bg-[#2962FF]/10 text-[#1D4ED8] dark:border-[#2962FF]/35 dark:bg-[#2962FF]/15 dark:text-[#6690FF]',
    purple:
      'border-[var(--mf-border-strong)] bg-[var(--mf-surface-subtle)] text-[var(--mf-text-primary)]',
    default:
      'border-[var(--mf-border)] bg-[var(--mf-surface-subtle)] text-[var(--mf-text-secondary)]',
  };

  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-md border px-2 py-0.5 text-[11px] font-semibold leading-4 whitespace-nowrap ${variantStyles[variant]} ${className}`}
    >
      {children}
    </span>
  );
};
