import React from 'react';
import { Mic, AlertTriangle } from 'lucide-react';
import { useAiLogs } from '../hooks/useAiLogs';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { StatStrip } from '../../../core/components/ui/StatStrip';
import { Badge } from '../../../core/components/ui/Badge';
import { DataTableShell } from '../../../core/components/ui/DataTable';
import { tableClasses } from '../../../core/components/ui/tableClasses';
import { useLocale } from '../../../core/context/LocaleContext';

export const AiLogsPage: React.FC = () => {
  const { isAr } = useLocale();
  const { logs, isLoading } = useAiLogs();

  return (
    <div className="space-y-5">
      <PageHeader
        title={isAr ? 'سجلات الصوت والذكاء الاصطناعي' : 'AI Logs'}
        description={
          isAr
            ? 'فحص نتائج تحليل اللغة الطبيعية ومعدلات النجاح ودقة الإدخال الصوتي.'
            : 'Inspect NLP parsing results, success rates, and voice parsing accuracy.'
        }
      />

      <StatStrip
        items={[
          {
            label: isAr ? 'الاستخراج الناجح' : 'Successful Extractions',
            value: '98.2%',
            isPositive: true,
          },
          {
            label: isAr ? 'متوسط زمن الاستجابة' : 'Avg Latency',
            value: '410 ms',
          },
          {
            label: isAr ? 'اللهجات المدعومة' : 'Supported Dialect',
            value: isAr ? 'المصرية' : 'Egyptian AR',
          },
          {
            label: isAr ? 'السجلات المعروضة' : 'Loaded Logs',
            value: logs.length,
          },
        ]}
      />

      <DataTableShell
        isLoading={isLoading}
        loadingText={isAr ? 'جاري تحميل السجلات...' : 'Loading AI logs...'}
        isEmpty={!isLoading && logs.length === 0}
        emptyTitle={isAr ? 'لا توجد سجلات' : 'No AI logs found'}
      >
        <table className={tableClasses.table}>
          <thead className={tableClasses.thead}>
            <tr>
              <th className={tableClasses.th}>{isAr ? 'المستخدم' : 'User'}</th>
              <th className={tableClasses.th}>{isAr ? 'النص الصوتي' : 'Voice Input'}</th>
              <th className={tableClasses.th}>{isAr ? 'النتيجة المستخرجة' : 'Extracted Output'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'الثقة' : 'Confidence'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'الزمن' : 'Latency'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'الحالة' : 'Status'}</th>
            </tr>
          </thead>
          <tbody className={tableClasses.tbody}>
            {logs.map((log) => (
              <tr key={log.id} className={tableClasses.tr}>
                <td className={`${tableClasses.td} text-[13px] text-[var(--mf-text-secondary)]`}>
                  {log.userEmail}
                </td>
                <td className={tableClasses.td}>
                  <div className="flex items-center gap-2">
                    <Mic className="h-3.5 w-3.5 text-[var(--mf-accent)] shrink-0" />
                    <span className="font-medium text-[var(--mf-text-primary)]" dir="rtl">
                      &ldquo;{log.rawText}&rdquo;
                    </span>
                  </div>
                </td>
                <td className={tableClasses.td}>
                  {log.isSuccess ? (
                    <div className="flex items-center gap-2 text-[13px] tabular-nums">
                      <span className="font-bold text-[var(--mf-success-text)]">
                        {log.parsedAmount} EGP
                      </span>
                      <span className="text-[var(--mf-text-muted)]">&bull;</span>
                      <span className="font-medium text-[var(--mf-text-primary)]">
                        {log.parsedCategory}
                      </span>
                      <span className="text-[var(--mf-text-muted)]">({log.parsedType})</span>
                    </div>
                  ) : (
                    <span className="inline-flex items-center gap-1.5 text-[13px] text-[var(--mf-danger-text)]">
                      <AlertTriangle className="h-3.5 w-3.5 shrink-0" />
                      {log.errorMessage}
                    </span>
                  )}
                </td>
                <td
                  className={`${tableClasses.tdEnd} font-sans font-semibold tabular-nums ${
                    log.confidenceScore && log.confidenceScore > 0.8
                      ? 'text-[var(--mf-success-text)]'
                      : 'text-[var(--mf-warning-text)]'
                  }`}
                >
                  {log.confidenceScore ? `${Math.round(log.confidenceScore * 100)}%` : 'N/A'}
                </td>
                <td className={`${tableClasses.tdEnd} font-mono text-[13px] text-[var(--mf-text-secondary)]`}>
                  {log.durationMs} ms
                </td>
                <td className={tableClasses.tdEnd}>
                  <Badge variant={log.isSuccess ? 'success' : 'danger'}>
                    {log.isSuccess ? (isAr ? 'ناجح' : 'Success') : isAr ? 'فاشل' : 'Failed'}
                  </Badge>
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </DataTableShell>
    </div>
  );
};
