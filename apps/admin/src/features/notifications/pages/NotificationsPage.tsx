import React, { useState } from 'react';
import { Send, Bell, Users, CheckCircle2, Smartphone } from 'lucide-react';
import { useNotifications } from '../hooks/useNotifications';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { Card } from '../../../core/components/ui/Card';
import { Button } from '../../../core/components/ui/Button';
import { Badge } from '../../../core/components/ui/Badge';
import {
  formInputClass,
  formSelectClass,
  formTextareaClass,
  formLabelClass,
} from '../../../core/components/ui/formClasses';
import { formatDate } from '../../../core/utils/formatters';
import { useLocale } from '../../../core/context/LocaleContext';
import type { NotificationBroadcast } from '../types';

export const NotificationsPage: React.FC = () => {
  const { isAr } = useLocale();
  const { broadcasts, sendBroadcast, isLoading } = useNotifications();
  const [title, setTitle] = useState('');
  const [message, setMessage] = useState('');
  const [audience, setAudience] = useState<NotificationBroadcast['targetAudience']>('All Users');
  const [isSending, setIsSending] = useState(false);
  const [sentSuccess, setSentSuccess] = useState(false);

  const handleSubmit = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!title || !message) return;
    setIsSending(true);
    await sendBroadcast(title, message, audience);
    setIsSending(false);
    setTitle('');
    setMessage('');
    setSentSuccess(true);
    setTimeout(() => setSentSuccess(false), 3000);
  };

  return (
    <div className="space-y-5">
      <PageHeader
        title={isAr ? 'إشعارات الدفع والبث' : 'Push Notifications'}
        description={
          isAr
            ? 'إرسال الإعلانات والتنبيهات مباشرة إلى هواتف المستخدمين.'
            : 'Send announcements, offers, and reminders directly to user devices.'
        }
      />

      <div className="grid grid-cols-1 gap-5 lg:grid-cols-3">
        <Card className="lg:col-span-1 p-5 space-y-4 h-fit">
          <div className="flex items-center gap-2.5 border-b border-[var(--mf-border)] pb-3">
            <Send className="h-4 w-4 text-[var(--mf-text-secondary)]" />
            <h2 className="text-[16px] font-bold text-[var(--mf-text-primary)]">
              {isAr ? 'إرسال إشعار جديد' : 'Compose Broadcast'}
            </h2>
          </div>

          <form onSubmit={handleSubmit} className="space-y-4">
            <div>
              <label className={formLabelClass}>{isAr ? 'الجمهور المستهدف' : 'Target Audience'}</label>
              <select
                value={audience}
                onChange={(e) => setAudience(e.target.value as NotificationBroadcast['targetAudience'])}
                className={formSelectClass}
              >
                <option value="All Users">{isAr ? 'كل المستخدمين (1,420)' : 'All Users (1,420)'}</option>
                <option value="Free Users">{isAr ? 'المجانيون فقط (1,072)' : 'Free Users Only (1,072)'}</option>
                <option value="Pro Subscribers">{isAr ? 'مشتركو Pro (348)' : 'Pro Subscribers (348)'}</option>
                <option value="Inactive Users">{isAr ? 'المستخدمون الخاملون' : 'Inactive Users'}</option>
              </select>
            </div>

            <div>
              <label className={formLabelClass}>{isAr ? 'عنوان الإشعار' : 'Notification Title'}</label>
              <input
                type="text"
                required
                value={title}
                onChange={(e) => setTitle(e.target.value)}
                placeholder={isAr ? 'مثال: عرض نهاية الأسبوع على باقة Pro' : 'e.g. Weekend Pro Plan Offer'}
                className={formInputClass}
              />
            </div>

            <div>
              <label className={formLabelClass}>{isAr ? 'نص الرسالة' : 'Message Body'}</label>
              <textarea
                rows={3}
                required
                value={message}
                onChange={(e) => setMessage(e.target.value)}
                placeholder={isAr ? 'اكتب نص الإشعار...' : 'Write your broadcast message...'}
                className={formTextareaClass}
              />
            </div>

            <div className="rounded-lg border border-[var(--mf-border)] bg-[var(--mf-surface-subtle)] p-3.5 space-y-2">
              <div className="flex items-center gap-1.5 text-[11px] font-semibold text-[var(--mf-text-secondary)] uppercase tracking-wider">
                <Smartphone className="h-3.5 w-3.5" />
                <span>{isAr ? 'معاينة الإشعار' : 'Lockscreen Preview'}</span>
              </div>
              <div className="rounded-lg border border-[var(--mf-border)] bg-[var(--mf-surface)] p-3">
                <div className="flex items-center gap-1.5 text-[11px] font-semibold text-[var(--mf-accent)] mb-0.5">
                  <Bell className="h-3 w-3" />
                  <span>{isAr ? 'محفظتي • الآن' : 'Mahfazti • now'}</span>
                </div>
                <p className="text-[13px] font-bold text-[var(--mf-text-primary)] truncate">
                  {title || (isAr ? 'عنوان الإشعار يظهر هنا' : 'Notification title preview')}
                </p>
                <p className="text-xs text-[var(--mf-text-secondary)] line-clamp-2">
                  {message || (isAr ? 'نص الرسالة يظهر هنا...' : 'Message preview appears here...')}
                </p>
              </div>
            </div>

            {sentSuccess && (
              <div className="flex items-center gap-1.5 text-[13px] font-semibold text-[var(--mf-success-text)]">
                <CheckCircle2 className="h-4 w-4" />
                <span>{isAr ? 'تم إرسال الإشعار بنجاح' : 'Broadcast sent successfully'}</span>
              </div>
            )}

            <Button type="submit" isLoading={isSending} className="w-full">
              <Send className="h-4 w-4" />
              <span>{isAr ? 'إرسال الإشعار الآن' : 'Send Broadcast'}</span>
            </Button>
          </form>
        </Card>

        <Card className="lg:col-span-2 p-0 overflow-hidden h-fit">
          <div className="border-b border-[var(--mf-border)] px-5 py-4">
            <h2 className="text-[18px] font-bold text-[var(--mf-text-primary)] leading-snug">
              {isAr ? 'سجل الإشعارات المرسلة' : 'Recent Broadcasts'}
            </h2>
          </div>

          {isLoading ? (
            <div className="p-8 text-center text-[13px] text-[var(--mf-text-muted)]">
              {isAr ? 'جاري التحميل...' : 'Loading broadcasts...'}
            </div>
          ) : (
            <div className="divide-y divide-[var(--mf-border)]">
              {broadcasts.map((b) => (
                <div key={b.id} className="p-5 hover:bg-[var(--mf-hover)] transition-colors space-y-2">
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <h3 className="text-sm font-bold text-[var(--mf-text-primary)]">{b.title}</h3>
                      <p className="mt-0.5 text-[13px] text-[var(--mf-text-secondary)]">{b.message}</p>
                    </div>
                    <Badge variant="success">{isAr ? 'تم الإرسال' : 'Sent'}</Badge>
                  </div>

                  <div className="flex flex-wrap items-center gap-4 text-xs text-[var(--mf-text-secondary)] pt-1 tabular-nums">
                    <span className="inline-flex items-center gap-1.5 font-medium">
                      <Users className="h-3.5 w-3.5" />
                      {b.targetAudience} ({b.deliveredCount})
                    </span>
                    <span className="font-semibold text-[var(--mf-success-text)]">
                      {b.openRatePercentage}% {isAr ? 'نسبة الفتح' : 'Open Rate'}
                    </span>
                    <span className="text-[var(--mf-text-muted)]">{formatDate(b.sentAt)}</span>
                  </div>
                </div>
              ))}
            </div>
          )}
        </Card>
      </div>
    </div>
  );
};
