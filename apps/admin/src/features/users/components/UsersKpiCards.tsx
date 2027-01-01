import React from 'react';
import { useLocale } from '../../../core/context/LocaleContext';
import { StatStrip } from '../../../core/components/ui/StatStrip';

export interface UsersKpiStats {
  total: number;
  active: number;
  inactive: number;
  admins: number;
  verified: number;
  activePercentage: number;
}

interface UsersKpiCardsProps {
  stats: UsersKpiStats;
  isLoading: boolean;
  hasUsers: boolean;
}

export const UsersKpiCards: React.FC<UsersKpiCardsProps> = ({
  stats,
  isLoading,
  hasUsers,
}) => {
  const { t } = useLocale();
  const showSkeleton = isLoading && !hasUsers;

  return (
    <StatStrip
      items={[
        {
          label: t.users.kpi.totalAccounts,
          value: showSkeleton ? '—' : stats.total.toLocaleString(),
        },
        {
          label: t.users.kpi.activeUsers,
          value: showSkeleton ? '—' : stats.active.toLocaleString(),
          delta: showSkeleton ? undefined : `${stats.activePercentage}%`,
          isPositive: true,
        },
        {
          label: t.users.kpi.suspended,
          value: showSkeleton ? '—' : stats.inactive.toLocaleString(),
          isPositive: false,
        },
        {
          label: t.users.kpi.adminsStaff,
          value: showSkeleton ? '—' : stats.admins.toLocaleString(),
        },
      ]}
    />
  );
};
