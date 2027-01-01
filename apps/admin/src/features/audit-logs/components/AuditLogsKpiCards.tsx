import React from 'react';
import { useLocale } from '../../../core/context/LocaleContext';
import { StatStrip } from '../../../core/components/ui/StatStrip';
import type { AuditLogStats } from '../types';

interface AuditLogsKpiCardsProps {
  stats: AuditLogStats;
  isLoading: boolean;
  hasLogs: boolean;
}

export const AuditLogsKpiCards: React.FC<AuditLogsKpiCardsProps> = ({
  stats,
  isLoading,
  hasLogs,
}) => {
  const { t } = useLocale();
  const showSkeleton = isLoading && !hasLogs;

  const userOpsPct =
    stats.totalLogs > 0
      ? Math.round((stats.userManagementCount / stats.totalLogs) * 100)
      : 0;
  const securityPct =
    stats.totalLogs > 0
      ? Math.round((stats.securityCount / stats.totalLogs) * 100)
      : 0;
  const warningsPct =
    stats.totalLogs > 0
      ? Math.round((stats.warningsAndFailuresCount / stats.totalLogs) * 100)
      : 0;

  return (
    <StatStrip
      items={[
        {
          label: t.auditLogs.kpi.totalEvents,
          value: showSkeleton ? '—' : stats.totalLogs.toLocaleString(),
        },
        {
          label: t.auditLogs.kpi.userOps,
          value: showSkeleton ? '—' : stats.userManagementCount.toLocaleString(),
          meta: showSkeleton ? undefined : `${userOpsPct}%`,
        },
        {
          label: t.auditLogs.kpi.securityEvents,
          value: showSkeleton ? '—' : stats.securityCount.toLocaleString(),
          meta: showSkeleton ? undefined : `${securityPct}%`,
        },
        {
          label: t.auditLogs.kpi.alertsWarnings,
          value: showSkeleton ? '—' : stats.warningsAndFailuresCount.toLocaleString(),
          delta: showSkeleton ? undefined : `${warningsPct}%`,
          isPositive: stats.warningsAndFailuresCount === 0,
        },
      ]}
    />
  );
};
