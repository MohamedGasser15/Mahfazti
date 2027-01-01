import React from 'react';
import { StatStrip } from '../../../core/components/ui/StatStrip';

export interface CategoriesKpiStats {
  all: number;
  expenses: number;
  income: number;
  archived: number;
}

interface CategoriesKpiCardsProps {
  stats: CategoriesKpiStats;
  isLoading: boolean;
  hasCategories: boolean;
  isAr: boolean;
}

export const CategoriesKpiCards: React.FC<CategoriesKpiCardsProps> = ({
  stats,
  isLoading,
  hasCategories,
  isAr,
}) => {
  const showSkeleton = isLoading && !hasCategories;
  const expensePct = stats.all > 0 ? Math.round((stats.expenses / stats.all) * 100) : 0;
  const incomePct = stats.all > 0 ? Math.round((stats.income / stats.all) * 100) : 0;
  const archivedPct = stats.all > 0 ? Math.round((stats.archived / stats.all) * 100) : 0;

  return (
    <StatStrip
      items={[
        {
          label: isAr ? 'إجمالي التصنيفات' : 'Total Categories',
          value: showSkeleton ? '—' : stats.all.toLocaleString(),
          meta: isAr ? 'نظام ومخصصة' : 'system & custom',
        },
        {
          label: isAr ? 'تصنيفات المصاريف' : 'Expense Categories',
          value: showSkeleton ? '—' : stats.expenses.toLocaleString(),
          delta: showSkeleton ? undefined : `${expensePct}%`,
          isPositive: false,
          meta: isAr ? 'من الإجمالي' : 'of total',
        },
        {
          label: isAr ? 'تصنيفات الإيرادات' : 'Income Categories',
          value: showSkeleton ? '—' : stats.income.toLocaleString(),
          delta: showSkeleton ? undefined : `${incomePct}%`,
          isPositive: true,
          meta: isAr ? 'من الإجمالي' : 'of total',
        },
        {
          label: isAr ? 'المؤرشفة' : 'Archived',
          value: showSkeleton ? '—' : stats.archived.toLocaleString(),
          meta: showSkeleton ? undefined : `${archivedPct}% ${isAr ? 'من الإجمالي' : 'of total'}`,
        },
      ]}
    />
  );
};
