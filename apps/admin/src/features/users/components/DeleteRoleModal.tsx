import React from 'react';
import { AlertTriangle, Trash2, ShieldAlert } from 'lucide-react';
import { Button } from '../../../core/components/ui/Button';
import { ModalShell } from '../../../core/components/ui/ModalShell';
import type { RoleDefinition } from '../types';

interface DeleteRoleModalProps {
  isOpen: boolean;
  onClose: () => void;
  onConfirm: (role: RoleDefinition) => Promise<void>;
  roleToDelete: RoleDefinition | null;
  isSubmitting: boolean;
  isAr: boolean;
}

export const DeleteRoleModal: React.FC<DeleteRoleModalProps> = ({
  isOpen,
  onClose,
  onConfirm,
  roleToDelete,
  isSubmitting,
  isAr,
}) => {
  if (!roleToDelete) return null;

  const isSystem = roleToDelete.isSystem;
  const hasUsers = roleToDelete.usersCount > 0;

  return (
    <ModalShell
      isOpen={isOpen}
      onClose={onClose}
      maxWidthClass="max-w-md"
      closeLabel={isAr ? 'إغلاق' : 'Close'}
      title={
        isSystem
          ? isAr
            ? 'لا يمكن حذف هذه الرتبة'
            : 'Protected System Role'
          : isAr
          ? `تأكيد حذف رتبة: ${roleToDelete.name}`
          : `Delete Role: ${roleToDelete.name}`
      }
      footer={
        <>
          <Button
            type="button"
            variant="outline"
            size="sm"
            onClick={onClose}
            disabled={isSubmitting}
          >
            {isAr ? 'إلغاء' : 'Cancel'}
          </Button>

          {!isSystem && !hasUsers && (
            <Button
              type="button"
              variant="danger"
              size="sm"
              isLoading={isSubmitting}
              onClick={() => onConfirm(roleToDelete)}
            >
              <Trash2 className="h-4 w-4" />
              <span>{isAr ? 'تأكيد الحذف' : 'Confirm Delete'}</span>
            </Button>
          )}
        </>
      }
    >
      <div className="flex items-start gap-3">
        <div className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg bg-rose-50 dark:bg-rose-950/50 text-rose-600 dark:text-rose-400">
          {isSystem ? <ShieldAlert className="h-5 w-5" /> : <AlertTriangle className="h-5 w-5" />}
        </div>
        <p className="text-sm text-[var(--mf-text-secondary)] leading-relaxed">
          {isSystem
            ? isAr
              ? `الرتبة "${roleToDelete.name}" هي رتبة نظام أساسية ومحمية بشكل دائم لمنع توقف الصلاحيات والتحكم.`
              : `The role "${roleToDelete.name}" is a core system role and cannot be deleted.`
            : hasUsers
            ? isAr
              ? `هذه الرتبة مسندة حالياً إلى ${roleToDelete.usersCount} مستخدم(ين). يجب إعادة تعيين رتب هؤلاء المستخدمين أولاً قبل حذف الرتبة نهائياً.`
              : `This role is currently assigned to ${roleToDelete.usersCount} user(s). You must reassign them to another role before deleting.`
            : isAr
            ? `هل أنت متأكد من رغبتك في حذف الرتبة "${roleToDelete.name}" نهائياً من مصفوفة الصلاحيات؟ هذا الإجراء لا يمكن التراجع عنه.`
            : `Are you sure you want to permanently delete "${roleToDelete.name}"? This action cannot be undone.`}
        </p>
      </div>
    </ModalShell>
  );
};
