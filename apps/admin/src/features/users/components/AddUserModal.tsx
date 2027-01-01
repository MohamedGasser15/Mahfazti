import React, { useState } from 'react';
import {
  UserPlus,
  Mail,
  User,
  Shield,
  Coins,
  CheckCircle2,
  AlertCircle,
  Sparkles,
} from 'lucide-react';
import { toast } from 'sonner';
import { useLocale } from '../../../core/context/LocaleContext';
import { Badge } from '../../../core/components/ui/Badge';
import { Button } from '../../../core/components/ui/Button';
import { ModalShell } from '../../../core/components/ui/ModalShell';
import { formInputClass, formLabelClass, formSelectClass } from '../../../core/components/ui/formClasses';
import { SUPPORTED_CURRENCIES } from '../../../core/constants/currencies';
import type { CreateUserData } from '../services/usersService';

interface AddUserModalProps {
  isOpen: boolean;
  onClose: () => void;
  onAddUser: (data: CreateUserData) => Promise<void>;
}

export const AddUserModal: React.FC<AddUserModalProps> = ({
  isOpen,
  onClose,
  onAddUser,
}) => {
  const { t, isAr } = useLocale();

  const [fullName, setFullName] = useState('');
  const [email, setEmail] = useState('');
  const [role, setRole] = useState<'SuperAdmin' | 'Admin' | 'User'>('User');
  const [currency, setCurrency] = useState('EGP');
  const [emailConfirmed, setEmailConfirmed] = useState(true);
  const [emailError, setEmailError] = useState<string | null>(null);
  const [isSubmitting, setIsSubmitting] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    setEmailError(null);

    if (!fullName.trim()) {
      toast.error(t.users.addModal.nameRequired);
      return;
    }
    if (!email.trim() || !email.includes('@')) {
      setEmailError(t.users.addModal.emailInvalid);
      toast.error(t.users.addModal.emailInvalid);
      return;
    }

    setIsSubmitting(true);
    try {
      await onAddUser({
        fullName: fullName.trim(),
        email: email.trim().toLowerCase(),
        role,
        currency,
        emailConfirmed,
      });
      toast.success(t.users.addModal.successToast);
      setFullName('');
      setEmail('');
      setRole('User');
      setCurrency('EGP');
      setEmailConfirmed(true);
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
        const errorText = t.users.addModal.emailDuplicate;
        setEmailError(errorText);
        toast.error(errorText);
      } else {
        toast.error(msg || t.users.addModal.errorToast);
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
      title={t.users.addModal.title}
      description={t.users.addModal.subtitle}
      footer={
        <>
          <Button type="button" variant="outline" size="sm" onClick={onClose} disabled={isSubmitting}>
            {t.users.addModal.cancelBtn}
          </Button>
          <Button type="submit" form="add-user-form" variant="primary" size="sm" isLoading={isSubmitting}>
            <UserPlus className="h-4 w-4" />
            <span>{isSubmitting ? t.users.addModal.submittingBtn : t.users.addModal.submitBtn}</span>
          </Button>
        </>
      }
    >
      <form id="add-user-form" onSubmit={handleSubmit} className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div className="space-y-4">
          <div>
            <label className={`${formLabelClass} flex items-center gap-1.5`}>
              <User className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
              {t.users.addModal.fullNameLabel}
            </label>
            <input
              type="text"
              required
              placeholder={t.users.addModal.fullNamePlaceholder}
              value={fullName}
              onChange={(e) => setFullName(e.target.value)}
              className={formInputClass}
            />
          </div>

          <div>
            <label className={`${formLabelClass} flex items-center gap-1.5`}>
              <Mail className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
              {t.users.addModal.emailLabel}
            </label>
            <input
              type="email"
              required
              placeholder={t.users.addModal.emailPlaceholder}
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
              {t.users.addModal.currencyLabel}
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
                {t.users.addModal.verifiedLabel}
              </span>
              <span className="text-xs text-[var(--mf-text-secondary)] block">
                {t.users.addModal.verifiedDesc}
              </span>
            </div>
          </label>
        </div>

        <div className="space-y-4">
          <div>
            <label className={`${formLabelClass} flex items-center gap-1.5`}>
              <Shield className="h-3.5 w-3.5 text-[var(--mf-text-muted)]" />
              {t.users.addModal.roleLabel}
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
              {t.users.addModal.livePreview}
            </span>
            <div className="p-4 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] space-y-3">
              <div className="flex items-center gap-3">
                <div className="flex h-11 w-11 shrink-0 items-center justify-center rounded-lg bg-[var(--mf-btn-primary-bg)] text-[var(--mf-btn-primary-fg)] font-bold text-sm">
                  {fullName.trim() ? fullName.trim().charAt(0).toUpperCase() : '?'}
                </div>
                <div className="min-w-0 flex-1">
                  <div className="flex items-center gap-1.5">
                    <p className="text-sm font-semibold text-[var(--mf-text-primary)] truncate">
                      {fullName.trim() || t.users.addModal.defaultFullName}
                    </p>
                    <Badge
                      variant={role === 'SuperAdmin' ? 'purple' : role === 'Admin' ? 'info' : 'default'}
                      className="text-[10px] py-0 px-1.5 font-semibold"
                    >
                      {role}
                    </Badge>
                  </div>
                  <p className="text-xs text-[var(--mf-text-secondary)] font-mono truncate">
                    {email.trim() || 'email@example.com'}
                  </p>
                </div>
              </div>

              <div className="pt-2 border-t border-[var(--mf-border)] flex items-center justify-between text-xs text-[var(--mf-text-secondary)]">
                <span>
                  {t.users.addModal.currencyPreviewLabel}{' '}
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
