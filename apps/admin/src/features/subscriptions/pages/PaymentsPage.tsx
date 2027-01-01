import React, { useState } from 'react';
import { Download, CheckCircle2, XCircle, RefreshCw, Filter } from 'lucide-react';
import { toast } from 'sonner';
import { useSubscriptions } from '../hooks/useSubscriptions';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { Button } from '../../../core/components/ui/Button';
import { DataTableShell, TableSearchInput } from '../../../core/components/ui/DataTable';
import { tableClasses } from '../../../core/components/ui/tableClasses';
import { formatCurrency, formatDate } from '../../../core/utils/formatters';
import { useLocale } from '../../../core/context/LocaleContext';

export const PaymentsPage: React.FC = () => {
  const { isAr } = useLocale();
  const { payments, isLoadingPayments, refetchPayments } = useSubscriptions();
  const [searchTerm, setSearchTerm] = useState('');
  const [statusFilter, setStatusFilter] = useState<'all' | 'Success' | 'Failed' | 'Refunded'>('all');

  const filtered = payments.filter((p) => {
    const matchSearch =
      p.invoiceNumber.toLowerCase().includes(searchTerm.toLowerCase()) ||
      p.userEmail.toLowerCase().includes(searchTerm.toLowerCase()) ||
      p.planName.toLowerCase().includes(searchTerm.toLowerCase()) ||
      p.gateway.toLowerCase().includes(searchTerm.toLowerCase()) ||
      p.transactionRef.toLowerCase().includes(searchTerm.toLowerCase());

    const matchStatus = statusFilter === 'all' ? true : p.status === statusFilter;
    return matchSearch && matchStatus;
  });

  const handleExportCsv = () => {
    if (filtered.length === 0) {
      toast.error(isAr ? 'لا توجد مدفوعات لتصديرها.' : 'No payments to export.');
      return;
    }

    const headers = ['InvoiceNumber', 'UserEmail', 'PlanName', 'Amount', 'Currency', 'Gateway', 'Status', 'TransactionRef', 'Date'];
    const rows = filtered.map((p) => [
      p.invoiceNumber,
      p.userEmail,
      p.planName,
      p.amount,
      p.currency,
      p.gateway,
      p.status,
      p.transactionRef,
      p.createdAt,
    ]);

    const csvContent = 'data:text/csv;charset=utf-8,' + [headers.join(','), ...rows.map((e) => e.join(','))].join('\n');
    const encodedUri = encodeURI(csvContent);
    const link = document.createElement('a');
    link.setAttribute('href', encodedUri);
    link.setAttribute('download', `payments_export_${new Date().toISOString().slice(0, 10)}.csv`);
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
    toast.success(isAr ? 'تم تصدير ملف الـ CSV بنجاح.' : 'Payments exported to CSV successfully.');
  };

  return (
    <div className="space-y-5">
      <PageHeader
        title={isAr ? 'سجل المدفوعات' : 'Payment Logs'}
        description={
          isAr
            ? 'سجل الفواتير والعمليات المالية عبر Paymob و Fawry و Apple Pay و Stripe.'
            : 'Gateway transactions and invoices across Paymob, Fawry, Apple Pay, and Stripe.'
        }
        actions={
          <>
            <Button variant="outline" size="md" onClick={() => refetchPayments()}>
              <RefreshCw className={`h-4 w-4 ${isLoadingPayments ? 'animate-spin' : ''}`} />
              <span>{isAr ? 'تحديث' : 'Refresh'}</span>
            </Button>
            <Button variant="primary" size="md" onClick={handleExportCsv}>
              <Download className="h-4 w-4" />
              <span>{isAr ? 'تصدير CSV' : 'Export CSV'}</span>
            </Button>
          </>
        }
      />

      <DataTableShell
        isLoading={isLoadingPayments}
        loadingText={isAr ? 'جاري تحميل سجل المدفوعات...' : 'Loading payments...'}
        isEmpty={!isLoadingPayments && filtered.length === 0}
        emptyTitle={isAr ? 'لا توجد مدفوعات مطابقة' : 'No matching payment records'}
        emptyDescription={
          isAr
            ? 'جرّب تعديل كلمات البحث أو فلتر الحالة.'
            : 'Try adjusting your search query or status filter.'
        }
        toolbar={
          <>
            <TableSearchInput
              value={searchTerm}
              onChange={setSearchTerm}
              className="max-w-none"
              placeholder={
                isAr
                  ? 'ابحث برقم الفاتورة أو البريد أو المرجع...'
                  : 'Search by invoice, email, plan, gateway, or reference...'
              }
            />

            <div className="relative flex items-center shrink-0">
              <Filter className="pointer-events-none absolute start-2.5 h-3.5 w-3.5 text-[var(--mf-text-secondary)]" />
              <select
                value={statusFilter}
                onChange={(e) => setStatusFilter(e.target.value as 'all' | 'Success' | 'Failed' | 'Refunded')}
                aria-label={isAr ? 'تصفية حسب الحالة' : 'Filter by status'}
                className="h-10 appearance-none rounded-lg border border-[var(--mf-border)] bg-[var(--mf-input)] py-2 ps-8 pe-7 text-[13px] font-semibold text-[var(--mf-text-primary)] focus:border-[var(--mf-focus)] focus:outline-none transition-colors cursor-pointer"
              >
                <option value="all">{isAr ? 'الكل' : 'All Statuses'}</option>
                <option value="Success">{isAr ? 'ناجحة' : 'Success'}</option>
                <option value="Failed">{isAr ? 'فاشلة' : 'Failed'}</option>
                <option value="Refunded">{isAr ? 'مسترجعة' : 'Refunded'}</option>
              </select>
            </div>
          </>
        }
      >
        <table className={tableClasses.table}>
          <thead className={tableClasses.thead}>
            <tr>
              <th className={tableClasses.th}>{isAr ? 'رقم الفاتورة' : 'Invoice'}</th>
              <th className={tableClasses.th}>{isAr ? 'المستخدم' : 'Customer'}</th>
              <th className={tableClasses.th}>{isAr ? 'الباقة' : 'Plan'}</th>
              <th className={tableClasses.th}>{isAr ? 'البوابة' : 'Gateway'}</th>
              <th className={tableClasses.th}>{isAr ? 'المرجع' : 'Reference'}</th>
              <th className={tableClasses.th}>{isAr ? 'الحالة' : 'Status'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'المبلغ' : 'Amount'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'التاريخ' : 'Date'}</th>
            </tr>
          </thead>
          <tbody className={tableClasses.tbody}>
            {filtered.map((payment) => {
              const statusKey = payment.status.toLowerCase();
              const statusEl =
                statusKey === 'success' ? (
                  <span className="inline-flex items-center gap-1 text-[13px] font-semibold text-[var(--mf-success-text)]">
                    <CheckCircle2 className="h-3.5 w-3.5" />
                    <span>{isAr ? 'ناجحة' : 'Success'}</span>
                  </span>
                ) : statusKey === 'failed' ? (
                  <span className="inline-flex items-center gap-1 text-[13px] font-semibold text-[var(--mf-danger-text)]">
                    <XCircle className="h-3.5 w-3.5" />
                    <span>{isAr ? 'فاشلة' : 'Failed'}</span>
                  </span>
                ) : statusKey === 'refunded' ? (
                  <span className="text-[13px] font-semibold text-[var(--mf-warning-text)]">
                    {isAr ? 'مسترجعة' : 'Refunded'}
                  </span>
                ) : (
                  <span className="text-[13px] font-medium text-[var(--mf-text-secondary)]">
                    {payment.status}
                  </span>
                );

              return (
                <tr key={payment.id} className={tableClasses.tr}>
                  <td className={`${tableClasses.td} font-mono text-xs text-[var(--mf-text-secondary)]`}>
                    {payment.invoiceNumber}
                  </td>
                  <td className={`${tableClasses.td} font-semibold text-[var(--mf-text-primary)]`}>
                    {payment.userEmail}
                  </td>
                  <td className={`${tableClasses.td} text-[var(--mf-text-secondary)]`}>
                    {payment.planName}
                  </td>
                  <td className={`${tableClasses.td} text-[var(--mf-text-secondary)]`}>
                    {payment.gateway}
                  </td>
                  <td className={`${tableClasses.td} font-mono text-xs text-[var(--mf-text-muted)]`}>
                    {payment.transactionRef}
                  </td>
                  <td className={tableClasses.td}>{statusEl}</td>
                  <td className={`${tableClasses.tdEnd} font-sans font-bold tabular-nums text-[var(--mf-text-primary)]`}>
                    {formatCurrency(payment.amount)}
                  </td>
                  <td className={`${tableClasses.tdEnd} text-[13px] text-[var(--mf-text-secondary)]`}>
                    {formatDate(payment.createdAt)}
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
