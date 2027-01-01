import React from 'react';
import { Card } from '../../../core/components/ui/Card';
import { useLocale } from '../../../core/context/LocaleContext';
import type { CategoryShare } from '../types';

export const CategoryDistribution: React.FC<{ data: CategoryShare[] }> = ({ data }) => {
  const { isAr } = useLocale();
  const total = data.reduce((sum, item) => sum + item.value, 0) || 1;
  const maxVal = Math.max(...data.map((d) => d.value), 1);

  return (
    <Card className="p-5 2xl:p-6 h-full flex flex-col">
      <div className="mb-5">
        <h3 className="text-[18px] font-bold text-[var(--mf-text-primary)] leading-snug">
          {isAr ? 'توزيع التصنيفات' : 'Category Distribution'}
        </h3>
        <p className="mt-0.5 text-[13px] text-[var(--mf-text-secondary)]">
          {isAr
            ? 'حصة كل تصنيف من إجمالي حجم المنصة.'
            : 'Share of total platform volume by category.'}
        </p>
      </div>

      <div className="flex-1 flex flex-col justify-center space-y-5">
        {data.map((item) => {
          const sharePct = (item.value / total) * 100;
          const barWidthPct = Math.max(4, (item.value / maxVal) * 100);
          return (
            <div
              key={item.name}
              className="grid grid-cols-[minmax(100px,136px)_1fr_52px] items-center gap-4"
            >
              <span className="text-[13px] 2xl:text-sm font-medium text-[var(--mf-text-primary)] truncate">
                {item.name}
              </span>
              <div className="h-4 w-full rounded bg-[var(--mf-surface-subtle)] overflow-hidden">
                <div
                  className="h-full rounded bg-[#2962FF] transition-all duration-300"
                  style={{ width: `${barWidthPct}%` }}
                />
              </div>
              <span className="text-[13px] 2xl:text-sm font-mono font-semibold text-[var(--mf-text-primary)] text-end tabular-nums">
                {sharePct.toFixed(1)}%
              </span>
            </div>
          );
        })}
      </div>
    </Card>
  );
};
