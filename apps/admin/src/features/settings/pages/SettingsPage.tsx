import React, { useState } from 'react';
import { Save, Shield, Key, Check } from 'lucide-react';
import { useAuth } from '../../auth/context/AuthContext';
import { useLocale } from '../../../core/context/LocaleContext';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { Card } from '../../../core/components/ui/Card';
import { Button } from '../../../core/components/ui/Button';
import { formInputClass, formSelectClass, formLabelClass } from '../../../core/components/ui/formClasses';

export const SettingsPage: React.FC = () => {
  const { user } = useAuth();
  const { isAr } = useLocale();
  const [saved, setSaved] = useState(false);

  const handleSave = (e: React.FormEvent) => {
    e.preventDefault();
    setSaved(true);
    setTimeout(() => setSaved(false), 2500);
  };

  return (
    <div className="space-y-6 max-w-4xl">
      <PageHeader
        title={isAr ? 'الإعدادات العامة' : 'General Settings'}
        description={
          isAr
            ? 'ضبط سياسات الأمان ومعلومات الحساب وإعدادات الجلسات.'
            : 'Configure account identity, security policies, and session preferences.'
        }
      />

      <form onSubmit={handleSave} className="space-y-5">
        <Card className="p-0 overflow-hidden">
          <div className="flex items-center gap-3 border-b border-[var(--mf-border)] px-5 py-4">
            <Shield className="h-4 w-4 text-[var(--mf-text-secondary)] shrink-0" />
            <div>
              <h2 className="text-[18px] font-bold text-[var(--mf-text-primary)] leading-snug">
                {isAr ? 'ملف المدير' : 'Admin Profile'}
              </h2>
              <p className="text-[13px] text-[var(--mf-text-secondary)]">
                {isAr ? 'بيانات الحساب وصلاحيات الإدارة' : 'Account identity and administrator role'}
              </p>
            </div>
          </div>

          <div className="grid grid-cols-1 gap-4 p-5 sm:grid-cols-2">
            <div>
              <label className={formLabelClass}>{isAr ? 'الاسم الكامل' : 'Full Name'}</label>
              <input
                type="text"
                defaultValue={user?.fullName || 'Administrator'}
                className={formInputClass}
              />
            </div>
            <div>
              <label className={formLabelClass}>{isAr ? 'البريد الإلكتروني' : 'Email Address'}</label>
              <input
                type="email"
                disabled
                defaultValue={user?.email || 'admin@mahfazti.app'}
                className={`${formInputClass} opacity-60 cursor-not-allowed`}
              />
            </div>
          </div>
        </Card>

        <Card className="p-0 overflow-hidden">
          <div className="flex items-center gap-3 border-b border-[var(--mf-border)] px-5 py-4">
            <Key className="h-4 w-4 text-[var(--mf-text-secondary)] shrink-0" />
            <div>
              <h2 className="text-[18px] font-bold text-[var(--mf-text-primary)] leading-snug">
                {isAr ? 'الأمان والتوكنز' : 'Security & Tokens'}
              </h2>
              <p className="text-[13px] text-[var(--mf-text-secondary)]">
                {isAr
                  ? 'صلاحية JWT وسياسات التجديد ومدة الجلسة'
                  : 'JWT validity, refresh token policies, and session timeout'}
              </p>
            </div>
          </div>

          <div className="grid grid-cols-1 gap-4 p-5 sm:grid-cols-2">
            <div>
              <label className={formLabelClass}>
                {isAr ? 'مدة صلاحية Access Token' : 'Access Token Lifetime'}
              </label>
              <select className={formSelectClass}>
                <option value="60">{isAr ? '60 دقيقة (افتراضي)' : '60 Minutes (Default)'}</option>
                <option value="120">{isAr ? 'ساعتان' : '2 Hours'}</option>
                <option value="1440">{isAr ? '24 ساعة' : '24 Hours'}</option>
              </select>
            </div>
            <div>
              <label className={formLabelClass}>
                {isAr ? 'مدة صلاحية Refresh Token' : 'Refresh Token Lifetime'}
              </label>
              <select className={formSelectClass}>
                <option value="7">{isAr ? '7 أيام (افتراضي)' : '7 Days (Default)'}</option>
                <option value="30">{isAr ? '30 يومًا' : '30 Days'}</option>
                <option value="90">{isAr ? '90 يومًا' : '90 Days'}</option>
              </select>
            </div>
          </div>
        </Card>

        <div className="flex items-center justify-end gap-3">
          {saved && (
            <span className="inline-flex items-center gap-1.5 text-[13px] font-semibold text-[var(--mf-success-text)]">
              <Check className="h-4 w-4" />
              {isAr ? 'تم حفظ الإعدادات بنجاح' : 'Settings saved successfully'}
            </span>
          )}
          <Button type="submit" size="md">
            <Save className="h-4 w-4" />
            <span>{isAr ? 'حفظ التغييرات' : 'Save Changes'}</span>
          </Button>
        </div>
      </form>
    </div>
  );
};
