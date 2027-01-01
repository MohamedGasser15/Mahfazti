import React from 'react';
import { ChevronLeft, ChevronRight, Search, AlertCircle, Inbox } from 'lucide-react';
import { Button } from './Button';

export interface DataTablePaginationProps {
  currentPage: number;
  pageSize: number;
  totalCount: number;
  totalPages: number;
  onPageChange: (page: number) => void;
  onPrev: () => void;
  onNext: () => void;
  itemLabel?: string;
}

interface DataTableShellProps {
  toolbar?: React.ReactNode;
  children: React.ReactNode;
  isLoading?: boolean;
  loadingText?: string;
  isEmpty?: boolean;
  emptyTitle?: string;
  emptyDescription?: string;
  error?: string | null;
  pagination?: DataTablePaginationProps;
  className?: string;
}

export const DataTableShell: React.FC<DataTableShellProps> = ({
  toolbar,
  children,
  isLoading = false,
  loadingText = 'Loading records...',
  isEmpty = false,
  emptyTitle = 'No records found',
  emptyDescription = 'Try adjusting your search or filter criteria.',
  error = null,
  pagination,
  className = '',
}) => {
  const startRecord =
    pagination && pagination.totalCount > 0
      ? (pagination.currentPage - 1) * pagination.pageSize + 1
      : 0;
  const endRecord = pagination
    ? Math.min(pagination.currentPage * pagination.pageSize, pagination.totalCount)
    : 0;

  return (
    <div
      className={`rounded-xl border border-[var(--mf-border)] bg-[var(--mf-surface)] overflow-hidden ${className}`}
    >
      {toolbar && (
        <div className="flex flex-col gap-3 border-b border-[var(--mf-border)] p-4 sm:flex-row sm:items-center sm:justify-between">
          {toolbar}
        </div>
      )}

      {error ? (
        <div
          role="alert"
          className="flex flex-col items-center justify-center gap-2 px-6 py-12 text-center"
        >
          <AlertCircle className="h-5 w-5 text-[#D32F2F] dark:text-[#EF5350]" />
          <p className="text-sm font-semibold text-black dark:text-white">{error}</p>
        </div>
      ) : isLoading ? (
        <div className="px-6 py-12 text-center">
          <div className="mx-auto mb-3 h-5 w-5 animate-spin rounded-full border-2 border-zinc-300 dark:border-zinc-700 border-t-black dark:border-t-white" />
          <p className="text-xs font-medium text-zinc-500 dark:text-zinc-400">{loadingText}</p>
        </div>
      ) : isEmpty ? (
        <div className="flex flex-col items-center justify-center gap-1.5 px-6 py-12 text-center">
          <Inbox className="h-5 w-5 text-zinc-400 dark:text-zinc-500" />
          <p className="text-sm font-semibold text-black dark:text-white">{emptyTitle}</p>
          <p className="text-xs text-zinc-500 dark:text-zinc-400">{emptyDescription}</p>
        </div>
      ) : (
        <div className="overflow-x-auto">{children}</div>
      )}

      {!isLoading && !error && pagination && pagination.totalCount > 0 && (
        <div className="flex flex-col gap-3 border-t border-[var(--mf-border)] bg-[var(--mf-surface-subtle)] px-4 2xl:px-5 py-3.5 sm:flex-row sm:items-center sm:justify-between">
          <p className="text-[13px] text-[var(--mf-text-secondary)] text-center sm:text-start tabular-nums">
            Showing <span className="font-semibold text-[var(--mf-text-primary)]">{startRecord}</span>–
            <span className="font-semibold text-[var(--mf-text-primary)]">{endRecord}</span> of{' '}
            <span className="font-semibold text-[var(--mf-text-primary)]">{pagination.totalCount}</span>{' '}
            {pagination.itemLabel ?? 'records'}
          </p>

          <div className="flex items-center justify-center gap-1.5">
            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={pagination.onPrev}
              disabled={pagination.currentPage <= 1}
              className="px-3 min-h-[36px]"
            >
              <ChevronLeft className="h-4 w-4 rtl:rotate-180" />
              <span>Prev</span>
            </Button>

            <div className="flex items-center gap-1">
              {Array.from({ length: pagination.totalPages }, (_, i) => i + 1)
                .slice(Math.max(0, pagination.currentPage - 3), Math.max(5, pagination.currentPage + 2))
                .map((pageNum) => (
                  <button
                    key={pageNum}
                    type="button"
                    onClick={() => pagination.onPageChange(pageNum)}
                    className={`h-9 min-w-9 px-2.5 rounded-lg text-[13px] font-semibold tabular-nums transition-colors cursor-pointer ${
                      pagination.currentPage === pageNum
                        ? 'bg-black text-white dark:bg-white dark:text-black'
                        : 'border border-zinc-200 dark:border-[#27272A] text-zinc-600 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-[#1C1C22]'
                    }`}
                  >
                    {pageNum}
                  </button>
                ))}
            </div>

            <Button
              type="button"
              variant="outline"
              size="sm"
              onClick={pagination.onNext}
              disabled={pagination.currentPage >= pagination.totalPages}
              className="px-3 min-h-[36px]"
            >
              <span>Next</span>
              <ChevronRight className="h-4 w-4 rtl:rotate-180" />
            </Button>
          </div>
        </div>
      )}
    </div>
  );
};

interface TableSearchInputProps {
  value: string;
  onChange: (value: string) => void;
  placeholder?: string;
  className?: string;
}

export const TableSearchInput: React.FC<TableSearchInputProps> = ({
  value,
  onChange,
  placeholder = 'Search...',
  className = '',
}) => (
  <div className={`relative flex-1 min-w-0 max-w-md ${className}`}>
    <Search className="pointer-events-none absolute top-1/2 start-3 h-4 w-4 -translate-y-1/2 text-zinc-400 dark:text-zinc-500" />
    <input
      type="text"
      value={value}
      onChange={(e) => onChange(e.target.value)}
      placeholder={placeholder}
      className="h-10 w-full rounded-lg border border-[var(--mf-border)] bg-[var(--mf-input)] py-2 ps-9 pe-3 text-sm text-[var(--mf-text-primary)] placeholder:text-[var(--mf-text-muted)] focus:border-[var(--mf-focus)] focus:bg-[var(--mf-surface)] focus:outline-none transition-colors"
    />
  </div>
);
