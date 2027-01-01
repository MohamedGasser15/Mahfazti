import React, { useState, useEffect } from 'react';
import { CheckCircle2 } from 'lucide-react';
import { developerService } from '../services/developerService';
import type { SystemHealthMetric } from '../types';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { StatStrip } from '../../../core/components/ui/StatStrip';
import { Badge } from '../../../core/components/ui/Badge';
import { DataTableShell } from '../../../core/components/ui/DataTable';
import { tableClasses } from '../../../core/components/ui/tableClasses';
import { useLocale } from '../../../core/context/LocaleContext';

export const SystemHealthPage: React.FC = () => {
  const { isAr } = useLocale();
  const [metrics, setMetrics] = useState<SystemHealthMetric[]>([]);
  const [isLoading, setIsLoading] = useState(true);

  useEffect(() => {
    developerService.getHealthMetrics().then((data) => {
      setMetrics(data);
      setIsLoading(false);
    });
  }, []);

  return (
    <div className="space-y-5">
      <PageHeader
        title={isAr ? 'حالة النظام والذكاء الاصطناعي' : 'System Status & AI'}
        description={
          isAr
            ? 'حالة خدمات التحليل الصوتي وقواعد البيانات وعناقيد الـAPI.'
            : 'Status of voice recognition services, database nodes, and API clusters.'
        }
        badge={
          <Badge variant="success">
            <span className="h-1.5 w-1.5 rounded-full bg-[#00C853]" />
            <span>{isAr ? 'جميع الأنظمة تعمل' : 'All Systems Operational'}</span>
          </Badge>
        }
      />

      <StatStrip
        items={[
          {
            label: isAr ? 'زمن التعرف الصوتي' : 'Voice AI Latency',
            value: '142 ms',
            meta: isAr ? 'متوسط الاستجابة' : 'average response',
          },
          {
            label: isAr ? 'جاهزية المنصة' : 'Platform Uptime',
            value: '99.98%',
            isPositive: true,
            meta: isAr ? 'آخر 90 يومًا' : 'last 90 days',
          },
          {
            label: isAr ? 'اتصالات قاعدة البيانات' : 'DB Connection Pool',
            value: '24 / 100',
            meta: isAr ? 'معدل طبيعي' : 'healthy throughput',
          },
          {
            label: isAr ? 'العقد النشطة' : 'Monitored Nodes',
            value: metrics.length || '—',
            meta: isAr ? 'خدمات مراقَبة' : 'tracked services',
          },
        ]}
      />

      <DataTableShell
        isLoading={isLoading}
        loadingText={isAr ? 'جاري فحص حالة الخدمات...' : 'Inspecting service health...'}
        isEmpty={!isLoading && metrics.length === 0}
        emptyTitle={isAr ? 'لا توجد بيانات' : 'No health metrics'}
        toolbar={
          <div>
            <h3 className="text-[18px] font-bold text-[var(--mf-text-primary)] leading-snug">
              {isAr ? 'صحة الخدمات والعقد' : 'Services & Nodes Health'}
            </h3>
          </div>
        }
      >
        <table className={tableClasses.table}>
          <thead className={tableClasses.thead}>
            <tr>
              <th className={tableClasses.th}>{isAr ? 'الخدمة' : 'Service Node'}</th>
              <th className={tableClasses.th}>{isAr ? 'الحالة' : 'Status'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'الزمن' : 'Latency'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'الجاهزية (30ي)' : 'Uptime (30d)'}</th>
              <th className={tableClasses.th}>{isAr ? 'الحمل' : 'Workload'}</th>
              <th className={tableClasses.thEnd}>{isAr ? 'آخر فحص' : 'Checked'}</th>
            </tr>
          </thead>
          <tbody className={tableClasses.tbody}>
            {metrics.map((m, idx) => (
              <tr key={idx} className={tableClasses.tr}>
                <td className={`${tableClasses.td} font-semibold text-[var(--mf-text-primary)]`}>
                  {m.service}
                </td>
                <td className={tableClasses.td}>
                  <Badge variant={m.status === 'Healthy' ? 'success' : 'warning'}>
                    <CheckCircle2 className="h-3 w-3" />
                    {m.status}
                  </Badge>
                </td>
                <td className={`${tableClasses.tdEnd} font-mono text-[var(--mf-text-secondary)]`}>
                  {m.latencyMs}ms
                </td>
                <td className={`${tableClasses.tdEnd} font-sans font-semibold text-[var(--mf-success-text)] tabular-nums`}>
                  {m.uptimePercent}%
                </td>
                <td className={`${tableClasses.td} text-[var(--mf-text-secondary)]`}>
                  {m.load}
                </td>
                <td className={`${tableClasses.tdEnd} text-[13px] text-[var(--mf-text-muted)]`}>
                  {m.lastChecked}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </DataTableShell>
    </div>
  );
};
