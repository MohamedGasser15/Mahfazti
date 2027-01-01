import React, { useState } from 'react';
import {
  Edit2,
  Shield,
  UserCheck,
  UserX,
  Wallet,
  Calendar,
  Clock,
  Coins,
  Copy,
  Check,
  CheckCircle2,
  AlertCircle,
  Trash2,
} from 'lucide-react';
import { toast } from 'sonner';
import { useLocale } from '../../../core/context/LocaleContext';
import { Badge } from '../../../core/components/ui/Badge';
import { Button } from '../../../core/components/ui/Button';
import { ModalShell } from '../../../core/components/ui/ModalShell';
import { formatDate } from '../../../core/utils/formatters';
import type { UserItem } from '../types';

interface UserDetailsModalProps {
  user: UserItem | null;
  isOpen: boolean;
  onClose: () => void;
  onToggleStatus: (userId: string) => Promise<void>;
  onChangeRole: (userId: string, role: 'SuperAdmin' | 'Admin' | 'User') => Promise<void>;
  onEdit?: (user: UserItem) => void;
  onDelete?: (user: UserItem) => void;
  isCurrentUser?: boolean;
}

export const UserDetailsModal: React.FC<UserDetailsModalProps> = ({
  user,
  isOpen,
  onClose,
  onToggleStatus,
  onChangeRole,
  onEdit,
  onDelete,
  isCurrentUser = false,
}) => {
  const { t, isAr } = useLocale();
  const [copied, setCopied] = useState(false);
  const [isUpdatingStatus, setIsUpdatingStatus] = useState(false);
  const [isUpdatingRole, setIsUpdatingRole] = useState(false);

  if (!user) return null;

  const handleCopyId = () => {
    navigator.clipboard.writeText(user.id);
    setCopied(true);
    toast.success(t.users.detailsModal.idCopiedToast);
    setTimeout(() => setCopied(false), 2000);
  };

  const handleStatusToggle = async () => {
    setIsUpdatingStatus(true);
    try {
      await onToggleStatus(user.id);
      toast.success(
        user.isActive
          ? t.users.toasts.userSuspended
          : t.users.toasts.userActivated
      );
    } catch {
      toast.error(t.users.toasts.statusFailed);
    } finally {
      setIsUpdatingStatus(false);
    }
  };

  const handleRoleChange = async (newRole: 'SuperAdmin' | 'Admin' | 'User') => {
    if (newRole === user.role) return;
    setIsUpdatingRole(true);
    try {
      await onChangeRole(user.id, newRole);
      toast.success(`${t.users.toasts.roleUpdated}: ${newRole}`);
    } catch {
      toast.error(t.users.toasts.statusFailed);
    } finally {
      setIsUpdatingRole(false);
    }
  };

  const getRoleBadgeVariant = (role: string) => {
    switch (role) {
      case 'SuperAdmin':
        return 'purple';
      case 'Admin':
        return 'info';
      default:
        return 'default';
    }
  };

  return (
    <ModalShell
      isOpen={isOpen}
      onClose={onClose}
      maxWidthClass="max-w-2xl"
      closeLabel={isAr ? 'إغلاق' : 'Close'}
      title={user.fullName}
      description={user.email}
      footer={
        <div className="flex w-full flex-wrap items-center justify-between gap-2">
          <div className="flex flex-wrap items-center gap-2">
            {onEdit && (
              <Button
                type="button"
                variant="primary"
                size="sm"
                onClick={() => {
                  onClose();
                  onEdit(user);
                }}
              >
                <Edit2 className="h-4 w-4" />
                <span>{t.users.actionsMenu.editProfile}</span>
              </Button>
            )}

            <Button
              type="button"
              variant={user.isActive ? 'danger' : 'outline'}
              size="sm"
              onClick={handleStatusToggle}
              isLoading={isUpdatingStatus}
            >
              {user.isActive ? (
                <>
                  <UserX className="h-4 w-4" />
                  <span>{t.users.actionsMenu.suspendAccount}</span>
                </>
              ) : (
                <>
                  <UserCheck className="h-4 w-4" />
                  <span>{t.users.actionsMenu.activateAccount}</span>
                </>
              )}
            </Button>

            {!isCurrentUser && onDelete && (
              <Button
                type="button"
                variant="danger"
                size="sm"
                onClick={() => {
                  onClose();
                  onDelete(user);
                }}
              >
                <Trash2 className="h-4 w-4" />
                <span>{t.users.actionsMenu.deleteAccount}</span>
              </Button>
            )}
          </div>

          <Button type="button" variant="outline" size="sm" onClick={onClose}>
            {t.users.detailsModal.closeBtn}
          </Button>
        </div>
      }
    >
      <div className="space-y-5">
        {/* Identity strip */}
        <div className="flex flex-wrap items-center justify-between gap-3 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] p-3.5">
          <div className="flex items-center gap-3">
            <div className="relative flex h-11 w-11 shrink-0 items-center justify-center rounded-lg bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] font-bold text-base">
              {user.fullName.charAt(0).toUpperCase()}
              <span
                className={`absolute -bottom-0.5 -end-0.5 h-3 w-3 rounded-full border-2 border-[var(--mf-surface)] ${
                  user.isActive ? 'bg-emerald-500' : 'bg-rose-500'
                }`}
              />
            </div>
            <div className="flex flex-wrap items-center gap-2">
              <Badge variant={getRoleBadgeVariant(user.role)} className="gap-1 font-semibold">
                {user.role === 'SuperAdmin' && <Shield className="h-3 w-3" />}
                {user.role}
              </Badge>
              <button
                type="button"
                onClick={handleCopyId}
                className="inline-flex items-center gap-1 text-xs font-mono text-[var(--mf-text-secondary)] hover:text-[var(--mf-text-primary)] transition-colors cursor-pointer"
              >
                <span>ID: {user.id}</span>
                {copied ? <Check className="h-3.5 w-3.5 text-emerald-500" /> : <Copy className="h-3.5 w-3.5" />}
              </button>
            </div>
          </div>
        </div>

        {/* Quick Metrics Grid */}
        <div className="grid grid-cols-2 sm:grid-cols-4 gap-3">
          <div className="p-3.5 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] flex flex-col justify-between">
            <span className="text-[11px] font-semibold text-[var(--mf-text-muted)] uppercase tracking-wider">
              {t.users.detailsModal.accountStatusLabel}
            </span>
            <div className="mt-2 flex items-center gap-1.5">
              <span
                className={`h-2 w-2 rounded-full ${
                  user.isActive ? 'bg-emerald-500' : 'bg-rose-500'
                }`}
              />
              <span className={`text-xs font-bold ${user.isActive ? 'text-[var(--mf-success-text)]' : 'text-[var(--mf-danger-text)]'}`}>
                {user.isActive ? t.users.detailsModal.activeStatus : t.users.detailsModal.suspendedStatus}
              </span>
            </div>
          </div>

          <div className="p-3.5 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] flex flex-col justify-between">
            <span className="text-[11px] font-semibold text-[var(--mf-text-muted)] uppercase tracking-wider">
              {t.users.table.emailStatus}
            </span>
            <div className="mt-2 flex items-center gap-1.5">
              {user.emailConfirmed ? (
                <span className="inline-flex items-center gap-1 text-xs font-bold text-[var(--mf-success-text)]">
                  <CheckCircle2 className="h-3.5 w-3.5" />
                  {t.users.table.verified}
                </span>
              ) : (
                <span className="inline-flex items-center gap-1 text-xs font-bold text-[var(--mf-warning-text)]">
                  <AlertCircle className="h-3.5 w-3.5" />
                  {t.users.table.unverified}
                </span>
              )}
            </div>
          </div>

          <div className="p-3.5 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] flex flex-col justify-between">
            <span className="text-[11px] font-semibold text-[var(--mf-text-muted)] uppercase tracking-wider">
              {t.users.detailsModal.walletsCountLabel}
            </span>
            <div className="mt-2 flex items-center gap-1.5 text-xs font-bold text-[var(--mf-text-primary)] tabular-nums">
              <Wallet className="h-3.5 w-3.5 text-[var(--mf-accent)]" />
              <span>
                {user.walletsCount}{' '}
                {!isAr && user.walletsCount === 1 ? 'Wallet' : t.users.table.walletsCount}
              </span>
            </div>
          </div>

          <div className="p-3.5 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] flex flex-col justify-between">
            <span className="text-[11px] font-semibold text-[var(--mf-text-muted)] uppercase tracking-wider">
              {t.users.detailsModal.currencyLabel}
            </span>
            <div className="mt-2 flex items-center gap-1.5 text-xs font-bold text-[var(--mf-text-primary)] font-mono">
              <Coins className="h-3.5 w-3.5 text-amber-500" />
              <span>{user.currency}</span>
            </div>
          </div>
        </div>

        {/* Dates info box */}
        <div className="p-4 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] grid grid-cols-1 sm:grid-cols-2 gap-4 text-xs">
          <div className="flex items-center gap-2.5">
            <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-[var(--mf-hover)] text-[var(--mf-text-secondary)]">
              <Calendar className="h-4 w-4" />
            </div>
            <div>
              <span className="text-[var(--mf-text-muted)] block text-[11px]">
                {t.users.detailsModal.joinedDateLabel}
              </span>
              <span className="font-semibold text-[var(--mf-text-primary)] tabular-nums">
                {formatDate(user.createdAt)}
              </span>
            </div>
          </div>

          <div className="flex items-center gap-2.5">
            <div className="flex h-8 w-8 items-center justify-center rounded-lg bg-[var(--mf-hover)] text-[var(--mf-text-secondary)]">
              <Clock className="h-4 w-4" />
            </div>
            <div>
              <span className="text-[var(--mf-text-muted)] block text-[11px]">
                {t.users.detailsModal.lastLoginLabel}
              </span>
              <span className="font-semibold text-[var(--mf-text-primary)] tabular-nums">
                {user.lastLoginAt ? formatDate(user.lastLoginAt) : t.users.detailsModal.neverLoggedIn}
              </span>
            </div>
          </div>
        </div>

        {/* Role Management Card */}
        <div className="space-y-2.5">
          <label className="text-xs font-bold text-[var(--mf-text-primary)] flex items-center gap-1.5">
            <Shield className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
            {t.users.detailsModal.roleSectionTitle}
          </label>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-2.5">
            {(['User', 'Admin', 'SuperAdmin'] as const).map((roleOption) => {
              const isSelected = user.role === roleOption;
              return (
                <button
                  key={roleOption}
                  type="button"
                  disabled={isUpdatingRole}
                  onClick={() => handleRoleChange(roleOption)}
                  className={`p-3 rounded-lg border text-center transition-colors flex flex-col items-center gap-1.5 cursor-pointer ${
                    isSelected
                      ? 'border-transparent bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] font-semibold'
                      : 'border-[var(--mf-border)] bg-[var(--mf-surface-subtle)] hover:bg-[var(--mf-hover)] text-[var(--mf-text-secondary)]'
                  }`}
                >
                  <Shield className="h-4 w-4" />
                  <span className="text-xs">{roleOption}</span>
                  <span className="text-[10px] opacity-75">
                    {roleOption === 'SuperAdmin'
                      ? t.users.detailsModal.roleDescriptions.superAdmin
                      : roleOption === 'Admin'
                      ? t.users.detailsModal.roleDescriptions.admin
                      : t.users.detailsModal.roleDescriptions.user}
                  </span>
                </button>
              );
            })}
          </div>
        </div>
      </div>
    </ModalShell>
  );
};
