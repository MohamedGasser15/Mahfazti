import React from 'react';
import { Card } from '../../../core/components/ui/Card';
import { useTheme } from '../../../core/context/ThemeContext';
import { useLocale } from '../../../core/context/LocaleContext';
import {
  LineChart,
  Line,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  ResponsiveContainer,
} from 'recharts';
import type { VolumeTrendPoint } from '../types';

const formatEgpAxis = (value: number) => {
  if (value === 0) return 'EGP 0';
  if (value >= 1000) return `EGP ${Math.round(value / 1000)}K`;
  return `EGP ${value}`;
};

export const VolumeChart: React.FC<{ data: VolumeTrendPoint[] }> = ({ data }) => {
  const { theme } = useTheme();
  const { isAr } = useLocale();
  const isDark = theme === 'dark';

  const gridColor = isDark ? '#27272A' : '#E4E4E7';
  const axisColor = isDark ? '#A1A1AA' : '#52525B';

  return (
    <Card className="p-5 2xl:p-6 h-full">
      <div className="mb-5 flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between">
        <div>
          <h3 className="text-[18px] font-bold text-[var(--mf-text-primary)] leading-snug">
            {isAr ? 'نمو الحجم المالي' : 'Financial Volume Growth'}
          </h3>
          <p className="mt-0.5 text-[13px] text-[var(--mf-text-secondary)]">
            {isAr
              ? 'الدخل والمصروفات خلال الفترة المعروضة.'
              : 'Income and expenses over the selected period.'}
          </p>
        </div>

        <div className="flex items-center gap-5 text-[13px] font-medium text-[var(--mf-text-secondary)] shrink-0">
          <span className="inline-flex items-center gap-2 whitespace-nowrap">
            <span className="h-[2.5px] w-4 rounded-full bg-[#00C853]" />
            <span>{isAr ? 'الدخل' : 'Income'}</span>
          </span>
          <span className="inline-flex items-center gap-2 whitespace-nowrap">
            <span className="h-[2.5px] w-4 rounded-full bg-[#EF5350]" />
            <span>{isAr ? 'المصروفات' : 'Expenses'}</span>
          </span>
        </div>
      </div>

      <div className="h-72 2xl:h-80 w-full min-w-0">
        <ResponsiveContainer width="100%" height="100%">
          <LineChart data={data} margin={{ top: 12, right: 20, left: 6, bottom: 4 }}>
            <CartesianGrid strokeDasharray="2 2" vertical={false} stroke={gridColor} />
            <XAxis
              dataKey="month"
              stroke={axisColor}
              fontSize={12}
              tickLine={false}
              axisLine={{ stroke: gridColor }}
              interval="preserveStartEnd"
              padding={{ left: 6, right: 12 }}
            />
            <YAxis
              stroke={axisColor}
              fontSize={12}
              width={78}
              tickLine={false}
              axisLine={false}
              tickFormatter={(v) => formatEgpAxis(Number(v))}
            />
            <Tooltip
              contentStyle={{
                backgroundColor: isDark ? '#141418' : '#FFFFFF',
                borderColor: isDark ? '#27272A' : '#E4E4E7',
                borderRadius: '8px',
                fontSize: '13px',
                color: isDark ? '#FFFFFF' : '#000000',
              }}
              formatter={(value) => [`EGP ${Number(value).toLocaleString()}`, undefined]}
            />
            <Line
              type="monotone"
              dataKey="income"
              stroke="#00C853"
              strokeWidth={2.25}
              dot={{ r: 4, fill: '#00C853', strokeWidth: 0 }}
              activeDot={{ r: 6, fill: '#00C853' }}
              isAnimationActive={false}
              name={isAr ? 'الدخل' : 'Income'}
            />
            <Line
              type="monotone"
              dataKey="expense"
              stroke="#EF5350"
              strokeWidth={2.25}
              dot={{ r: 4, fill: '#EF5350', strokeWidth: 0 }}
              activeDot={{ r: 6, fill: '#EF5350' }}
              isAnimationActive={false}
              name={isAr ? 'المصروفات' : 'Expenses'}
            />
          </LineChart>
        </ResponsiveContainer>
      </div>
    </Card>
  );
};
