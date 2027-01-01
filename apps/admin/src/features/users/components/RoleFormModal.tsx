import React, { useState } from 'react';
import { Check, AlertCircle, ShieldCheck } from 'lucide-react';
import { Button } from '../../../core/components/ui/Button';
import { ModalShell } from '../../../core/components/ui/ModalShell';
import { formInputClass, formLabelClass, formTextareaClass } from '../../../core/components/ui/formClasses';
import type { RoleDefinition } from '../types';

interface RoleFormModalProps {
  isOpen: boolean;
  onClose: () => void;
  onSubmit: (formData: { name: string; description: string }) => Promise<void>;
  roleToEdit?: RoleDefinition | null;
  isSubmitting: boolean;
  isAr: boolean;
}

export const RoleFormModal: React.FC<RoleFormModalProps> = ({
  isOpen,
  onClose,
  onSubmit,
  roleToEdit,
  isSubmitting,
  isAr,
}) => {
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [error, setError] = useState<string | null>(null);

  const isEditing = Boolean(roleToEdit);
  const isSystem = roleToEdit?.isSystem || false;

  const [prevIsOpen, setPrevIsOpen] = useState(false);
  const [prevRoleToEdit, setPrevRoleToEdit] = useState(roleToEdit);

  if (isOpen !== prevIsOpen || roleToEdit !== prevRoleToEdit) {
    setPrevIsOpen(isOpen);
    setPrevRoleToEdit(roleToEdit);
    if (isOpen) {
      if (roleToEdit) {
        setName(roleToEdit.name);
        setDescription(roleToEdit.description || '');
      } else {
        setName('');
        setDescription('');
      }
      setError(null);
    }
  }

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!name.trim()) {
      setError(isAr ? 'يرجى كتابة اسم الرتبة' : 'Role name is required');
      return;
    }

    try {
      await onSubmit({
        name: name.trim(),
        description: description.trim(),
      });
      onClose();
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : String(err);
      setError(msg || (isAr ? 'حدث خطأ أثناء حفظ الرتبة' : 'Failed to save role'));
    }
  };

  return (
    <ModalShell
      isOpen={isOpen}
      onClose={onClose}
      maxWidthClass="max-w-2xl"
      closeLabel={isAr ? 'إغلاق' : 'Close'}
      title={
        isEditing
          ? isAr
            ? `تعديل بيانات الرتبة: ${roleToEdit?.name || ''}`
            : `Edit Role: ${roleToEdit?.name || ''}`
          : isAr
          ? 'إنشاء رتبة إدارية جديدة'
          : 'Create New Administrative Role'
      }
      description={
        isAr
          ? 'تعريف مسمى الرتبة والوصف العام للمسؤوليات الإدارية'
          : 'Define role naming and general administrative responsibilities'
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

          <Button
            type="submit"
            form="role-form-modal"
            variant="primary"
            size="sm"
            isLoading={isSubmitting}
            className="px-5"
          >
            <Check className="h-4 w-4" />
            <span>
              {isEditing
                ? isAr
                  ? 'حفظ التعديلات'
                  : 'Save Changes'
                : isAr
                ? 'إنشاء الرتبة'
                : 'Create Role'}
            </span>
          </Button>
        </>
      }
    >
      <form id="role-form-modal" onSubmit={handleSubmit} className="space-y-5">
        {error && (
          <div className="p-3.5 rounded-lg bg-rose-50 dark:bg-rose-950/40 border border-rose-200 dark:border-rose-900/60 text-rose-700 dark:text-rose-300 text-xs flex items-center gap-2">
            <AlertCircle className="h-4 w-4 shrink-0" />
            <span>{error}</span>
          </div>
        )}

        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          {/* Role Name */}
          <div>
            <label className={formLabelClass}>
              {isAr ? 'اسم الرتبة الإدارية' : 'Role Name'} <span className="text-rose-500">*</span>
            </label>
            <input
              type="text"
              value={name}
              onChange={(e) => setName(e.target.value)}
              disabled={isSystem}
              placeholder="e.g. FinanceManager, SupportLead"
              className={`${formInputClass} ${
                isSystem ? 'opacity-60 cursor-not-allowed' : ''
              }`}
            />
            {isSystem ? (
              <span className="text-[11px] text-amber-600 dark:text-amber-400 block pt-1">
                {isAr
                  ? 'رتبة أساسية: مسمى الرتبة محمي بنظام التشغيل ولا يمكن تغييره'
                  : 'System default role: name is immutable'}
              </span>
            ) : (
              <span className="text-[11px] text-[var(--mf-text-muted)] block pt-1">
                {isAr
                  ? 'اختر اسماً بالإنجليزية مميزاً للرتبة بدون مسافات'
                  : 'Unique role identifier (e.g. OperationsLead)'}
              </span>
            )}
          </div>

          {/* Description */}
          <div>
            <label className={formLabelClass}>
              {isAr ? 'الوصف ومجال المسؤولية' : 'Description'}
            </label>
            <textarea
              rows={3}
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder={
                isAr
                  ? 'اكتب نبذة توضيحية عن طبيعة المهام والمسؤوليات المنوطة بحاملي هذه الرتبة...'
                  : 'Brief description of roles, duties, and operational scope...'
              }
              className={`${formTextareaClass} resize-none`}
            />
          </div>
        </div>

        {/* Dedicated Claims Notice */}
        <div className="p-4 rounded-lg bg-blue-50/60 dark:bg-blue-950/30 border border-blue-200/70 dark:border-blue-900/50 flex items-start gap-3">
          <ShieldCheck className="h-5 w-5 text-[var(--mf-accent)] shrink-0 mt-0.5" />
          <div className="text-xs">
            <p className="font-bold text-blue-950 dark:text-blue-200">
              {isAr ? 'إدارة مصفوفة الصلاحيات كإجراء منفصل' : 'Granular Claims Managed Separately'}
            </p>
            <p className="text-blue-700 dark:text-blue-400 text-[11px] mt-0.5 leading-relaxed">
              {isAr
                ? 'تم فصل الصلاحيات والـ Claims في إجراء مخصص ومستقل؛ يمكنك تحديد وتخصيص الصلاحيات الـ 23 في أي وقت عبر زر "إدارة الصلاحيات" في جدول أو كروت الرتب.'
                : 'Permissions and claims are configured independently via the dedicated "Manage Permissions" action in the table or cards.'}
            </p>
          </div>
        </div>
      </form>
    </ModalShell>
  );
};
