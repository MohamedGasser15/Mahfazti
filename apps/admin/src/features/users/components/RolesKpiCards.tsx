import React from 'react';
import { StatStrip } from '../../../core/components/ui/StatStrip';
import type { RoleStats } from '../types';

interface RolesKpiCardsProps {
  stats: RoleStats;
  isLoading: boolean;
  isAr: boolean;
}

export const RolesKpiCards: React.FC<RolesKpiCardsProps> = ({
  stats,
  isLoading,
  isAr,
}) => {
  const systemPercentage =
    stats.totalRoles > 0
      ? Math.round((stats.systemRolesCount / stats.totalRoles) * 100)
      : 0;
  const customPercentage =
    stats.totalRoles > 0
      ? Math.round((stats.customRolesCount / stats.totalRoles) * 100)
      : 0;

  return (
    <StatStrip
      items={[
        {
          label: isAr ? 'إجمالي الرتب' : 'Total Roles',
          value: isLoading ? '—' : stats.totalRoles.toLocaleString(),
          meta: isLoading
            ? undefined
            : `${stats.totalPermissionsCount} ${isAr ? 'صلاحية معرفة' : 'permissions'}`,
        },
        {
          label: isAr ? 'رتب النظام الأساسية' : 'System Roles',
          value: isLoading ? '—' : stats.systemRolesCount.toLocaleString(),
          meta: isLoading ? undefined : `${systemPercentage}% ${isAr ? 'من الإجمالي' : 'of total'}`,
        },
        {
          label: isAr ? 'الرتب المخصصة' : 'Custom Roles',
          value: isLoading ? '—' : stats.customRolesCount.toLocaleString(),
          meta: isLoading ? undefined : `${customPercentage}% ${isAr ? 'مخصصة' : 'custom'}`,
        },
        {
          label: isAr ? 'الحسابات المعيّنة' : 'Assigned Accounts',
          value: isLoading ? '—' : stats.assignedUsersCount.toLocaleString(),
          meta: isAr ? 'حساب نشط' : 'active accounts',
        },
      ]}
    />
  );
};
