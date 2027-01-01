import React, { useState } from 'react';
import { RefreshCw, Filter } from 'lucide-react';
import { useSubscriptions } from '../hooks/useSubscriptions';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { StatStrip } from '../../../core/components/ui/StatStrip';
import { Button } from '../../../core/components/ui/Button';
import { DataTableShell, TableSearchInput } from '../../../core/components/ui/DataTable';
import { tableClasses } from '../../../core/components/ui/tableClasses';
import { formatCurrency, formatDate } from '../../../core/utils/formatters';
import { useLocale } from '../../../core/context/LocaleContext';

export const SubscriptionsPage: React.FC = () => {
  const { isAr } = useLocale();
  const [searchTerm, setSearchTerm] = useState('');
  const [statusFilter, setStatusFilter] = useState<'all' | 'Active' | 'Expired' | 'Canceled'>('all');
  const [currentPage, setCurrentPage] = useState(1);
  const pageSize = 10;

  const {
    subscriptions,
    stats,
    isLoadingSubscriptions,
    refetchSubscriptions,
  } = useSubscriptions({
    status: statusFilter,
    search: searchTerm,
  });

  const handleSearchTerm = (val: string) => {
    setSearchTerm(val);
    setCurrentPage(1);
  };

  const handleStatusFilter = (val: 'all' | 'Active' | 'Expired' | 'Canceled') => {
    setStatusFilter(val);
    setCurrentPage(1);
  };

  const totalCount = subscriptions.length;
  const totalPages = Math.max(1, Math.ceil(totalCount / pageSize));
  const validCurrentPage = Math.min(Math.max(1, currentPage), totalPages);
  const paginatedSubscriptions = subscriptions.slice(
    (validCurrentPage - 1) * pageSize,
    validCurrentPage * pageSize
  );

  return (
    <div className="space-y-5">
      <PageHeader
        title={isAr ? 'الاشتراكات' : 'Subscriptions'}
        description={
          isAr
            ? 'متابعة اشتراكات المستخدمين والتجديدات النشطة والإيرادات الشهرية المتكررة.'
            : 'Monitor subscriber tiers, active renewals, and monthly recurring revenue.'
        }
        actions={
          <Button variant="outline" size="md" onClick={() => refetchSubscriptions()}>
            <RefreshCw className={`h-4 w-4 ${isLoadingSubscriptions ? 'animate-spin' : ''}`} />
            <span>{isAr ? 'تحديث' : 'Refresh'}</span>
          </Button>
        }
      />

      <StatStrip
        items={[
          {
            label: isAr ? 'الإيراد الشهري المتكرر (MRR)' : 'Monthly Recurring (MRR)',
            value: formatCurrency(stats?.monthlyRecurringRevenue || 0),
          },
          {
            label: isAr ? 'المشتركون النشطون' : 'Active Subscribers',
            value: (stats?.activePaidSubscribers || 0).toLocaleString(),
          },
          {
            label: isAr ? 'معدل الإلغاء (Churn)' : 'Churn Rate',
            value: `${stats?.churnRatePercentage || 0}%`,
            isPositive: (stats?.churnRatePercentage || 0) <= 5,
          },
          {
            label: isAr ? 'إجمالي السجلات' : 'Total Records',
            value: totalCount.toLocaleString(),
          },
        ]}
      />

      <DataTableShell
        isLoading={isLoadingSubscriptions}
        loadingText={isAr ? 'جاري تحميل الاشتراكات...' : 'Loading subscriptions...'}
        isEmpty={!isLoadingSubscriptions && paginatedSubscriptions.length === 0}
        emptyTitle={isAr ? 'لا توجد اشتراكات مطابقة' : 'No matching subscriptions'}
        emptyDescription={
          isAr
            ? 'جرّب تعديل كلمات البحث أو فلتر الحالة.'
            : 'Try adjusting your search query or status filter.'
        }
        toolbar={
          <>
            <TableSearchInput
              value={searchTerm}
              onChange={handleSearchTerm}
              className="max-w-none"
              placeholder={
                isAr
                  ? 'ابحث بالاسم أو البريد أو الباقة...'
                  : 'Search subscriber name, email, or plan...'
              }
            />

            <div className="relative flex items-center shrink-0">
              <Filter className="pointer-events-none absolute start-2.5 h-3.5 w-3.5 text-[var(--mf-text-secondary)]" />
              <select
                value={statusFilter}
                onChange={(e) =>
                  handleStatusFilter(e.target.value as 'all' | 'Active' | 'Expired' | 'Canceled')
                }
                aria-label={isAr ? 'تصفية حسب الحالة' : 'Filter by status'}
                className="h-10 appearance-none rounded-lg border border-[var(--mf-border)] bg-[var(--mf-input)] py-2 ps-8 pe-7 text-[13px] font-semibold text-[var(--mf-text-primary)] focus:border-[var(--mf-focus)] focus:outline-none transition-colors cursor-pointer"
              >
                <option value="all">{isAr ? 'الكل' : 'All Statuses'}</option>
                <option value="Active">{isAr ? 'نشط' : 'Active'}</option>
                <option value="Expired">{isAr ? 'منتهي' : 'Expired'}</option>
                <option value="Canceled">{isAr ? 'ملغي' : 'Canceled'}</option>
              </select>
            </div>
          </>
        }
        pagination={{
          currentPage: validCurrentPage,
          pageSize,
          totalCount,
          totalPages,
          onPageChange: setCurrentPage,
          onPrev: () => setCurrentPage((p) => Math.max(1, p - 1)),
          onNext: () => setCurrentPage((p) => Math.min(totalPages, p + 1)),
          itemLabel: isAr ? 'اشتراك' : 'subscriptions',
        }}
      >
        <table className={tableClasses.table}>
          <thead className={tableClasses.thead}>
            <tr>
              <th className={tableClasses.th}>{isAr ? 'المستخدم' : 'Subscriber'}</th>
              <th className={tableClasses.th}>{isAr ? 'الباقة' : 'Plan'}</th>
              <th className={tableClasses.th}>{isAr ? 'الحالة' : 'Status'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'المبلغ' : 'Amount'}</th>
              <th className={tableClasses.th}>{isAr ? 'البوابة' : 'Gateway'}</th>
              <th className={tableClasses.th}>{isAr ? 'الفترة' : 'Period'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'تجديد تلقائي' : 'Auto-Renew'}</th>
            </tr>
          </thead>
          <tbody className={tableClasses.tbody}>
            {paginatedSubscriptions.map((sub) => {
              const s = sub.status.toLowerCase();
              const statusColor =
                s === 'active'
                  ? 'text-[var(--mf-success-text)]'
                  : s === 'canceled'
                  ? 'text-[var(--mf-danger-text)]'
                  : s === 'expired'
                  ? 'text-[var(--mf-warning-text)]'
                  : 'text-[var(--mf-text-secondary)]';
              const statusLabel =
                s === 'active'
                  ? isAr ? 'نشط' : 'Active'
                  : s === 'expired'
                  ? isAr ? 'منتهي' : 'Expired'
                  : s === 'canceled'
                  ? isAr ? 'ملغي' : 'Canceled'
                  : sub.status;

              return (
                <tr key={sub.id} className={tableClasses.tr}>
                  <td className={tableClasses.td}>
                    <div className="font-semibold text-[var(--mf-text-primary)] leading-tight">
                      {sub.userName}
                    </div>
                    <div className="text-xs text-[var(--mf-text-secondary)] font-mono">
                      {sub.userEmail}
                    </div>
                  </td>
                  <td className={`${tableClasses.td} font-semibold text-[var(--mf-text-primary)]`}>
                    {sub.planName}
                  </td>
                  <td className={tableClasses.td}>
                    <span className={`text-[13px] font-semibold ${statusColor}`}>
                      {statusLabel}
                    </span>
                  </td>
                  <td className={`${tableClasses.tdEnd} font-sans font-bold tabular-nums text-[var(--mf-text-primary)]`}>
                    {formatCurrency(sub.amountPaidEgp)}
                  </td>
                  <td className={`${tableClasses.td} text-[var(--mf-text-secondary)]`}>
                    {sub.gateway}
                  </td>
                  <td className={`${tableClasses.td} text-xs text-[var(--mf-text-secondary)]`}>
                    {formatDate(sub.startDate)} — {formatDate(sub.endDate)}
                  </td>
                  <td className={tableClasses.tdEnd}>
                    <span
                      className={`text-[13px] font-semibold ${
                        sub.autoRenew
                          ? 'text-[var(--mf-success-text)]'
                          : 'text-[var(--mf-text-muted)]'
                      }`}
                    >
                      {sub.autoRenew ? (isAr ? 'نعم' : 'Yes') : isAr ? 'لا' : 'No'}
                    </span>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </DataTableShell>
    </div>
  );
};
