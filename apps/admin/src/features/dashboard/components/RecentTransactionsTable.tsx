import React from 'react';
import { Link } from 'react-router-dom';
import { ArrowUpRight, ArrowDownRight, ExternalLink } from 'lucide-react';
import { DataTableShell } from '../../../core/components/ui/DataTable';
import { tableClasses } from '../../../core/components/ui/tableClasses';
import { formatCurrency } from '../../../core/utils/formatters';
import { useLocale } from '../../../core/context/LocaleContext';
import type { QuickTransaction } from '../types';

export const RecentTransactionsTable: React.FC<{ transactions: QuickTransaction[] }> = ({
  transactions,
}) => {
  const { isAr } = useLocale();

  return (
    <DataTableShell
      isEmpty={transactions.length === 0}
      emptyTitle={isAr ? 'لا توجد معاملات حديثة' : 'No recent transactions'}
      toolbar={
        <>
          <div>
            <h3 className="text-[18px] font-bold text-[var(--mf-text-primary)] leading-snug">
              {isAr ? 'أحدث المعاملات العامة' : 'Recent Global Transactions'}
            </h3>
            <p className="mt-0.5 text-[13px] text-[var(--mf-text-secondary)]">
              {isAr
                ? 'آخر الحركات المسجلة عبر جميع المستخدمين والمحافظ.'
                : 'The latest transactions across all users and wallets.'}
            </p>
          </div>
          <Link
            to="/transactions"
            className="inline-flex min-h-[38px] items-center gap-1.5 rounded-lg border border-[var(--mf-border)] bg-transparent px-3.5 py-2 text-[13px] font-medium text-[var(--mf-text-primary)] hover:bg-[var(--mf-hover)] transition-colors whitespace-nowrap shrink-0"
          >
            <ExternalLink className="h-3.5 w-3.5" />
            <span>{isAr ? 'عرض كل المعاملات' : 'View all transactions'}</span>
          </Link>
        </>
      }
    >
      <table className={tableClasses.table}>
        <thead className={tableClasses.thead}>
          <tr>
            <th className={tableClasses.th}>{isAr ? 'رقم العملية' : 'Transaction ID'}</th>
            <th className={tableClasses.th}>{isAr ? 'المستخدم' : 'User'}</th>
            <th className={tableClasses.th}>{isAr ? 'التصنيف' : 'Category'}</th>
            <th className={tableClasses.th}>{isAr ? 'النوع' : 'Type'}</th>
            <th className={tableClasses.thEnd}>{isAr ? 'المبلغ' : 'Amount'}</th>
            <th className={tableClasses.thEnd}>{isAr ? 'الوقت' : 'Time'}</th>
          </tr>
        </thead>
        <tbody className={tableClasses.tbody}>
          {transactions.map((tx) => {
            const isIncome = tx.type === 'Income';
            return (
              <tr key={tx.id} className={tableClasses.tr}>
                <td className={`${tableClasses.td} font-mono text-xs text-zinc-500 dark:text-zinc-400`}>
                  {tx.id}
                </td>
                <td className={tableClasses.td}>
                  <span className="font-semibold text-black dark:text-white">{tx.userName}</span>
                </td>
                <td className={`${tableClasses.td} text-zinc-600 dark:text-zinc-300`}>
                  {tx.category}
                </td>
                <td className={tableClasses.td}>
                  <span
                    className={`inline-flex items-center gap-1 text-xs font-semibold ${
                      isIncome
                        ? 'text-[#008A38] dark:text-[#00C853]'
                        : 'text-[#D32F2F] dark:text-[#EF5350]'
                    }`}
                  >
                    {isIncome ? (
                      <ArrowUpRight className="h-3.5 w-3.5" />
                    ) : (
                      <ArrowDownRight className="h-3.5 w-3.5" />
                    )}
                    <span>{isAr ? (isIncome ? 'دخل' : 'مصروف') : tx.type}</span>
                  </span>
                </td>
                <td
                  className={`${tableClasses.tdEnd} font-sans font-bold tabular-nums ${
                    isIncome
                      ? 'text-[var(--mf-success-text)]'
                      : 'text-[var(--mf-text-primary)]'
                  }`}
                >
                  <span dir="ltr" className="inline-block">
                    {isIncome ? `+${formatCurrency(tx.amount)}` : `−${formatCurrency(tx.amount)}`}
                  </span>
                </td>
                <td className={`${tableClasses.tdEnd} text-[13px] text-zinc-600 dark:text-zinc-300/80`}>
                  <span dir="ltr" className="inline-block">{tx.timeAgo}</span>
                </td>
              </tr>
            );
          })}
        </tbody>
      </table>
    </DataTableShell>
  );
};
