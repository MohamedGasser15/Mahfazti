import React from 'react';
import { ThreeDotLoader } from './ThreeDotLoader';

interface ButtonProps extends React.ButtonHTMLAttributes<HTMLButtonElement> {
  variant?: 'primary' | 'secondary' | 'danger' | 'outline' | 'ghost' | 'warning';
  size?: 'sm' | 'md' | 'lg';
  children: React.ReactNode;
  isLoading?: boolean;
  loadingText?: string;
}

export const Button: React.FC<ButtonProps> = ({
  variant = 'primary',
  size = 'md',
  children,
  isLoading = false,
  loadingText,
  className = '',
  disabled,
  ...props
}) => {
  const baseStyles =
    'inline-flex items-center justify-center font-medium rounded-lg transition-colors duration-150 cursor-pointer disabled:opacity-50 disabled:cursor-not-allowed whitespace-nowrap focus-visible:ring-2 focus-visible:ring-[var(--mf-focus)] focus-visible:ring-offset-1 focus-visible:ring-offset-[var(--mf-surface)]';

  const sizeStyles = {
    sm: 'px-3 py-1.5 text-[13px] gap-1.5 min-h-[34px]',
    md: 'px-4 py-2 text-sm gap-2 min-h-[40px]',
    lg: 'px-5 py-2.5 text-sm gap-2 min-h-[44px]',
  };

  const variantStyles = {
    primary:
      'bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] hover:opacity-90 border border-transparent',
    secondary:
      'bg-[var(--mf-surface-subtle)] text-[var(--mf-text-primary)] hover:bg-[var(--mf-hover)] border border-[var(--mf-border)]',
    danger:
      'bg-transparent text-[var(--mf-danger-text)] hover:bg-[#D32F2F]/10 border border-[#D32F2F]/30',
    warning:
      'bg-transparent text-[var(--mf-warning-text)] hover:bg-[#FFD600]/15 border border-[#FFD600]/45',
    outline:
      'bg-transparent text-[var(--mf-text-primary)] hover:bg-[var(--mf-hover)] border border-[var(--mf-border)]',
    ghost:
      'bg-transparent text-[var(--mf-text-secondary)] hover:bg-[var(--mf-hover)] hover:text-[var(--mf-text-primary)] border border-transparent',
  };

  return (
    <button
      className={`${baseStyles} ${sizeStyles[size]} ${variantStyles[variant]} ${className}`}
      disabled={disabled || isLoading}
      {...props}
    >
      {isLoading ? (
        <span className="flex items-center justify-center py-0.5">
          <ThreeDotLoader size={size} />
          {loadingText ? <span className="sr-only">{loadingText}</span> : null}
        </span>
      ) : (
        children
      )}
    </button>
  );
};
