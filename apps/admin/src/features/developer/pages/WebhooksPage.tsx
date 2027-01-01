import React, { useState, useEffect } from 'react';
import { Plus, CheckCircle2, RefreshCw } from 'lucide-react';
import { developerService } from '../services/developerService';
import type { WebhookEndpoint, WebhookLog } from '../types';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { Card } from '../../../core/components/ui/Card';
import { Badge } from '../../../core/components/ui/Badge';
import { Button } from '../../../core/components/ui/Button';
import { DataTableShell } from '../../../core/components/ui/DataTable';
import { tableClasses } from '../../../core/components/ui/tableClasses';
import { formatDate } from '../../../core/utils/formatters';
import { useLocale } from '../../../core/context/LocaleContext';

export const WebhooksPage: React.FC = () => {
  const { isAr } = useLocale();
  const [endpoints, setEndpoints] = useState<WebhookEndpoint[]>([]);
  const [logs, setLogs] = useState<WebhookLog[]>([]);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    Promise.all([
      developerService.getEndpoints(),
      developerService.getWebhookLogs(),
    ]).then(([eps, lgs]) => {
      setEndpoints(eps);
      setLogs(lgs);
      setIsLoading(false);
    });
  }, []);

  return (
    <div className="space-y-5">
      <PageHeader
        title={isAr ? 'الويب هوكس وبوابات الدفع' : 'Webhooks & Gateways'}
        description={
          isAr
            ? 'إدارة روابط الإشعارات الفورية لبوابات الدفع والتكاملات الخارجية.'
            : 'HTTP delivery streams for Paymob, Fawry, Apple Pay, and automation integrations.'
        }
        actions={
          <Button variant="primary" size="md">
            <Plus className="h-4 w-4" />
            <span>{isAr ? 'إضافة رابط' : 'Add Endpoint'}</span>
          </Button>
        }
      />

      {isLoading ? (
        <div className="p-8 text-center text-[13px] text-[var(--mf-text-muted)]">
          {isAr ? 'جاري تحميل الإعدادات...' : 'Loading webhook configurations...'}
        </div>
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
          {endpoints.map((ep) => (
            <Card key={ep.id} className="p-5 space-y-3">
              <div className="flex items-start justify-between gap-3">
                <div className="min-w-0">
                  <h3 className="text-[15px] font-bold text-[var(--mf-text-primary)]">{ep.service}</h3>
                  <p className="mt-0.5 truncate font-mono text-xs text-[var(--mf-text-secondary)]">
                    {ep.url}
                  </p>
                </div>
                <Badge variant={ep.status === 'Active' ? 'success' : 'warning'}>
                  {ep.status}
                </Badge>
              </div>

              <div className="flex flex-wrap items-center justify-between gap-2 border-t border-[var(--mf-border)] pt-3 text-xs text-[var(--mf-text-secondary)]">
                <div className="flex items-center gap-2 font-medium tabular-nums">
                  <span className="inline-flex items-center gap-1 font-mono font-semibold text-[var(--mf-success-text)]">
                    <CheckCircle2 className="h-3.5 w-3.5" />
                    {ep.lastDeliveryStatus}
                  </span>
                  <span>&bull;</span>
                  <span>
                    {ep.eventsCount.toLocaleString()} {isAr ? 'عملية إرسال' : 'deliveries'}
                  </span>
                </div>
                <span className="text-[var(--mf-text-muted)]">{formatDate(ep.lastTriggeredAt)}</span>
              </div>
            </Card>
          ))}
        </div>
      )}

      <DataTableShell
        isLoading={isLoading}
        loadingText={isAr ? 'جاري تحميل السجلات...' : 'Loading delivery logs...'}
        isEmpty={!isLoading && logs.length === 0}
        emptyTitle={isAr ? 'لا توجد سجلات' : 'No delivery logs'}
        toolbar={
          <>
            <div>
              <h3 className="text-[18px] font-bold text-[var(--mf-text-primary)] leading-snug">
                {isAr ? 'سجلات الإرسال الأخيرة' : 'Recent Delivery Logs'}
              </h3>
              <p className="text-[13px] text-[var(--mf-text-secondary)]">
                {isAr
                  ? 'الحمولات الواردة وأزمنة الاستجابة'
                  : 'Incoming payloads and delivery response times'}
              </p>
            </div>
            <Button variant="outline" size="sm">
              <RefreshCw className="h-3.5 w-3.5" />
              <span>{isAr ? 'تحديث' : 'Refresh'}</span>
            </Button>
          </>
        }
      >
        <table className={tableClasses.table}>
          <thead className={tableClasses.thead}>
            <tr>
              <th className={tableClasses.th}>{isAr ? 'الحدث' : 'Event'}</th>
              <th className={tableClasses.th}>{isAr ? 'المصدر' : 'Source Gateway'}</th>
              <th className={tableClasses.th}>{isAr ? 'الحالة' : 'Status'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'الزمن' : 'Latency'}</th>
              <th className={tableClasses.th}>{isAr ? 'معاينة Payload' : 'Payload Preview'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'الوقت' : 'Time'}</th>
            </tr>
          </thead>
          <tbody className={tableClasses.tbody}>
            {logs.map((log) => (
              <tr key={log.id} className={tableClasses.tr}>
                <td className={`${tableClasses.td} font-mono text-[13px] font-semibold text-[var(--mf-text-primary)]`}>
                  {log.event}
                </td>
                <td className={`${tableClasses.td} text-[var(--mf-text-secondary)]`}>
                  {log.source}
                </td>
                <td className={tableClasses.td}>
                  <Badge variant={log.statusCode === 200 ? 'success' : 'danger'}>
                    {log.statusCode}
                  </Badge>
                </td>
                <td className={`${tableClasses.tdEnd} font-mono text-[13px] text-[var(--mf-text-secondary)]`}>
                  {log.durationMs}ms
                </td>
                <td className={`${tableClasses.td} font-mono text-xs text-[var(--mf-text-muted)] max-w-xs truncate`}>
                  {log.payload}
                </td>
                <td className={`${tableClasses.tdEnd} text-[13px] text-[var(--mf-text-muted)]`}>
                  {formatDate(log.timestamp)}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </DataTableShell>
    </div>
  );
};
