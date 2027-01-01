import React, { useState } from 'react';
import { Plus, RefreshCw, Trash2, CheckCircle2, XCircle, Tag } from 'lucide-react';
import { useSubscriptions } from '../hooks/useSubscriptions';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { Button } from '../../../core/components/ui/Button';
import { Card } from '../../../core/components/ui/Card';
import { formatDate } from '../../../core/utils/formatters';
import { PromoCodeModal } from '../components/PromoCodeModal';
import { DeleteConfirmModal } from '../../../core/components/ui/DeleteConfirmModal';
import { useLocale } from '../../../core/context/LocaleContext';
import type { PromoCode, CreatePromoCodePayload } from '../types';

export const PromoCodesPage: React.FC = () => {
  const { isAr, t } = useLocale();
  const i18n = t.subscriptions.promoCodes;

  const {
    promoCodes,
    isLoadingPromoCodes,
    createPromoCode,
    isCreatingPromoCode,
    togglePromoCode,
    isTogglingPromoCode,
    deletePromoCode,
    isDeletingPromoCode,
    refetchPromoCodes,
  } = useSubscriptions();

  const [isModalOpen, setIsModalOpen] = useState(false);
  const [isDeleteModalOpen, setIsDeleteModalOpen] = useState(false);
  const [promoToDelete, setPromoToDelete] = useState<PromoCode | null>(null);

  const handleCreateSubmit = async (payload: CreatePromoCodePayload) => {
    await createPromoCode(payload);
  };

  const handleOpenDelete = (promo: PromoCode) => {
    setPromoToDelete(promo);
    setIsDeleteModalOpen(true);
  };

  const handleConfirmDelete = async () => {
    if (promoToDelete) {
      await deletePromoCode(promoToDelete.id);
      setIsDeleteModalOpen(false);
      setPromoToDelete(null);
    }
  };

  return (
    <div className="space-y-5">
      <PageHeader
        title={i18n.pageTitle}
        description={i18n.pageSubtitle}
        actions={
          <>
            <Button variant="outline" size="md" onClick={() => refetchPromoCodes()}>
              <RefreshCw className={`h-4 w-4 ${isLoadingPromoCodes ? 'animate-spin' : ''}`} />
              <span>{i18n.refresh}</span>
            </Button>
            <Button variant="primary" size="md" onClick={() => setIsModalOpen(true)}>
              <Plus className="h-4 w-4" />
              <span>{i18n.newPromoCode}</span>
            </Button>
          </>
        }
      />

      {isLoadingPromoCodes ? (
        <Card className="p-12 text-center">
          <div className="mx-auto mb-3 h-5 w-5 animate-spin rounded-full border-2 border-[var(--mf-border)] border-t-[var(--mf-text-primary)]" />
          <p className="text-[13px] text-[var(--mf-text-secondary)]">{i18n.loading}</p>
        </Card>
      ) : promoCodes.length === 0 ? (
        <Card className="p-12 text-center space-y-3">
          <Tag className="h-6 w-6 mx-auto text-[var(--mf-text-muted)]" />
          <p className="text-sm font-semibold text-[var(--mf-text-primary)]">{i18n.emptyTitle}</p>
          <Button variant="primary" size="md" onClick={() => setIsModalOpen(true)}>
            <Plus className="h-4 w-4" />
            <span>{i18n.createFirst}</span>
          </Button>
        </Card>
      ) : (
        <div className="grid grid-cols-1 gap-4 md:grid-cols-2 lg:grid-cols-3">
          {promoCodes.map((promo) => {
            const usagePercent =
              promo.maxUses > 0 ? Math.round((promo.usedCount / promo.maxUses) * 100) : 0;

            return (
              <Card
                key={promo.id}
                className={`p-5 space-y-4 ${promo.isActive ? '' : 'opacity-70'}`}
              >
                <div className="flex items-start justify-between gap-3">
                  <div className="min-w-0">
                    <span className="font-mono text-lg font-bold tracking-wider text-[var(--mf-text-primary)]">
                      {promo.code}
                    </span>
                    <p className="mt-0.5 text-[13px] font-semibold text-[var(--mf-success-text)] tabular-nums">
                      {promo.discountPercentage}% {i18n.card.discountOff}
                    </p>
                  </div>

                  <button
                    type="button"
                    onClick={() => togglePromoCode(promo.id)}
                    disabled={isTogglingPromoCode}
                    title={i18n.card.toggleStatus}
                    className={`inline-flex items-center gap-1 rounded-md border px-2 py-1 text-xs font-semibold transition-colors cursor-pointer ${
                      promo.isActive
                        ? 'border-[#008233]/25 bg-[#00C853]/10 text-[var(--mf-success-text)] hover:bg-[#00C853]/20'
                        : 'border-[var(--mf-border)] bg-[var(--mf-surface-subtle)] text-[var(--mf-text-secondary)] hover:bg-[var(--mf-hover)]'
                    }`}
                  >
                    {promo.isActive ? (
                      <>
                        <CheckCircle2 className="h-3.5 w-3.5" />
                        <span>{i18n.card.active}</span>
                      </>
                    ) : (
                      <>
                        <XCircle className="h-3.5 w-3.5" />
                        <span>{i18n.card.disabled}</span>
                      </>
                    )}
                  </button>
                </div>

                <div className="space-y-1.5">
                  <div className="flex items-center justify-between text-[13px]">
                    <span className="text-[var(--mf-text-secondary)]">{i18n.card.redemptions}</span>
                    <span className="font-sans font-semibold text-[var(--mf-text-primary)] tabular-nums">
                      {promo.usedCount} / {promo.maxUses} ({usagePercent}%)
                    </span>
                  </div>
                  <div className="h-2.5 w-full rounded bg-[var(--mf-surface-subtle)] overflow-hidden">
                    <div
                      className="h-full rounded bg-[#2962FF] transition-all duration-300"
                      style={{ width: `${Math.min(100, usagePercent)}%` }}
                    />
                  </div>
                </div>

                <div className="flex items-center justify-between border-t border-[var(--mf-border)] pt-3 text-[13px]">
                  <span className="text-[var(--mf-text-secondary)] truncate">
                    {promo.expiresAt
                      ? `${i18n.card.expires} ${formatDate(promo.expiresAt)}`
                      : i18n.card.neverExpires}
                  </span>

                  <button
                    type="button"
                    onClick={() => handleOpenDelete(promo)}
                    title={i18n.card.delete}
                    className="inline-flex items-center gap-1 rounded-lg px-2 py-1 text-xs font-semibold text-[var(--mf-danger-text)] hover:bg-[#D32F2F]/10 transition-colors cursor-pointer shrink-0"
                  >
                    <Trash2 className="h-3.5 w-3.5" />
                    <span>{i18n.card.delete}</span>
                  </button>
                </div>
              </Card>
            );
          })}
        </div>
      )}

      <PromoCodeModal
        isOpen={isModalOpen}
        onClose={() => setIsModalOpen(false)}
        onSubmit={handleCreateSubmit}
        isLoading={isCreatingPromoCode}
      />

      <DeleteConfirmModal
        isOpen={isDeleteModalOpen}
        onClose={() => {
          setIsDeleteModalOpen(false);
          setPromoToDelete(null);
        }}
        onConfirm={handleConfirmDelete}
        title={isAr ? 'حذف كود الخصم' : 'Delete Promo Code'}
        description={
          isAr
            ? 'هل أنت متأكد من رغبتك في حذف هذا الكود الترويجي؟ لن يتمكن المستخدمون من استخدامه بعد الحذف.'
            : 'Are you sure you want to delete this promotional voucher? Users will no longer be able to redeem it.'
        }
        itemName={promoToDelete?.code}
        itemBadge={promoToDelete ? `${promoToDelete.discountPercentage}% OFF` : undefined}
        impactWarnings={[
          isAr
            ? 'سيتم تعطيل الكود فوراً ومنع أي عمليات دفع مستقبلية باستخدامه.'
            : 'The code will be immediately deactivated and blocked from future checkouts.',
          isAr
            ? 'الاشتراكات السابقة التي استخدمت هذا الكود لن تتأثر.'
            : 'Previous subscriptions that already redeemed this voucher will not be affected.',
        ]}
        confirmText={isAr ? 'نعم، احذف الكود' : 'Yes, Delete Code'}
        cancelText={i18n.modal.cancel}
        isDeleting={isDeletingPromoCode}
      />
    </div>
  );
};
