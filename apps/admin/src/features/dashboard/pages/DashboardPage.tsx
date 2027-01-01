import React from 'react';
import { useDashboard } from '../hooks/useDashboard';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { StatStrip } from '../../../core/components/ui/StatStrip';
import { VolumeChart } from '../components/VolumeChart';
import { CategoryDistribution } from '../components/CategoryDistribution';
import { RecentTransactionsTable } from '../components/RecentTransactionsTable';
import { useLocale } from '../../../core/context/LocaleContext';

export const DashboardPage: React.FC = () => {
  const { isAr } = useLocale();
  const { data, isLoading } = useDashboard();

  if (isLoading || !data) {
    return (
      <div className="flex h-64 items-center justify-center">
        <div className="h-6 w-6 animate-spin rounded-full border-2 border-zinc-300 dark:border-zinc-700 border-t-black dark:border-t-white" />
      </div>
    );
  }

  return (
    <div className="space-y-5">
      <PageHeader
        title={isAr ? 'نظرة عامة' : 'Overview'}
        description={
          isAr
            ? 'نظرة عامة على نشاط المنصة عبر المستخدمين والمعاملات وخدمات الذكاء الاصطناعي.'
            : 'A high-level view of platform activity across users, transactions, and AI services.'
        }
      />

      <StatStrip
        items={data.kpis.map((kpi) => ({
          label: kpi.title,
          value: kpi.value,
          delta: kpi.change,
          isPositive: kpi.isPositive,
          meta: isAr ? 'مقارنة بالفترة السابقة' : 'vs. previous period',
        }))}
      />

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
        <div className="lg:col-span-2 min-w-0">
          <VolumeChart data={data.volumeTrends} />
        </div>
        <div className="min-w-0">
          <CategoryDistribution data={data.categoryShares} />
        </div>
      </div>

      <RecentTransactionsTable transactions={data.recentTransactions} />
    </div>
  );
};
