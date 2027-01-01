import React from 'react';
import { AlertCircle, CheckCircle2, Clock } from 'lucide-react';
import { useSupport } from '../hooks/useSupport';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { Card } from '../../../core/components/ui/Card';
import { Badge } from '../../../core/components/ui/Badge';
import { Button } from '../../../core/components/ui/Button';
import { formatDate } from '../../../core/utils/formatters';
import { useLocale } from '../../../core/context/LocaleContext';

export const SupportPage: React.FC = () => {
  const { isAr } = useLocale();
  const { tickets, statusFilter, setStatusFilter, updateStatus, isLoading } = useSupport();

  return (
    <div className="space-y-5">
      <PageHeader
        title={isAr ? 'تذاكر الدعم والملاحظات' : 'Support Tickets'}
        description={
          isAr
            ? 'إدارة استفسارات المستخدمين وشكاوى الفوترة واقتراحات الميزات.'
            : 'Handle user queries, billing complaints, and mobile feature requests.'
        }
      />

      <div className="flex flex-wrap items-center gap-1 border-b border-[var(--mf-border)]">
        {(['all', 'Open', 'In Progress', 'Resolved'] as const).map((tab) => {
          const active = statusFilter === tab;
          return (
            <button
              key={tab}
              type="button"
              onClick={() => setStatusFilter(tab)}
              className={`relative px-3.5 py-2.5 text-[13px] font-semibold transition-colors cursor-pointer whitespace-nowrap ${
                active
                  ? 'text-[var(--mf-text-primary)]'
                  : 'text-[var(--mf-text-secondary)] hover:text-[var(--mf-text-primary)]'
              }`}
            >
              {tab === 'all'
                ? isAr ? 'كل التذاكر' : 'All Tickets'
                : tab === 'Open'
                ? isAr ? 'مفتوحة' : 'Open'
                : tab === 'In Progress'
                ? isAr ? 'قيد المعالجة' : 'In Progress'
                : isAr ? 'تم حلها' : 'Resolved'}
              {active && (
                <span className="absolute inset-x-0 bottom-0 h-[2px] bg-[var(--mf-text-primary)]" />
              )}
            </button>
          );
        })}
      </div>

      {isLoading ? (
        <div className="p-8 text-center text-[13px] text-[var(--mf-text-muted)]">
          {isAr ? 'جاري تحميل التذاكر...' : 'Loading support tickets...'}
        </div>
      ) : tickets.length === 0 ? (
        <Card className="p-10 text-center text-sm text-[var(--mf-text-secondary)]">
          {isAr ? 'لا توجد تذاكر في هذه الحالة.' : 'No tickets match this filter.'}
        </Card>
      ) : (
        <div className="space-y-4">
          {tickets.map((ticket) => (
            <Card key={ticket.id} className="p-5 space-y-4">
              <div className="flex flex-col gap-2 sm:flex-row sm:items-start sm:justify-between">
                <div className="min-w-0">
                  <div className="mb-1 flex flex-wrap items-center gap-2 text-xs text-[var(--mf-text-secondary)]">
                    <span className="font-mono font-bold text-[var(--mf-accent)]">
                      {ticket.ticketNumber}
                    </span>
                    <span>&bull;</span>
                    <span className="font-medium">{ticket.category}</span>
                    <span>&bull;</span>
                    <span className="text-[var(--mf-text-muted)]">
                      {formatDate(ticket.createdAt)}
                    </span>
                  </div>
                  <h3 dir="auto" className="text-[15px] font-bold text-[var(--mf-text-primary)]">
                    {ticket.subject}
                  </h3>
                </div>

                <div className="flex items-center gap-2 shrink-0">
                  <Badge variant={ticket.priority === 'High' ? 'danger' : 'warning'}>
                    {ticket.priority === 'High' && <AlertCircle className="h-3 w-3" />}
                    {isAr
                      ? ticket.priority === 'High'
                        ? 'عالية'
                        : ticket.priority === 'Medium'
                        ? 'متوسطة'
                        : 'منخفضة'
                      : ticket.priority}
                  </Badge>
                  <Badge variant={ticket.status === 'Resolved' ? 'success' : 'default'}>
                    {isAr
                      ? ticket.status === 'Open'
                        ? 'مفتوحة'
                        : ticket.status === 'In Progress'
                        ? 'قيد المعالجة'
                        : ticket.status === 'Resolved'
                        ? 'تم حلها'
                        : ticket.status
                      : ticket.status}
                  </Badge>
                </div>
              </div>

              <div dir="auto" className="rounded-lg border border-[var(--mf-border)] bg-[var(--mf-surface-subtle)] p-4 text-[13px] leading-relaxed text-[var(--mf-text-primary)]">
                &ldquo;{ticket.message}&rdquo;
              </div>

              <div className="flex flex-col gap-3 border-t border-[var(--mf-border)] pt-3 text-[13px] sm:flex-row sm:items-center sm:justify-between">
                <div className="flex flex-wrap items-center gap-1.5 text-[var(--mf-text-secondary)]">
                  <span className="font-semibold text-[var(--mf-text-primary)]">
                    {ticket.userName}
                  </span>
                  <span>({ticket.userEmail})</span>
                </div>

                <div className="flex items-center gap-2">
                  {ticket.status !== 'Resolved' && (
                    <Button
                      size="sm"
                      variant="primary"
                      onClick={() => updateStatus(ticket.id, 'Resolved')}
                    >
                      <CheckCircle2 className="h-3.5 w-3.5" />
                      <span>{isAr ? 'تم الحل' : 'Mark Resolved'}</span>
                    </Button>
                  )}
                  {ticket.status === 'Open' && (
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={() => updateStatus(ticket.id, 'In Progress')}
                    >
                      <Clock className="h-3.5 w-3.5" />
                      <span>{isAr ? 'بدء المعالجة' : 'Start Handling'}</span>
                    </Button>
                  )}
                </div>
              </div>
            </Card>
          ))}
        </div>
      )}
    </div>
  );
};
