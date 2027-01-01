import React, { useState } from 'react';
import {
  Clock,
  Calendar,
  Globe,
  Tag,
  CheckCircle2,
  AlertTriangle,
  XCircle,
  Copy,
  Check,
} from 'lucide-react';
import { toast } from 'sonner';
import { useLocale } from '../../../core/context/LocaleContext';
import { Badge } from '../../../core/components/ui/Badge';
import { Button } from '../../../core/components/ui/Button';
import { ModalShell } from '../../../core/components/ui/ModalShell';
import { formatDate } from '../../../core/utils/formatters';
import type { AuditLogEntry } from '../types';
import {
  formatAuditAction,
  formatAuditCategory,
  formatAuditStatus,
  formatAdminName,
  formatAuditDetails,
} from '../utils/auditLocalization';

interface AuditLogDetailsModalProps {
  log: AuditLogEntry | null;
  isOpen: boolean;
  onClose: () => void;
}

export const AuditLogDetailsModal: React.FC<AuditLogDetailsModalProps> = ({
  log,
  isOpen,
  onClose,
}) => {
  const { t, isAr } = useLocale();
  const [copied, setCopied] = useState(false);

  if (!log) return null;

  const handleCopyDetails = () => {
    const text = JSON.stringify(log, null, 2);
    navigator.clipboard.writeText(text);
    setCopied(true);
    toast.success(t.auditLogs.modal.copiedToast);
    setTimeout(() => setCopied(false), 2000);
  };

  const getStatusIcon = (status: string) => {
    switch (status) {
      case 'Success':
        return <CheckCircle2 className="h-3.5 w-3.5 text-emerald-500" />;
      case 'Warning':
        return <AlertTriangle className="h-3.5 w-3.5 text-amber-500" />;
      default:
        return <XCircle className="h-3.5 w-3.5 text-rose-500" />;
    }
  };

  const getStatusVariant = (status: string) => {
    switch (status) {
      case 'Success':
        return 'success';
      case 'Warning':
        return 'warning';
      default:
        return 'danger';
    }
  };

  const getCategoryBadgeVariant = (cat: string) => {
    switch (cat) {
      case 'Security':
        return 'purple';
      case 'User Management':
        return 'info';
      case 'Billing & Pricing':
        return 'warning';
      default:
        return 'default';
    }
  };

  return (
    <ModalShell
      isOpen={isOpen}
      onClose={onClose}
      maxWidthClass="max-w-lg"
      closeLabel={isAr ? 'إغلاق' : 'Close'}
      title={formatAuditAction(log.action, isAr)}
      description={log.targetResource}
      footer={
        <div className="flex w-full items-center justify-between gap-2">
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={handleCopyDetails}
          >
            {copied ? <Check className="h-3.5 w-3.5 text-emerald-500" /> : <Copy className="h-3.5 w-3.5" />}
            <span>{t.auditLogs.modal.copyRecord}</span>
          </Button>

          <Button
            type="button"
            variant="primary"
            size="sm"
            onClick={onClose}
            className="px-4"
          >
            {t.auditLogs.modal.closeBtn}
          </Button>
        </div>
      }
    >
      <div className="space-y-4">
        {/* Status badge row */}
        <div className="flex items-center gap-2">
          <Badge variant={getStatusVariant(log.status)} className="text-[11px] font-semibold gap-1">
            {getStatusIcon(log.status)}
            <span>{formatAuditStatus(log.status, isAr)}</span>
          </Badge>
          <Badge variant={getCategoryBadgeVariant(log.category)} className="text-[11px] font-semibold">
            {formatAuditCategory(log.category, isAr)}
          </Badge>
        </div>

        {/* Admin Profile Box */}
        <div className="p-3.5 rounded-lg bg-[var(--mf-input)] border border-[var(--mf-border)] space-y-2">
          <span className="text-[10px] font-bold uppercase tracking-wider text-[var(--mf-text-muted)]">
            {t.auditLogs.modal.executedBy}
          </span>
          <div className="flex items-center gap-3">
            <div className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] font-bold text-xs">
              {log.adminName.trim().charAt(0).toUpperCase() || 'A'}
            </div>
            <div className="min-w-0 flex-1">
              <p className="text-sm font-semibold text-[var(--mf-text-primary)] truncate">
                {formatAdminName(log.adminName, isAr)}
              </p>
              <p className="text-xs text-[var(--mf-text-secondary)] font-mono truncate">
                {log.adminEmail}
              </p>
            </div>
          </div>
        </div>

        {/* Details Grid */}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5 text-xs">
          <div className="p-3 rounded-lg bg-[var(--mf-input)] border border-[var(--mf-border)] space-y-1">
            <span className="text-[10px] text-[var(--mf-text-muted)] font-bold uppercase tracking-wider flex items-center gap-1">
              <Tag className="h-3 w-3" />
              {t.auditLogs.modal.category}
            </span>
            <p className="font-semibold text-[var(--mf-text-primary)]">
              {formatAuditCategory(log.category, isAr)}
            </p>
          </div>

          <div className="p-3 rounded-lg bg-[var(--mf-input)] border border-[var(--mf-border)] space-y-1">
            <span className="text-[10px] text-[var(--mf-text-muted)] font-bold uppercase tracking-wider flex items-center gap-1">
              <Globe className="h-3 w-3" />
              {t.auditLogs.modal.ipAddress}
            </span>
            <p className="font-mono font-semibold text-[var(--mf-text-primary)]">
              {log.ipAddress || '127.0.0.1'}
            </p>
          </div>

          <div className="sm:col-span-2 p-3 rounded-lg bg-[var(--mf-input)] border border-[var(--mf-border)] flex flex-wrap items-center justify-between gap-2 text-xs text-[var(--mf-text-secondary)]">
            <span className="flex items-center gap-1.5">
              <Calendar className="h-3.5 w-3.5 text-[var(--mf-accent)]" />
              <span>{formatDate(log.createdAt, isAr ? 'ar-EG' : 'en-US')}</span>
            </span>
            <span className="flex items-center gap-1.5 font-mono tabular-nums">
              <Clock className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
              <span>
                {new Date(log.createdAt).toLocaleTimeString(isAr ? 'ar-EG' : 'en-US', {
                  hour: '2-digit',
                  minute: '2-digit',
                  second: '2-digit',
                })}
              </span>
            </span>
          </div>
        </div>

        {/* Extra Technical Details / Payload if available */}
        {log.details && (
          <div className="space-y-1.5 text-start">
            <span className="text-[11px] font-bold text-[var(--mf-text-muted)] uppercase tracking-wider">
              {t.auditLogs.modal.notesTitle}
            </span>
            <div className="p-3 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] text-xs font-mono text-[var(--mf-text-primary)] overflow-x-auto max-h-40">
              {formatAuditDetails(log.details, isAr)}
            </div>
          </div>
        )}
      </div>
    </ModalShell>
  );
};
