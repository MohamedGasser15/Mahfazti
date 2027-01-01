import React from 'react';
import {
  Trash2,
  ShieldAlert,
  Wallet,
  Coins,
  ShieldCheck,
  Calendar,
  Users as UsersIcon,
} from 'lucide-react';
import { useLocale } from '../../../core/context/LocaleContext';
import { Badge } from '../../../core/components/ui/Badge';
import { Button } from '../../../core/components/ui/Button';
import { ModalShell } from '../../../core/components/ui/ModalShell';
import { formatDate } from '../../../core/utils/formatters';
import type { UserItem } from '../types';

interface DeleteUserModalProps {
  user?: UserItem | null;
  users?: UserItem[];
  isOpen: boolean;
  onClose: () => void;
  onConfirmDelete: (userIds: string[]) => Promise<void>;
  isDeleting?: boolean;
  currentUserId?: string;
}

export const DeleteUserModal: React.FC<DeleteUserModalProps> = ({
  user,
  users,
  isOpen,
  onClose,
  onConfirmDelete,
  isDeleting = false,
  currentUserId,
}) => {
  const { t, isAr } = useLocale();

  const targetUsers: UserItem[] = React.useMemo(() => {
    if (users && users.length > 0) return users;
    if (user) return [user];
    return [];
  }, [user, users]);

  const safeTargetUsers = React.useMemo(() => {
    if (!currentUserId) return targetUsers;
    const cleanCurrent = currentUserId.replace('u-', '');
    return targetUsers.filter((u) => u.id.replace('u-', '') !== cleanCurrent);
  }, [targetUsers, currentUserId]);

  const excludedSelf = targetUsers.length > safeTargetUsers.length;

  if (targetUsers.length === 0) return null;

  const isMultiple = safeTargetUsers.length > 1;

  const handleConfirm = async () => {
    const ids = safeTargetUsers.map((u) => u.id);
    if (ids.length > 0) {
      await onConfirmDelete(ids);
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
      maxWidthClass="max-w-md"
      closeLabel={isAr ? 'إغلاق' : 'Close'}
      disableBackdropClose={isDeleting}
      title={
        isMultiple
          ? `(${safeTargetUsers.length}) ${t.users.deleteModal.titleMultiple}`
          : t.users.deleteModal.titleSingle
      }
      description={
        isMultiple
          ? t.users.deleteModal.descMultiple
          : t.users.deleteModal.descSingle
      }
      footer={
        <>
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={onClose}
            disabled={isDeleting}
          >
            {t.users.deleteModal.cancelBtn}
          </Button>
          <Button
            type="button"
            variant="danger"
            size="sm"
            isLoading={isDeleting}
            disabled={isDeleting || safeTargetUsers.length === 0}
            onClick={handleConfirm}
          >
            <Trash2 className="h-3.5 w-3.5" />
            <span>
              {isDeleting
                ? t.users.deleteModal.deletingBtn
                : safeTargetUsers.length === 0
                ? t.users.actionsMenu.protectedAccountTooltip
                : isMultiple
                ? t.users.deleteModal.confirmBtnMultiple
                : t.users.deleteModal.confirmBtnSingle}
            </span>
          </Button>
        </>
      }
    >
      <div className="space-y-4">
        {excludedSelf && (
          <div className="p-2.5 rounded-lg bg-blue-50/80 dark:bg-blue-950/30 border border-blue-200/80 dark:border-blue-900/40 flex items-center gap-2 text-xs text-blue-800 dark:text-blue-300">
            <ShieldCheck className="h-4 w-4 shrink-0 text-[var(--mf-accent)]" />
            <span>{t.users.deleteModal.selfProtectedAlert}</span>
          </div>
        )}

        {safeTargetUsers.length === 0 ? (
          <div className="p-4 rounded-lg bg-amber-50 dark:bg-amber-950/30 border border-amber-200 dark:border-amber-800/80 text-center text-xs text-amber-800 dark:text-amber-300">
            {t.users.deleteModal.selfProtectedAlert}
          </div>
        ) : !isMultiple && safeTargetUsers[0] ? (
          <div className="p-3.5 rounded-lg bg-[var(--mf-input)] border border-[var(--mf-border)] space-y-2.5">
            <div className="flex items-center gap-3">
              <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] font-bold text-sm">
                {safeTargetUsers[0].fullName.trim()
                  ? safeTargetUsers[0].fullName.trim().charAt(0).toUpperCase()
                  : '?'}
              </div>
              <div className="min-w-0 flex-1 text-start">
                <div className="flex items-center gap-2">
                  <p className="text-sm font-semibold text-[var(--mf-text-primary)] truncate">
                    {safeTargetUsers[0].fullName}
                  </p>
                  <Badge
                    variant={getRoleBadgeVariant(safeTargetUsers[0].role)}
                    className="text-[10px] py-0 px-1.5 font-semibold"
                  >
                    {safeTargetUsers[0].role}
                  </Badge>
                </div>
                <p className="text-xs text-[var(--mf-text-secondary)] font-mono truncate">
                  {safeTargetUsers[0].email}
                </p>
              </div>
            </div>

            <div className="pt-2 border-t border-[var(--mf-border)] flex items-center justify-between text-xs text-[var(--mf-text-secondary)]">
              <span className="flex items-center gap-1 tabular-nums">
                <Calendar className="h-3.5 w-3.5" />
                {formatDate(safeTargetUsers[0].createdAt)}
              </span>
              <span className="flex items-center gap-1 font-semibold text-[var(--mf-text-primary)] tabular-nums">
                <Wallet className="h-3.5 w-3.5 text-[var(--mf-accent)]" />
                {safeTargetUsers[0].walletsCount}{' '}
                {!isAr && safeTargetUsers[0].walletsCount === 1
                  ? 'Wallet'
                  : t.users.table.walletsCount}{' '}
                &bull;{' '}
                {safeTargetUsers[0].currency}
              </span>
            </div>
          </div>
        ) : (
          <div className="p-3.5 rounded-lg bg-[var(--mf-input)] border border-[var(--mf-border)] space-y-2.5">
            <div className="flex items-center justify-between">
              <span className="text-xs font-bold text-[var(--mf-text-primary)] flex items-center gap-1.5">
                <UsersIcon className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
                {t.users.deleteModal.userToDeleteLabel}
              </span>
              <span className="text-xs font-semibold text-[var(--mf-danger-text)] tabular-nums">
                {safeTargetUsers.length} {t.users.pagination.users}
              </span>
            </div>

            <div className="max-h-28 overflow-y-auto space-y-1.5 pe-1">
              {safeTargetUsers.map((u) => (
                <div
                  key={u.id}
                  className="flex items-center justify-between px-2.5 py-1.5 rounded-lg bg-[var(--mf-surface)] border border-[var(--mf-border)] text-xs"
                >
                  <span className="font-semibold text-[var(--mf-text-primary)] truncate max-w-[170px]">
                    {u.fullName}
                  </span>
                  <span className="text-[11px] font-mono text-[var(--mf-text-muted)] truncate max-w-[130px]">
                    {u.email}
                  </span>
                </div>
              ))}
            </div>
          </div>
        )}

        <div className="space-y-1.5 text-start">
          <p className="text-[11px] font-bold text-[var(--mf-text-muted)] uppercase tracking-wider">
            {t.users.deleteModal.cascadingWipeListTitle}
          </p>
          <div className="grid grid-cols-1 gap-1.5 text-xs text-[var(--mf-text-secondary)]">
            <div className="flex items-center gap-2 p-2 rounded-lg bg-rose-500/5 dark:bg-rose-500/10 border border-rose-500/10">
              <Wallet className="h-3.5 w-3.5 text-rose-500 shrink-0" />
              <span>{t.users.deleteModal.walletsWipe}</span>
            </div>
            <div className="flex items-center gap-2 p-2 rounded-lg bg-rose-500/5 dark:bg-rose-500/10 border border-rose-500/10">
              <Coins className="h-3.5 w-3.5 text-rose-500 shrink-0" />
              <span>{t.users.deleteModal.budgetsWipe}</span>
            </div>
            <div className="flex items-center gap-2 p-2 rounded-lg bg-rose-500/5 dark:bg-rose-500/10 border border-rose-500/10">
              <ShieldAlert className="h-3.5 w-3.5 text-rose-500 shrink-0" />
              <span>{t.users.deleteModal.userProfileWipe}</span>
            </div>
          </div>
        </div>
      </div>
    </ModalShell>
  );
};
