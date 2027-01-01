import React, { useState } from 'react';
import type { CreatePromoCodePayload } from '../types';
import { useLocale } from '../../../core/context/LocaleContext';
import { sanitizeEnglishInput, handleEnglishOnlyKeyDown } from '../../../core/utils/sanitizers';
import { ModalShell } from '../../../core/components/ui/ModalShell';
import { Button } from '../../../core/components/ui/Button';
import { formInputClass, formLabelClass } from '../../../core/components/ui/formClasses';

interface PromoCodeModalProps {
  isOpen: boolean;
  onClose: () => void;
  onSubmit: (payload: CreatePromoCodePayload) => Promise<void>;
  isLoading?: boolean;
}

export const PromoCodeModal: React.FC<PromoCodeModalProps> = ({
  isOpen,
  onClose,
  onSubmit,
  isLoading = false,
}) => {
  const { isAr } = useLocale();
  const [code, setCode] = useState('');
  const [discountPercentage, setDiscountPercentage] = useState<number>(25);
  const [maxUses, setMaxUses] = useState<number>(100);
  const [expiresAt, setExpiresAt] = useState<string>('');
  const [isActive, setIsActive] = useState<boolean>(true);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    await onSubmit({
      code: code.trim().toUpperCase(),
      discountPercentage: Number(discountPercentage),
      maxUses: Number(maxUses),
      expiresAt: expiresAt ? new Date(expiresAt).toISOString() : undefined,
      isActive,
    });
    onClose();
  };

  return (
    <ModalShell
      isOpen={isOpen}
      onClose={onClose}
      maxWidthClass="max-w-lg"
      closeLabel={isAr ? 'إغلاق' : 'Close'}
      title={isAr ? 'إنشاء كود خصم جديد' : 'Create Promo Code'}
      description={isAr ? 'قسيمة خصم مئوية على الاشتراكات' : 'Discount voucher for subscriptions'}
      footer={
        <>
          <Button type="button" variant="outline" size="sm" onClick={onClose}>
            {isAr ? 'إلغاء' : 'Cancel'}
          </Button>
          <Button
            type="submit"
            form="promo-code-form"
            variant="primary"
            size="sm"
            isLoading={isLoading}
            disabled={isLoading}
          >
            {isLoading
              ? isAr
                ? 'جاري الإنشاء...'
                : 'Creating...'
              : isAr
              ? 'إنشاء كود الخصم'
              : 'Create Promo Code'}
          </Button>
        </>
      }
    >
      <form id="promo-code-form" onSubmit={handleSubmit} className="space-y-4">
        <div>
          <label className={formLabelClass}>
            {isAr ? 'كود الخصم (Promo Code)' : 'Promo Code'} *
          </label>
          <input
            type="text"
            required
            value={code}
            onChange={(e) => setCode(sanitizeEnglishInput(e.target.value, false).toUpperCase())}
            onKeyDown={(e) => handleEnglishOnlyKeyDown(e, false)}
            placeholder="e.g. SUMMER50"
            className={`${formInputClass} font-mono uppercase tracking-wider`}
          />
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
          <div>
            <label className={formLabelClass}>
              {isAr ? 'نسبة الخصم (%)' : 'Discount (%)'} *
            </label>
            <input
              type="number"
              min="1"
              max="100"
              required
              value={discountPercentage}
              onChange={(e) => setDiscountPercentage(Number(e.target.value))}
              className={`${formInputClass} tabular-nums`}
            />
          </div>
          <div>
            <label className={formLabelClass}>
              {isAr ? 'أقصى عدد مرات استخدام' : 'Max Uses'} *
            </label>
            <input
              type="number"
              min="1"
              required
              value={maxUses}
              onChange={(e) => setMaxUses(Number(e.target.value))}
              className={`${formInputClass} tabular-nums`}
            />
          </div>
        </div>

        <div>
          <label className={formLabelClass}>
            {isAr ? 'تاريخ الانتهاء (اختياري)' : 'Expiry Date (Optional)'}
          </label>
          <input
            type="datetime-local"
            value={expiresAt}
            onChange={(e) => setExpiresAt(e.target.value)}
            className={formInputClass}
          />
        </div>

        <label className="flex items-center gap-2.5 p-3 rounded-lg bg-[var(--mf-surface-subtle)] border border-[var(--mf-border)] cursor-pointer">
          <input
            type="checkbox"
            checked={isActive}
            onChange={(e) => setIsActive(e.target.checked)}
            className="h-4 w-4 rounded accent-[var(--mf-accent)]"
          />
          <span className="text-sm font-medium text-[var(--mf-text-primary)]">
            {isAr ? 'تفعيل الكود فوراً' : 'Active immediately'}
          </span>
        </label>
      </form>
    </ModalShell>
  );
};
