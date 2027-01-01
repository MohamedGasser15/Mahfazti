import React, { useState } from 'react';
import {
  Mail,
  User,
  Shield,
  Coins,
  CheckCircle2,
  AlertCircle,
  Sparkles,
  Save,
} from 'lucide-react';
import { toast } from 'sonner';
import { useLocale } from '../../../core/context/LocaleContext';
import { Badge } from '../../../core/components/ui/Badge';
import { Button } from '../../../core/components/ui/Button';
import { ModalShell } from '../../../core/components/ui/ModalShell';
import { formInputClass, formLabelClass, formSelectClass } from '../../../core/components/ui/formClasses';
import { SUPPORTED_CURRENCIES } from '../../../core/constants/currencies';
import type { UserItem } from '../types';
import type { UpdateUserData } from '../services/usersService';

interface EditUserModalProps {
  user: UserItem | null;
  isOpen: boolean;
  onClose: () => void;
  onUpdateUser: (userId: string, data: UpdateUserData) => Promise<void>;
}

interface EditUserDialogProps {
  user: UserItem;
  isOpen: boolean;
  onClose: () => void;
  onUpdateUser: (userId: string, data: UpdateUserData) => Promise<void>;
}

const EditUserDialog: React.FC<EditUserDialogProps> = ({
  user,
  isOpen,
  onClose,
  onUpdateUser,
}) => {
  const { t, isAr } = useLocale();

  const [fullName, setFullName] = useState(user.fullName);
  const [email, setEmail] = useState(user.email);
  const [role, setRole] = useState<'SuperAdmin' | 'Admin' | 'User'>(
    (user.role as 'SuperAdmin' | 'Admin' | 'User') || 'User'
  );
  const [currency, setCurrency] = useState(user.currency || 'EGP');
  const [emailConfirmed, setEmailConfirmed] = useState(user.emailConfirmed);
  const [emailError, setEmailError] = useState<string | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setEmailError(null);

    if (!fullName.trim()) {
      toast.error(t.users.editModal.nameRequired);
      return;
    }
    if (!email.trim() || !email.includes('@')) {
      setEmailError(t.users.editModal.emailInvalid);
      toast.error(t.users.editModal.emailInvalid);
      return;
    }

    setIsSubmitting(true);
    try {
      await onUpdateUser(user.id, {
        fullName: fullName.trim(),
        email: email.trim().toLowerCase(),
        role,
        currency,
        emailConfirmed,
      });
      toast.success(t.users.editModal.successToast);
      setEmailError(null);
      onClose();
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : String(err);
      const isDuplicate =
        msg.includes('already exists') ||
        msg.includes('مسجل بالفعل') ||
        msg.includes('Duplicate') ||
        msg.includes('already taken') ||
        msg.includes('مستخدم آخر');

      if (isDuplicate) {
        const errorText = t.users.editModal.emailDuplicate;
        setEmailError(errorText);
        toast.error(errorText);
      } else {
        toast.error(msg || t.users.editModal.errorToast);
      }
    } finally {
      setIsSubmitting(false);
    }
  };

  return (
    <ModalShell
      isOpen={isOpen}
      onClose={onClose}
      maxWidthClass="max-w-3xl"
      closeLabel={isAr ? 'إغلاق' : 'Close'}
      title={`${t.users.editModal.title} #${user.id}`}
      description={t.users.editModal.subtitle}
      footer={
        <>
          <Button type="button" variant="outline" size="sm" onClick={onClose} disabled={isSubmitting}>
            {t.users.editModal.cancelBtn}
          </Button>
          <Button type="submit" form="edit-user-form" variant="primary" size="sm" isLoading={isSubmitting}>
            <Save className="h-4 w-4" />
            <span>{isSubmitting ? t.users.editModal.submittingBtn : t.users.editModal.submitBtn}</span>
          </Button>
        </>
      }
    >
      <form id="edit-user-form" onSubmit={handleSubmit} className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div className="space-y-4">
          <div>
            <label className={`${formLabelClass} flex items-center gap-1.5`}>
              <User className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
              {t.users.editModal.fullNameLabel}
            </label>
            <input
              type="text"
              required
              placeholder={t.users.editModal.fullNamePlaceholder}
              value={fullName}
              onChange={(e) => setFullName(e.target.value)}
              className={formInputClass}
            />
          </div>

          <div>
            <label className={`${formLabelClass} flex items-center gap-1.5`}>
              <Mail className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
              {t.users.editModal.emailLabel}
            </label>
            <input
              type="email"
              required
              placeholder="name@example.com"
              value={email}
              onChange={(e) => {
                setEmail(e.target.value);
                if (emailError) setEmailError(null);
              }}
              className={`${formInputClass} font-mono ${
                emailError ? '!border-rose-500 !bg-rose-50/40 dark:!bg-rose-950/20' : ''
              }`}
            />
            {emailError && (
              <p className="mt-1 text-xs font-semibold text-[var(--mf-danger-text)] flex items-center gap-1">
                <AlertCircle className="h-3.5 w-3.5 shrink-0" />
                <span>{emailError}</span>
              </p>
            )}
          </div>

          <div>
            <label className={`${formLabelClass} flex items-center gap-1.5`}>
              <Coins className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
              {t.users.editModal.currencyLabel}
            </label>
            <select
              value={currency}
              onChange={(e) => setCurrency(e.target.value)}
              className={formSelectClass}
            >
              {SUPPORTED_CURRENCIES.map((cur) => (
                <option key={cur} value={cur}>
                  {cur}
                </option>
              ))}
            </select>
          </div>

          <label className="flex items-center gap-2.5 p-3 rounded-lg bg-[var(--mf-input)] border border-[var(--mf-border)] cursor-pointer">
            <input
              type="checkbox"
              checked={emailConfirmed}
              onChange={(e) => setEmailConfirmed(e.target.checked)}
              className="h-4 w-4 rounded accent-[var(--mf-accent)] cursor-pointer"
            />
            <div>
              <span className="text-sm font-semibold text-[var(--mf-text-primary)] block">
                {t.users.editModal.verifiedLabel}
              </span>
              <span className="text-xs text-[var(--mf-text-secondary)] block">
                {t.users.editModal.verifiedDesc}
              </span>
            </div>
          </label>
        </div>

        <div className="space-y-4">
          <div>
            <label className={`${formLabelClass} flex items-center gap-1.5`}>
              <Shield className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
              {t.users.editModal.roleLabel}
            </label>
            <div className="grid grid-cols-3 gap-2">
              {(['User', 'Admin', 'SuperAdmin'] as const).map((r) => (
                <button
                  key={r}
                  type="button"
                  onClick={() => setRole(r)}
                  className={`p-2.5 rounded-lg border text-center transition-colors flex flex-col items-center gap-1 cursor-pointer ${
                    role === r
                      ? 'border-transparent bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] font-semibold'
                      : 'border-[var(--mf-border)] bg-[var(--mf-input)] text-[var(--mf-text-secondary)] hover:bg-[var(--mf-hover)]'
                  }`}
                >
                  <Shield className="h-3.5 w-3.5" />
                  <span className="text-xs">{r}</span>
                </button>
              ))}
            </div>
          </div>

          <div>
            <span className={`${formLabelClass} flex items-center gap-1.5`}>
              <Sparkles className="h-3.5 w-3.5 text-amber-500" />
              {t.users.editModal.livePreview}
            </span>
            <div className="p-4 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] space-y-3">
              <div className="flex items-center gap-3">
                <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-lg bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] font-bold text-sm">
                  {fullName.trim() ? fullName.trim().charAt(0).toUpperCase() : '?'}
                </div>
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-1.5">
                    <p className="text-sm font-semibold text-[var(--mf-text-primary)] truncate">
                      {fullName.trim() || user.fullName}
                    </p>
                    <Badge
                      variant={role === 'SuperAdmin' ? 'purple' : role === 'Admin' ? 'info' : 'default'}
                      className="text-[10px] py-0 px-1.5 font-semibold"
                    >
                      {role}
                    </Badge>
                  </div>
                  <p className="text-xs text-[var(--mf-text-secondary)] font-mono truncate">
                    {email.trim() || user.email}
                  </p>
                </div>
              </div>

              <div className="pt-2 border-t border-[var(--mf-border)] flex items-center justify-between text-xs text-[var(--mf-text-secondary)]">
                <span>
                  {t.users.editModal.currencyPreviewLabel}{' '}
                  <strong className="text-[var(--mf-text-primary)]">{currency}</strong>
                </span>
                <span className="inline-flex items-center gap-1 text-[var(--mf-success-text)] font-semibold">
                  <CheckCircle2 className="h-3.5 w-3.5" />
                  {emailConfirmed ? t.users.table.verified : t.users.table.unverified}
                </span>
              </div>
            </div>
          </div>
        </div>
      </form>
    </ModalShell>
  );
};

export const EditUserModal: React.FC<EditUserModalProps> = ({
  user,
  isOpen,
  onClose,
  onUpdateUser,
}) => {
  if (!isOpen || !user) return null;
  return (
    <EditUserDialog
      key={user.id}
      user={user}
      isOpen={isOpen}
      onClose={onClose}
      onUpdateUser={onUpdateUser}
    />
  );
};
