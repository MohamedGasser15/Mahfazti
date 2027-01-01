import React from 'react';
import { ArrowUpRight, ArrowDownRight, Download, Filter } from 'lucide-react';
import { useTransactions } from '../hooks/useTransactions';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { Button } from '../../../core/components/ui/Button';
import { DataTableShell, TableSearchInput } from '../../../core/components/ui/DataTable';
import { tableClasses } from '../../../core/components/ui/tableClasses';
import { formatCurrency, formatDate } from '../../../core/utils/formatters';
import { useLocale } from '../../../core/context/LocaleContext';

export const TransactionsPage: React.FC = () => {
  const { isAr } = useLocale();
  const {
    transactions,
    totalCount,
    currentPage,
    pageSize,
    totalPages,
    goToPage,
    nextPage,
    prevPage,
    searchTerm,
    setSearchTerm,
    typeFilter,
    setTypeFilter,
    isLoading,
  } = useTransactions();

  return (
    <div className="space-y-5">
      <PageHeader
        title={isAr ? 'المعاملات' : 'Transactions'}
        description={
          isAr
            ? 'قائمة كاملة بجميع الحركات المالية المسجلة عبر المحافظ.'
            : 'A complete list of all financial transactions across wallets.'
        }
        actions={
          <Button variant="primary" size="md">
            <Download className="h-4 w-4" />
            <span>{isAr ? 'تصدير CSV' : 'Export CSV'}</span>
          </Button>
        }
      />

      <DataTableShell
        isLoading={isLoading}
        loadingText={isAr ? 'جاري تحميل المعاملات...' : 'Loading transactions...'}
        isEmpty={!isLoading && transactions.length === 0}
        emptyTitle={isAr ? 'لا توجد معاملات مطابقة' : 'No matching transactions'}
        emptyDescription={
          isAr
            ? 'جرّب تعديل كلمات البحث أو فلتر النوع.'
            : 'Try adjusting your search query or type filter.'
        }
        toolbar={
          <>
            <TableSearchInput
              value={searchTerm}
              onChange={setSearchTerm}
              className="max-w-none"
              placeholder={
                isAr
                  ? 'ابحث بالمعرّف أو المستخدم أو المحفظة أو التصنيف...'
                  : 'Search transactions by ID, user, wallet, category, or note...'
              }
            />

            <div className="flex items-center gap-2 shrink-0">
              <div className="relative flex items-center">
                <Filter className="pointer-events-none absolute start-2.5 h-3.5 w-3.5 text-zinc-500 dark:text-zinc-400" />
                <select
                  value={typeFilter}
                  onChange={(e) => setTypeFilter(e.target.value as 'all' | 'Income' | 'Expense')}
                  aria-label={isAr ? 'تصفية حسب النوع' : 'Filter by type'}
                  className="h-10 appearance-none rounded-lg border border-[var(--mf-border)] bg-[var(--mf-input)] py-2 ps-8 pe-7 text-[13px] font-semibold text-[var(--mf-text-primary)] focus:border-[var(--mf-focus)] focus:outline-none transition-colors cursor-pointer"
                >
                  <option value="all">{isAr ? 'الفلاتر: الكل' : 'Filters'}</option>
                  <option value="Income">{isAr ? 'دخل (Income)' : 'Income'}</option>
                  <option value="Expense">{isAr ? 'مصروف (Expense)' : 'Expense'}</option>
                </select>
              </div>
            </div>
          </>
        }
        pagination={{
          currentPage,
          pageSize,
          totalCount,
          totalPages,
          onPageChange: goToPage,
          onPrev: prevPage,
          onNext: nextPage,
          itemLabel: isAr ? 'معاملة' : 'transactions',
        }}
      >
        <table className={tableClasses.table}>
          <thead className={tableClasses.thead}>
            <tr>
              <th className={tableClasses.th}>{isAr ? 'رقم العملية' : 'Transaction ID'}</th>
              <th className={tableClasses.th}>{isAr ? 'المستخدم' : 'User'}</th>
              <th className={tableClasses.th}>{isAr ? 'المحفظة' : 'Wallet'}</th>
              <th className={tableClasses.th}>{isAr ? 'التصنيف' : 'Category'}</th>
              <th className={tableClasses.th}>{isAr ? 'النوع' : 'Type'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'المبلغ' : 'Amount'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'التاريخ' : 'Date'}</th>
            </tr>
          </thead>
          <tbody className={tableClasses.tbody}>
            {transactions.map((tx) => {
              const isIncome = tx.type === 'Income';
              return (
                <tr key={tx.id} className={tableClasses.tr}>
                  <td className={`${tableClasses.td} font-mono text-xs text-[var(--mf-text-muted)]`}>
                    {tx.id}
                  </td>
                  <td className={tableClasses.td}>
                    <span className="font-semibold text-[var(--mf-text-primary)]">
                      {tx.userEmail}
                    </span>
                  </td>
                  <td className={`${tableClasses.td} text-[var(--mf-text-secondary)]`}>
                    {tx.walletName}
                  </td>
                  <td className={`${tableClasses.td} text-[var(--mf-text-secondary)]`}>
                    {tx.category}
                  </td>
                  <td className={tableClasses.td}>
                    <span
                      className={`inline-flex items-center gap-1 text-xs font-semibold ${
                        isIncome
                          ? 'text-[var(--mf-success-text)]'
                          : 'text-[var(--mf-danger-text)]'
                      }`}
                    >
                      {isIncome ? (
                        <ArrowUpRight className="h-3.5 w-3.5" />
                      ) : (
                        <ArrowDownRight className="h-3.5 w-3.5" />
                      )}
                      <span>{tx.type}</span>
                    </span>
                  </td>
                  <td
                    className={`${tableClasses.tdEnd} font-sans font-bold tabular-nums ${
                      isIncome
                        ? 'text-[var(--mf-success-text)]'
                        : 'text-[var(--mf-text-primary)]'
                    }`}
                  >
                    {isIncome ? `+${formatCurrency(tx.amount)}` : `−${formatCurrency(tx.amount)}`}
                  </td>
                  <td className={`${tableClasses.tdEnd} text-[13px] text-[var(--mf-text-secondary)]`}>
                    {formatDate(tx.createdAt)}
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
