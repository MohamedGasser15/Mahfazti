import React from 'react';

export interface StatStripItem {
  label: string;
  value: string | number;
  delta?: string;
  isPositive?: boolean;
  meta?: string;
}

interface StatStripProps {
  items: StatStripItem[];
  className?: string;
}

export const StatStrip: React.FC<StatStripProps> = ({ items, className = '' }) => {
  return (
    <div
      className={`rounded-xl border border-[var(--mf-border)] bg-[var(--mf-surface)] overflow-hidden ${className}`}
    >
      <div className="grid grid-cols-1 divide-y divide-[var(--mf-border)] sm:grid-cols-2 lg:grid-cols-4 sm:divide-y-0">
        {items.map((item, idx) => (
          <div
            key={idx}
            className={`px-5 py-5 2xl:px-6 2xl:py-5 min-w-0 ${
              idx % 2 === 1 ? 'sm:border-s sm:border-[var(--mf-border)]' : ''
            } ${
              idx >= 2 ? 'sm:border-t sm:border-[var(--mf-border)] lg:border-t-0' : ''
            } ${
              idx > 0 ? 'lg:border-s lg:border-[var(--mf-border)]' : ''
            }`}
          >
            <p className="text-xs sm:text-[13px] font-medium text-[var(--mf-text-secondary)] truncate">
              {item.label}
            </p>
            <div className="mt-2.5 flex items-baseline gap-2.5 flex-wrap">
              <span className="text-[26px] sm:text-[28px] 2xl:text-[32px] font-bold tracking-tight text-[var(--mf-text-primary)] tabular-nums leading-none">
                {item.value}
              </span>
            </div>
            {(item.delta || item.meta) && (
              <div className="mt-2 flex items-center gap-1.5 text-xs sm:text-[13px] flex-wrap">
                {item.delta && (
                  <span
                    className={`font-semibold tabular-nums ${
                      item.isPositive === false
                        ? 'text-[var(--mf-danger-text)]'
                        : 'text-[var(--mf-success-text)]'
                    }`}
                  >
                    {item.delta}
                  </span>
                )}
                {item.meta && (
                  <span className="text-[var(--mf-text-muted)] truncate">
                    {item.meta}
                  </span>
                )}
              </div>
            )}
          </div>
        ))}
      </div>
    </div>
  );
};
