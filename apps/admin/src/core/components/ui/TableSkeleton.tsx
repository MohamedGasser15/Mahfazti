import React from 'react';
import { tableClasses } from './tableClasses';

interface TableSkeletonProps {
  columns?: number;
  rows?: number;
}

export const TableSkeleton: React.FC<TableSkeletonProps> = ({ columns = 5, rows = 6 }) => {
  return (
    <div className="rounded-xl border border-[var(--mf-border)] bg-[var(--mf-surface)] overflow-hidden">
      <div className="overflow-x-auto">
        <table className={tableClasses.table}>
          <thead className={tableClasses.thead}>
            <tr>
              {Array.from({ length: columns }).map((_, idx) => (
                <th key={idx} className={tableClasses.th}>
                  <div className="h-3 w-20 rounded bg-[var(--mf-border)] animate-pulse" />
                </th>
              ))}
            </tr>
          </thead>
          <tbody className={tableClasses.tbody}>
            {Array.from({ length: rows }).map((_, rowIdx) => (
              <tr key={rowIdx} className="h-[54px]">
                {Array.from({ length: columns }).map((_, colIdx) => (
                  <td key={colIdx} className={tableClasses.td}>
                    <div
                      className={`h-3.5 rounded bg-[var(--mf-surface-subtle)] animate-pulse ${
                        colIdx === 0 ? 'w-32' : colIdx === columns - 1 ? 'w-16 ms-auto' : 'w-24'
                      }`}
                    />
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
};
