import React, { useCallback, useEffect, useState } from 'react';
import {
  Activity,
  BarChart3,
  Bot,
  CheckCircle2,
  Cloud,
  Cpu,
  Edit2,
  Gauge,
  KeyRound,
  Power,
  RefreshCw,
  RotateCcw,
  Route as RouteIcon,
  ShieldCheck,
  Trash2,
  TrendingDown,
  X,
  Zap,
} from 'lucide-react';
import { toast } from 'sonner';
import { apiClient } from '../../../api/client';
import { useLocale } from '../../../core/context/LocaleContext';
import { Badge } from '../../../core/components/ui/Badge';
import { Button } from '../../../core/components/ui/Button';
import { Card } from '../../../core/components/ui/Card';
import { PageHeader } from '../../../core/components/ui/PageHeader';
import { tableClasses } from '../../../core/components/ui/tableClasses';
import type { PricingPlan } from '../../subscriptions/types';

type Credential = {
  id: number;
  name: string;
  projectId: string;
  isEnabled: boolean;
  isPaidVerified: boolean;
  createdAt?: string;
};

type Model = {
  id: number;
  providerModelId: string;
  isEnabled: boolean;
  supportsJson: boolean;
  inputUsdPerMillion: number;
  outputUsdPerMillion: number;
};

type ProviderModel = {
  id: string;
  displayName: string;
  inputTokenLimit: number;
  outputTokenLimit: number;
  suggestedInputUsdPerMillion?: number | null;
  suggestedOutputUsdPerMillion?: number | null;
  suggestedSupportsJson?: boolean | null;
};

type RouteConfig = {
  id?: number;
  feature: string;
  planId: string;
  role: string;
  priority: number;
  credentialId: number;
  modelId: number;
  isEnabled: boolean;
  userDailyLimit: number;
  userMonthlyLimit: number;
  globalDailyLimit: number;
  globalDailyBudgetUsd: number;
  rpm: number;
  rpd: number;
  tpm: number;
  maxOutputTokens: number;
};

type CloudflareConfig = {
  enabled: boolean;
  accountId: string;
  hasApiToken: boolean;
  chatModel: string;
  maxTokens: number;
  usingEnvFallback: boolean;
};

type Config = {
  cloudEnabled: boolean;
  cloudflare?: CloudflareConfig;
  credentials: Credential[];
  models: Model[];
  routes: RouteConfig[];
};

type RequestMetric = {
  feature: string;
  planId: string;
  source: string;
  status: string;
  count: number;
};

type AttemptMetric = {
  modelId: string;
  projectId: string;
  credentialId: number;
  status: string;
  fallbackReason: string;
  count: number;
  inputTokens: number;
  outputTokens: number;
  estimatedCostUsd: number;
  averageLatencyMs: number;
};

type Summary = {
  totalVoiceRequests: number;
  localParserCompletionRate: number;
  semanticRequests?: number;
  cloudflareCompletionRate?: number;
  historyMatchingAcceptanceRate: number;
  cloudFallbackRate: number;
  userCorrectionRate: number;
  estimatedAiRequestsAvoided: number;
  estimatedTokensSaved: number;
  estimatedCostSavedUsd: number;
  savingsBaselineAttempts: number;
};

type Analytics = {
  requests: RequestMetric[];
  attempts: AttemptMetric[];
  summary?: Summary;
};

type TabKey = 'overview' | 'credentials' | 'models' | 'routes';

const emptyCredential = () => ({
  id: undefined as number | undefined,
  name: '',
  projectId: '',
  apiKey: '',
  isPaidVerified: false,
});

const emptyModel = () => ({
  id: undefined as number | undefined,
  providerModelId: '',
  inputUsdPerMillion: 0,
  outputUsdPerMillion: 0,
  supportsJson: true,
  isEnabled: true,
});

const emptyRoute = (): RouteConfig => ({
  feature: 'voice',
  planId: 'plan-free',
  role: 'primary',
  priority: 0,
  credentialId: 0,
  modelId: 0,
  isEnabled: true,
  userDailyLimit: 5,
  userMonthlyLimit: 15,
  globalDailyLimit: 1000,
  globalDailyBudgetUsd: 1,
  rpm: 5,
  rpd: 50,
  tpm: 10000,
  maxOutputTokens: 256,
});

const fieldClass =
  'w-full rounded-lg border border-[var(--mf-border)] bg-white dark:bg-[#0D0D10] px-3 py-2 text-sm text-[var(--mf-text-primary)] placeholder:text-zinc-400 dark:placeholder:text-zinc-600 focus:border-zinc-400 dark:focus:border-zinc-600 focus:outline-none transition-colors';

const labelClass =
  'block text-[11px] font-medium text-[var(--mf-text-secondary)] mb-1.5';

export const AiGatewayPage: React.FC = () => {
  const { isAr } = useLocale();
  const [activeTab, setActiveTab] = useState<TabKey>('overview');
  const [config, setConfig] = useState<Config>({
    cloudEnabled: false,
    credentials: [],
    models: [],
    routes: [],
  });
  const [analytics, setAnalytics] = useState<Analytics>({
    requests: [],
    attempts: [],
  });
  const [isLoading, setIsLoading] = useState(true);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState('');

  const [credential, setCredential] = useState(emptyCredential);
  const [model, setModel] = useState(emptyModel);
  const [route, setRoute] = useState<RouteConfig>(emptyRoute);
  const [cloudflareForm, setCloudflareForm] = useState({
    enabled: false,
    accountId: '',
    apiToken: '',
    chatModel: '@cf/meta/llama-3.1-8b-instruct-fp8-fast',
    maxTokens: 40,
  });
  const [plans, setPlans] = useState<PricingPlan[]>([]);
  const [showAdvancedRoute, setShowAdvancedRoute] = useState(false);
  const [fetchCredentialId, setFetchCredentialId] = useState<number>(0);
  const [providerModels, setProviderModels] = useState<ProviderModel[]>([]);
  const [fetchingModels, setFetchingModels] = useState(false);

  const fetchGoogleModels = async (credId: number) => {
    if (!credId) return;
    setFetchingModels(true);
    setError('');
    try {
      const res = await apiClient.get<ProviderModel[]>(
        `/admin/ai-gateway/credentials/${credId}/provider-models`
      );
      setProviderModels(res.data);
      if (res.data.length === 0) {
        toast.info(isAr ? 'لم يتم العثور على موديلات متاحة.' : 'No compatible models returned.');
      } else {
        toast.success(
          isAr
            ? `تم جلب ${res.data.length} موديل من Google`
            : `Fetched ${res.data.length} models from Google`
        );
      }
    } catch {
      const msg = isAr
        ? 'تعذر جلب الموديلات من Google. تأكد من صلاحية المفتاح وأنه مفعل.'
        : 'Could not fetch models from Google. Check that the credential is valid and enabled.';
      setError(msg);
      toast.error(msg);
    } finally {
      setFetchingModels(false);
    }
  };

  const load = useCallback(async () => {
    setIsLoading(true);
    try {
      const [c, a, p] = await Promise.all([
        apiClient.get<Config>('/admin/ai-gateway/config'),
        apiClient.get<Analytics>('/admin/ai-gateway/analytics'),
        apiClient.get<{ data?: PricingPlan[] }>('/plans').catch(() => ({ data: { data: [] } })),
      ]);
      setConfig(c.data);
      if (c.data.cloudflare) {
        setCloudflareForm({
          enabled: c.data.cloudflare.enabled,
          accountId: c.data.cloudflare.accountId || '',
          apiToken: '',
          chatModel: c.data.cloudflare.chatModel || '@cf/meta/llama-3.1-8b-instruct-fp8-fast',
          maxTokens: c.data.cloudflare.maxTokens || 40,
        });
      }
      setAnalytics(a.data);
      setPlans(Array.isArray(p.data?.data) ? p.data.data : []);
      setError('');
    } catch (err: unknown) {
      const e = err as { response?: { status?: number; data?: unknown }; message?: string };
      const detail = e?.response?.status
        ? ` (HTTP ${e.response.status})`
        : e?.message
        ? ` (${e.message})`
        : '';
      setError(
        (isAr
          ? 'تعذر تحميل إعدادات بوابة الذكاء الاصطناعي. تأكد من تشغيل الـAPI وصلاحيات حسابك.'
          : 'Could not load AI Gateway settings. Verify the API is running and check your permissions.') +
          detail
      );
    } finally {
      setIsLoading(false);
    }
  }, [isAr]);

  useEffect(() => {
    void load();
  }, [load]);

  const runAction = async (
    work: () => Promise<unknown>,
    successMsg: string
  ) => {
    setBusy(true);
    setError('');
    try {
      await work();
      toast.success(successMsg);
      await load();
    } catch (err: unknown) {
      const e = err as { response?: { status?: number; data?: unknown }; message?: string };
      const detail = e?.response?.status
        ? ` (HTTP ${e.response.status})`
        : e?.message
        ? ` (${e.message})`
        : '';
      const msg =
        (isAr
          ? 'تعذر حفظ التغييرات. راجع القيم المدخلة وصلاحياتك ثم حاول مرة أخرى.'
          : 'Could not save changes. Check the values and your permissions, then try again.') +
        detail;
      setError(msg);
      toast.error(msg);
    } finally {
      setBusy(false);
    }
  };

  const setRouteNumber = (key: keyof RouteConfig, value: string) =>
    setRoute((r) => ({ ...r, [key]: Number(value) }));

  const tabs: { key: TabKey; label: string; icon: React.ReactNode; count?: number }[] = [
    {
      key: 'overview',
      label: isAr ? 'التحليلات والملخص' : 'Overview & Analytics',
      icon: <BarChart3 className="h-4 w-4" />,
    },
    {
      key: 'credentials',
      label: isAr ? 'المفاتيح' : 'Credentials',
      icon: <KeyRound className="h-4 w-4" />,
      count: config.credentials.length,
    },
    {
      key: 'models',
      label: isAr ? 'الموديلات' : 'Models',
      icon: <Cpu className="h-4 w-4" />,
      count: config.models.length,
    },
    {
      key: 'routes',
      label: isAr ? 'المسارات والحدود' : 'Routes & Quotas',
      icon: <RouteIcon className="h-4 w-4" />,
      count: config.routes.length,
    },
  ];

  const roleBadgeVariant = (role: string) => {
    if (role === 'primary') return 'info';
    if (role === 'fallback') return 'warning';
    return 'danger';
  };

  const statusBadgeVariant = (status: string) => {
    if (status === 'success' || status === 'confirmed' || status === 'preview')
      return 'success';
    if (status === 'failed' || status === 'provider-error' || status === 'invalid-output')
      return 'danger';
    return 'default';
  };

  const roleLabel = (role: string) => {
    if (!isAr) return role;
    if (role === 'primary') return 'أساسي';
    if (role === 'fallback') return 'احتياطي';
    return 'طوارئ';
  };

  const featureLabel = (feature: string) => {
    if (!isAr) return feature;
    switch (feature) {
      case 'voice':
        return 'صوت';
      case 'ask':
        return 'اسأل';
      case 'receipt':
        return 'إيصال';
      case 'insights':
        return 'تحليلات';
      default:
        return feature;
    }
  };

  const sourceLabel = (source: string) => {
    if (!isAr) return source;
    switch (source) {
      case 'local':
        return 'محلي';
      case 'history':
        return 'السجل';
      case 'semantic':
        return 'Cloudflare (دلالي)';
      case 'cloud':
        return 'سحابي';
      default:
        return source;
    }
  };

  const summary = analytics.summary;

  const routeNumberFields: {
    key: keyof RouteConfig;
    label: string;
    placeholder: string;
    step?: string;
    min?: number;
    max?: number;
    hint?: string;
  }[] = [
    { key: 'priority', label: isAr ? 'الأولوية' : 'Priority', placeholder: '0', min: 0 },
    {
      key: 'userDailyLimit',
      label: isAr ? 'حد المستخدم اليومي' : 'User Daily Limit',
      placeholder: isAr ? 'مثال: 5' : 'e.g. 5',
      min: 1,
      max: Math.max(1, route.userMonthlyLimit),
    },
    {
      key: 'userMonthlyLimit',
      label: isAr ? 'حد المستخدم الشهري' : 'User Monthly Limit',
      placeholder: isAr ? 'مثال: 15' : 'e.g. 15',
      min: Math.max(1, route.userDailyLimit),
    },
    {
      key: 'globalDailyLimit',
      label: isAr ? 'الحد العام اليومي' : 'Global Daily Limit',
      placeholder: isAr ? 'مثال: 1000' : 'e.g. 1000',
      min: Math.max(1, route.userDailyLimit),
    },
    {
      key: 'globalDailyBudgetUsd',
      label: isAr ? 'الميزانية اليومية ($)' : 'Daily Budget (USD)',
      placeholder: isAr ? 'مثال: 1.00' : 'e.g. 1.00',
      step: '0.01',
      min: 0.01,
    },
    {
      key: 'rpm',
      label: isAr ? 'الطلبات/دقيقة (RPM)' : 'RPM',
      placeholder: isAr ? 'مثال: 5' : 'e.g. 5',
      min: 1,
      hint: isAr ? 'حسب باقتك في Google AI Studio' : 'From your Google AI Studio tier',
    },
    {
      key: 'rpd',
      label: isAr ? 'الطلبات/يوم (RPD)' : 'RPD',
      placeholder: isAr ? 'مثال: 50' : 'e.g. 50',
      min: Math.max(1, route.rpm),
      hint: isAr ? 'يجب أن يكون ≥ RPM' : 'Must be ≥ RPM',
    },
    {
      key: 'tpm',
      label: isAr ? 'التوكنز/دقيقة (TPM)' : 'TPM',
      placeholder: isAr ? 'مثال: 10000' : 'e.g. 10000',
      min: 256,
      hint: isAr ? 'حسب باقتك في Google AI Studio' : 'From your Google AI Studio tier',
    },
    {
      key: 'maxOutputTokens',
      label: isAr ? 'أقصى توكنز للرد' : 'Max Output Tokens',
      placeholder: '256',
      min: 64,
      max: 2048,
      hint: isAr ? 'من 64 إلى 2048' : 'Range: 64–2048',
    },
  ];

  return (
    <div className="min-w-0 overflow-x-hidden space-y-4 sm:space-y-6 pb-12" dir={isAr ? 'rtl' : 'ltr'}>
      {/* Page Header */}
      <PageHeader
        title={isAr ? 'بوابة الذكاء الاصطناعي' : 'AI Gateway'}
        description={
          isAr
            ? 'إدارة المفاتيح المشفرة والموديلات والحدود وتحليلات الاستخدام بدون أي نصوص مالية.'
            : 'Manage encrypted keys, models, routes, quotas, and aggregate usage with zero financial text.'
        }
        badge={
          <Badge variant={config.cloudEnabled ? 'success' : 'warning'} className="px-3 py-1">
            <span
              className={`h-2 w-2 rounded-full ${
                config.cloudEnabled ? 'bg-emerald-500 animate-pulse' : 'bg-amber-500'
              }`}
            />
            {config.cloudEnabled
              ? isAr
                ? 'السحابة مفعلة'
                : 'Cloud AI Active'
              : isAr
              ? 'السحابة متوقفة (آمن)'
              : 'Cloud AI Disabled'}
          </Badge>
        }
        actions={
          <>
            <Button
              variant="outline"
              size="sm"
              className="min-h-[40px]"
              onClick={() => void load()}
              disabled={isLoading || busy}
            >
              <RefreshCw className={`h-4 w-4 ${isLoading ? 'animate-spin' : ''}`} />
              <span>{isAr ? 'تحديث' : 'Refresh'}</span>
            </Button>

            <Button
              variant={config.cloudEnabled ? 'danger' : 'primary'}
              size="sm"
              className="min-h-[40px]"
              disabled={busy}
              isLoading={busy}
              onClick={() =>
                void runAction(
                  () =>
                    apiClient.patch('/admin/ai-gateway/cloud-enabled', {
                      enabled: !config.cloudEnabled,
                    }),
                  !config.cloudEnabled
                    ? isAr
                      ? 'تم تفعيل Cloud AI'
                      : 'Cloud AI enabled'
                    : isAr
                    ? 'تم إيقاف Cloud AI'
                    : 'Cloud AI disabled'
                )
              }
            >
              <Power className="h-4 w-4" />
              <span>
                {config.cloudEnabled
                  ? isAr
                    ? 'إيقاف Cloud AI'
                    : 'Disable Cloud AI'
                  : isAr
                  ? 'تفعيل Cloud AI'
                  : 'Enable Cloud AI'}
              </span>
            </Button>
          </>
        }
      />

      {/* Error Alert */}
      {error && (
        <div
          role="alert"
          className="flex items-center justify-between gap-3 rounded-lg border border-rose-200 dark:border-rose-900/60 bg-rose-50 dark:bg-rose-950/50 px-4 py-3 text-sm text-rose-700 dark:text-rose-300"
        >
          <span>{error}</span>
          <button
            type="button"
            onClick={() => setError('')}
            className="rounded-lg p-1 hover:bg-rose-100 dark:hover:bg-rose-900/50"
            aria-label={isAr ? 'إغلاق' : 'Dismiss'}
          >
            <X className="h-4 w-4" />
          </button>
        </div>
      )}

      {/* Privacy / Safety Notice Banner */}
      <div className="flex flex-col gap-2.5 rounded-lg border border-[var(--mf-border)] bg-zinc-50/60 dark:bg-zinc-900/30 px-4 py-3 sm:flex-row sm:items-center sm:justify-between">
        <div className="flex items-center gap-2.5 min-w-0">
          <ShieldCheck className="h-4 w-4 shrink-0 text-emerald-600 dark:text-emerald-400" />
          <p className="text-xs text-[var(--mf-text-secondary)]">
            {isAr
              ? 'جميع المفاتيح مشفرة بـAES-GCM على الخادم ولا تُعرض أبدًا للواجهة.'
              : 'All API keys are AES-GCM encrypted server-side and never returned to the client.'}
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-4 text-[11px] font-medium text-[var(--mf-text-secondary)] tabular-nums shrink-0">
          <span>
            {config.credentials.filter((c) => c.isEnabled).length}/{config.credentials.length}{' '}
            {isAr ? 'مفاتيح مفعلة' : 'active keys'}
          </span>
          <span>
            {config.routes.filter((r) => r.isEnabled).length}/{config.routes.length}{' '}
            {isAr ? 'مسارات مفعلة' : 'active routes'}
          </span>
        </div>
      </div>

      {/* Navigation Tabs */}
      <div className="-mx-1 flex gap-1 overflow-x-auto border-b border-[var(--mf-border)] px-1">
        {tabs.map((tab) => {
          const active = activeTab === tab.key;
          return (
            <button
              key={tab.key}
              type="button"
              onClick={() => setActiveTab(tab.key)}
              className={`relative inline-flex shrink-0 items-center gap-1.5 px-3 py-2.5 text-xs sm:text-[13px] font-medium whitespace-nowrap transition-colors cursor-pointer ${
                active
                  ? 'text-[var(--mf-text-primary)]'
                  : 'text-zinc-500 hover:text-zinc-800 dark:text-zinc-400 dark:hover:text-zinc-200'
              }`}
            >
              {tab.icon}
              <span>{tab.label}</span>
              {typeof tab.count === 'number' && (
                <span className="rounded bg-zinc-100 dark:bg-zinc-800 px-1.5 py-0.5 text-[10px] font-medium text-[var(--mf-text-secondary)] tabular-nums">
                  {tab.count}
                </span>
              )}
              {active && (
                <span className="absolute inset-x-0 bottom-0 h-[1.5px] bg-zinc-900 dark:bg-zinc-100" />
              )}
            </button>
          );
        })}
      </div>

      {/* ================= TAB: OVERVIEW & ANALYTICS ================= */}
      {activeTab === 'overview' && (
        <div className="space-y-5">
          {/* KPI Cards */}
          <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 xl:grid-cols-4">
            <Card className="p-4">
              <div className="flex items-center justify-between text-[var(--mf-text-secondary)]">
                <span className="text-[11px] font-medium">
                  {isAr ? 'طلبات الصوت (30 يوم)' : 'Voice Requests (30d)'}
                </span>
                <Activity className="h-3.5 w-3.5" />
              </div>
              <p className="mt-2.5 text-2xl font-semibold tracking-tight text-[var(--mf-text-primary)] tabular-nums">
                {summary ? summary.totalVoiceRequests.toLocaleString() : '—'}
              </p>
              <p className="mt-1 text-[11px] text-zinc-500 dark:text-zinc-500 tabular-nums">
                {isAr
                  ? `تم تفاديها سحابيًا: ${summary?.estimatedAiRequestsAvoided ?? 0}`
                  : `Avoided cloud calls: ${summary?.estimatedAiRequestsAvoided ?? 0}`}
              </p>
            </Card>

            <Card className="p-4">
              <div className="flex items-center justify-between text-[var(--mf-text-secondary)]">
                <span className="text-[11px] font-medium">
                  {isAr ? 'إنجاز التحليل المحلي' : 'Local Completion Rate'}
                </span>
                <CheckCircle2 className="h-3.5 w-3.5" />
              </div>
              <p className="mt-2.5 text-2xl font-semibold tracking-tight text-[var(--mf-text-primary)] tabular-nums">
                {summary ? `${summary.localParserCompletionRate.toFixed(1)}%` : '—'}
              </p>
              <p className="mt-1 text-[11px] text-zinc-500 dark:text-zinc-500 tabular-nums">
                {isAr
                  ? `Cloudflare: ${summary?.semanticRequests ?? 0} (${summary ? (summary.cloudflareCompletionRate ?? 0).toFixed(1) : '0.0'}%) · السجل: ${summary ? summary.historyMatchingAcceptanceRate.toFixed(1) : '0.0'}%`
                  : `Cloudflare: ${summary?.semanticRequests ?? 0} (${summary ? (summary.cloudflareCompletionRate ?? 0).toFixed(1) : '0.0'}%) · History: ${summary ? summary.historyMatchingAcceptanceRate.toFixed(1) : '0.0'}%`}
              </p>
            </Card>

            <Card className="p-4">
              <div className="flex items-center justify-between text-[var(--mf-text-secondary)]">
                <span className="text-[11px] font-medium">
                  {isAr ? 'نسبة اللجوء للسحابة' : 'Cloud Fallback Rate'}
                </span>
                <Zap className="h-3.5 w-3.5" />
              </div>
              <p className="mt-2.5 text-2xl font-semibold tracking-tight text-[var(--mf-text-primary)] tabular-nums">
                {summary ? `${summary.cloudFallbackRate.toFixed(1)}%` : '—'}
              </p>
              <p className="mt-1 text-[11px] text-zinc-500 dark:text-zinc-500 tabular-nums">
                {isAr
                  ? `تصحيح المستخدم: ${summary ? summary.userCorrectionRate.toFixed(1) : '0.0'}%`
                  : `User correction: ${summary ? summary.userCorrectionRate.toFixed(1) : '0.0'}%`}
              </p>
            </Card>

            <Card className="p-4">
              <div className="flex items-center justify-between text-[var(--mf-text-secondary)]">
                <span className="text-[11px] font-medium">
                  {isAr ? 'التوفير التقديري (USD)' : 'Estimated Savings (USD)'}
                </span>
                <TrendingDown className="h-3.5 w-3.5" />
              </div>
              <p className="mt-2.5 text-2xl font-semibold tracking-tight text-[var(--mf-text-primary)] tabular-nums">
                {summary ? `$${summary.estimatedCostSavedUsd.toFixed(4)}` : '—'}
              </p>
              <p className="mt-1 text-[11px] text-zinc-500 dark:text-zinc-500 tabular-nums">
                {isAr
                  ? `توكنز موفرة: ${Math.round(summary?.estimatedTokensSaved ?? 0).toLocaleString()} (عينات: ${summary?.savingsBaselineAttempts ?? 0})`
                  : `Tokens saved: ${Math.round(summary?.estimatedTokensSaved ?? 0).toLocaleString()} (samples: ${summary?.savingsBaselineAttempts ?? 0})`}
              </p>
            </Card>
          </div>

          {/* Cloudflare Workers AI Card */}
          <Card className="p-0 overflow-hidden">
            <div className="flex flex-col gap-3 border-b border-[var(--mf-border)] px-5 py-4 sm:flex-row sm:items-center sm:justify-between">
              <div className="flex items-center gap-3 min-w-0">
                <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg border border-[var(--mf-border)] bg-zinc-50 dark:bg-[#141418] text-zinc-700 dark:text-zinc-300">
                  <Cloud className="h-4 w-4" />
                </div>
                <div className="min-w-0">
                  <div className="flex flex-wrap items-center gap-2">
                    <h3 className="text-sm font-semibold text-[var(--mf-text-primary)]">
                      Cloudflare Workers AI
                    </h3>
                    <Badge variant={config.cloudflare?.enabled ? 'success' : 'warning'}>
                      <span
                        className={`h-1.5 w-1.5 rounded-full ${
                          config.cloudflare?.enabled ? 'bg-emerald-500' : 'bg-amber-500'
                        }`}
                      />
                      {config.cloudflare?.enabled
                        ? isAr ? 'مفعّل' : 'Enabled'
                        : isAr ? 'متوقف' : 'Disabled'}
                    </Badge>
                    {config.cloudflare?.usingEnvFallback && (
                      <Badge variant="info">
                        {isAr ? 'يعمل من env' : 'Using env fallback'}
                      </Badge>
                    )}
                  </div>
                  <p className="mt-0.5 text-[11px] text-[var(--mf-text-secondary)]">
                    {isAr
                      ? 'مصنّف دلالي سريع ومجاني يعمل قبل Gemini. التوكن مشفّر ولا يُعرض بعد الحفظ.'
                      : 'Fast semantic classifier invoked before Gemini. Token is encrypted and never returned.'}
                  </p>
                </div>
              </div>

              <Button
                variant={config.cloudflare?.enabled ? 'danger' : 'primary'}
                size="sm"
                disabled={busy}
                onClick={() =>
                  void runAction(
                    () =>
                      apiClient.patch('/admin/ai-gateway/cloudflare/enabled', {
                        enabled: !(config.cloudflare?.enabled ?? false),
                      }),
                    !(config.cloudflare?.enabled ?? false)
                      ? isAr ? 'تم تفعيل Cloudflare Workers AI' : 'Cloudflare Workers AI enabled'
                      : isAr ? 'تم إيقاف Cloudflare Workers AI' : 'Cloudflare Workers AI disabled'
                  )
                }
              >
                <Power className="h-3.5 w-3.5" />
                <span>
                  {config.cloudflare?.enabled
                    ? isAr ? 'إيقاف Cloudflare' : 'Disable Cloudflare'
                    : isAr ? 'تفعيل Cloudflare' : 'Enable Cloudflare'}
                </span>
              </Button>
            </div>

            <form
              className="grid grid-cols-1 gap-4 p-5 sm:grid-cols-2 lg:grid-cols-4"
              onSubmit={(e) => {
                e.preventDefault();
                void runAction(async () => {
                  await apiClient.put('/admin/ai-gateway/cloudflare', {
                    enabled: cloudflareForm.enabled,
                    accountId: cloudflareForm.accountId.trim() || null,
                    apiToken: cloudflareForm.apiToken.trim() || null,
                    chatModel: cloudflareForm.chatModel.trim() || '@cf/meta/llama-3.1-8b-instruct-fp8-fast',
                    maxTokens: Number(cloudflareForm.maxTokens) || 40,
                  });
                  setCloudflareForm((f) => ({ ...f, apiToken: '' }));
                }, isAr ? 'تم حفظ إعدادات Cloudflare Workers AI' : 'Cloudflare Workers AI settings saved');
              }}
            >
              <div>
                <label className={labelClass}>{isAr ? 'Account ID' : 'Account ID'}</label>
                <input
                  className={fieldClass}
                  type="text"
                  autoComplete="off"
                  placeholder="Cloudflare Account ID"
                  value={cloudflareForm.accountId}
                  onChange={(e) => setCloudflareForm((f) => ({ ...f, accountId: e.target.value }))}
                />
              </div>

              <div>
                <label className={labelClass}>
                  {isAr ? 'API Token (اختياري عند التعديل)' : 'API Token (optional on edit)'}
                </label>
                <input
                  className={fieldClass}
                  type="password"
                  autoComplete="new-password"
                  placeholder={
                    config.cloudflare?.hasApiToken
                      ? isAr ? 'اتركه فارغًا للاحتفاظ بالتوكن الحالي' : 'Leave blank to keep saved token'
                      : 'cfut_...'
                  }
                  value={cloudflareForm.apiToken}
                  onChange={(e) => setCloudflareForm((f) => ({ ...f, apiToken: e.target.value }))}
                />
              </div>

              <div>
                <label className={labelClass}>{isAr ? 'Chat Model' : 'Chat Model'}</label>
                <input
                  className={fieldClass}
                  type="text"
                  autoComplete="off"
                  placeholder="@cf/meta/llama-3.1-8b-instruct-fp8-fast"
                  value={cloudflareForm.chatModel}
                  onChange={(e) => setCloudflareForm((f) => ({ ...f, chatModel: e.target.value }))}
                />
              </div>

              <div>
                <label className={labelClass}>{isAr ? 'Max Tokens' : 'Max Tokens'}</label>
                <input
                  className={fieldClass}
                  type="number"
                  min={16}
                  max={256}
                  value={cloudflareForm.maxTokens}
                  onChange={(e) =>
                    setCloudflareForm((f) => ({ ...f, maxTokens: Number(e.target.value) || 40 }))
                  }
                />
              </div>

              <div className="flex flex-wrap items-center justify-between gap-3 sm:col-span-2 lg:col-span-4 border-t border-[var(--mf-border)] pt-3.5">
                <label className="inline-flex items-center gap-2 text-xs font-medium text-[var(--mf-text-secondary)] cursor-pointer">
                  <input
                    type="checkbox"
                    className="h-3.5 w-3.5 rounded border-zinc-300 dark:border-zinc-700 accent-zinc-900 dark:accent-zinc-100"
                    checked={cloudflareForm.enabled}
                    onChange={(e) =>
                      setCloudflareForm((f) => ({ ...f, enabled: e.target.checked }))
                    }
                  />
                  <span>
                    {isAr
                      ? 'تفعيل التصنيف الدلالي عبر Cloudflare Workers AI'
                      : 'Enable semantic classification via Cloudflare Workers AI'}
                  </span>
                </label>

                <Button type="submit" size="sm" disabled={busy} isLoading={busy}>
                  <span>{isAr ? 'حفظ الإعدادات' : 'Save Settings'}</span>
                </Button>
              </div>
            </form>
          </Card>

          {/* Requests Breakdown Table */}
          <Card className="overflow-hidden p-0">
            <div className="flex items-center justify-between border-b border-[var(--mf-border)] px-5 py-3.5">
              <div>
                <h3 className="text-sm font-semibold text-[var(--mf-text-primary)]">
                  {isAr ? 'طلبات المستخدمين (آخر 30 يومًا)' : 'User Requests (30d)'}
                </h3>
                <p className="text-[11px] text-[var(--mf-text-secondary)]">
                  {isAr
                    ? 'يُحسب طلب المستخدم مرة واحدة بغض النظر عن عدد محاولات المزود.'
                    : 'Each user request is counted once regardless of provider attempts.'}
                </p>
              </div>
            </div>
            <div className="overflow-x-auto">
              <table className={tableClasses.table}>
                <thead className={tableClasses.thead}>
                  <tr>
                    <th className="px-4 py-2.5 text-start font-medium">{isAr ? 'الميزة / الخطة' : 'Feature / Plan'}</th>
                    <th className="px-4 py-2.5 text-start font-medium">{isAr ? 'المصدر' : 'Source'}</th>
                    <th className="px-4 py-2.5 text-start font-medium">{isAr ? 'الحالة' : 'Status'}</th>
                    <th className="px-4 py-2.5 text-end font-medium">{isAr ? 'الطلبات' : 'Requests'}</th>
                  </tr>
                </thead>
                <tbody className={tableClasses.tbody}>
                  {analytics.requests.length === 0 ? (
                    <tr>
                      <td colSpan={4} className="px-4 py-8 text-center text-xs text-[var(--mf-text-muted)]">
                        {isLoading
                          ? isAr
                            ? 'جاري تحميل البيانات...'
                            : 'Loading analytics...'
                          : isAr
                          ? 'لا توجد طلبات مسجلة خلال آخر 30 يومًا.'
                          : 'No requests recorded in the last 30 days.'}
                      </td>
                    </tr>
                  ) : (
                    analytics.requests.map((r, i) => (
                      <tr key={i} className="hover:bg-zinc-50/70 dark:hover:bg-[var(--mf-hover)] transition-colors">
                        <td className="px-4 py-2.5 text-[13px] font-medium text-[var(--mf-text-primary)] whitespace-nowrap">
                          {featureLabel(r.feature)}{' '}
                          <span className="text-[var(--mf-text-muted)] font-normal">/ {r.planId}</span>
                        </td>
                        <td className="px-4 py-2.5">
                          <Badge
                            variant={
                              r.source === 'cloud'
                                ? 'info'
                                : r.source === 'semantic'
                                ? 'purple'
                                : 'default'
                            }
                          >
                            {sourceLabel(r.source)}
                          </Badge>
                        </td>
                        <td className="px-4 py-2.5">
                          <Badge variant={statusBadgeVariant(r.status)}>{r.status}</Badge>
                        </td>
                        <td className="px-4 py-2.5 text-end font-mono text-[13px] font-medium text-[var(--mf-text-primary)] tabular-nums">
                          {r.count.toLocaleString()}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </Card>

          {/* Provider Attempts Table */}
          <Card className="overflow-hidden p-0">
            <div className="flex items-center justify-between border-b border-[var(--mf-border)] px-5 py-3.5">
              <div>
                <h3 className="text-sm font-semibold text-[var(--mf-text-primary)]">
                  {isAr ? 'محاولات المزودين' : 'Provider Attempts'}
                </h3>
                <p className="text-[11px] text-[var(--mf-text-secondary)]">
                  {isAr
                    ? 'التكاليف تقديرية بناءً على الأسعار المحددة لكل موديل، وليست فاتورة فعلية.'
                    : 'Costs are estimates computed from model pricing, not billed invoices.'}
                </p>
              </div>
            </div>
            <div className="overflow-x-auto">
              <table className={tableClasses.table}>
                <thead className={tableClasses.thead}>
                  <tr>
                    <th className="px-4 py-2.5 text-start font-medium">{isAr ? 'الموديل / المشروع' : 'Model / Project'}</th>
                    <th className="px-4 py-2.5 text-start font-medium">{isAr ? 'الحالة / السبب' : 'Status / Fallback'}</th>
                    <th className="px-4 py-2.5 text-end font-medium">{isAr ? 'المحاولات' : 'Attempts'}</th>
                    <th className="px-4 py-2.5 text-end font-medium">{isAr ? 'توكنز (دخول/خروج)' : 'Tokens (In/Out)'}</th>
                    <th className="px-4 py-2.5 text-end font-medium">{isAr ? 'الزمن' : 'Latency'}</th>
                    <th className="px-4 py-2.5 text-end font-medium">{isAr ? 'التكلفة التقديرية' : 'Est. USD'}</th>
                  </tr>
                </thead>
                <tbody className={tableClasses.tbody}>
                  {analytics.attempts.length === 0 ? (
                    <tr>
                      <td colSpan={6} className="px-4 py-8 text-center text-xs text-[var(--mf-text-muted)]">
                        {isLoading
                          ? isAr
                            ? 'جاري تحميل البيانات...'
                            : 'Loading attempts...'
                          : isAr
                          ? 'لا توجد محاولات مزود خلال آخر 30 يومًا.'
                          : 'No provider attempts recorded in the last 30 days.'}
                      </td>
                    </tr>
                  ) : (
                    analytics.attempts.map((a, i) => (
                      <tr key={i} className="hover:bg-zinc-50/70 dark:hover:bg-[var(--mf-hover)] transition-colors">
                        <td className="px-4 py-2.5 whitespace-nowrap">
                          <div className="text-[13px] font-medium text-[var(--mf-text-primary)]">{a.modelId}</div>
                          <div className="text-[11px] text-[var(--mf-text-muted)] font-mono">
                            {a.projectId} · #{a.credentialId}
                          </div>
                        </td>
                        <td className="px-4 py-2.5 whitespace-nowrap">
                          <div className="flex items-center gap-1.5">
                            <Badge variant={statusBadgeVariant(a.status)}>{a.status}</Badge>
                            {a.fallbackReason && (
                              <span className="text-[11px] text-[var(--mf-text-secondary)]">
                                {a.fallbackReason}
                              </span>
                            )}
                          </div>
                        </td>
                        <td className="px-4 py-2.5 text-end font-mono text-[13px] font-medium tabular-nums">
                          {a.count.toLocaleString()}
                        </td>
                        <td className="px-4 py-2.5 text-end font-mono text-xs text-[var(--mf-text-secondary)] tabular-nums">
                          {a.inputTokens.toLocaleString()} / {a.outputTokens.toLocaleString()}
                        </td>
                        <td className="px-4 py-2.5 text-end font-mono text-xs text-[var(--mf-text-secondary)] tabular-nums">
                          {Math.round(a.averageLatencyMs)} ms
                        </td>
                        <td className="px-4 py-2.5 text-end font-mono text-[13px] font-medium text-[var(--mf-text-primary)] tabular-nums">
                          ${a.estimatedCostUsd.toFixed(4)}
                        </td>
                      </tr>
                    ))
                  )}
                </tbody>
              </table>
            </div>
          </Card>
        </div>
      )}

      {/* ================= TAB: CREDENTIALS ================= */}
      {activeTab === 'credentials' && (
        <div className="space-y-6">
          <Card className="p-5 sm:p-6">
            <div className="mb-4 flex items-center gap-3 border-b border-[var(--mf-border)] pb-4">
              <div className="rounded-xl bg-zinc-100 p-2 text-zinc-700 dark:bg-zinc-800 dark:text-zinc-200">
                <KeyRound className="h-4 w-4" />
              </div>
              <div>
                <h2 className="text-base font-bold text-[var(--mf-text-primary)]">
                  {credential.id
                    ? isAr
                      ? 'تعديل / تدوير مفتاح API'
                      : 'Edit / Rotate Credential'
                    : isAr
                    ? 'إضافة مفتاح مشروع جديد'
                    : 'Add Project Credential'}
                </h2>
                <p className="text-xs text-[var(--mf-text-secondary)]">
                  {isAr
                    ? 'المفاتيح تُشفر على الخادم ولا تُعرض مجددًا. تحقق من Cloud Billing قبل تفعيل خيار Paid Verified.'
                    : 'Keys are encrypted on the server and never returned. Verify Cloud Billing before marking a project Paid.'}
                </p>
              </div>
            </div>

            <form
              className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3"
              onSubmit={(e) => {
                e.preventDefault();
                void runAction(async () => {
                  if (credential.id) {
                    await apiClient.put(`/admin/ai-gateway/credentials/${credential.id}`, credential);
                  } else {
                    await apiClient.post('/admin/ai-gateway/credentials', credential);
                  }
                  setCredential(emptyCredential());
                }, credential.id ? (isAr ? 'تم تحديث المفتاح بنجاح' : 'Credential updated') : isAr ? 'تم إضافة المفتاح بنجاح' : 'Credential added');
              }}
            >
              <div>
                <label className={labelClass}>{isAr ? 'اسم وصفي' : 'Name'}</label>
                <input
                  className={fieldClass}
                  type="text"
                  autoComplete="off"
                  placeholder={isAr ? 'مثال: مشروع Pro الأساسي' : 'e.g. Pro Primary Project'}
                  required
                  value={credential.name}
                  onChange={(e) => setCredential((c) => ({ ...c, name: e.target.value }))}
                />
              </div>

              <div>
                <label className={labelClass}>{isAr ? 'معرّف مشروع Google Cloud' : 'Project ID'}</label>
                <input
                  className={fieldClass}
                  type="text"
                  autoComplete="off"
                  placeholder="my-gcp-project-id"
                  required
                  value={credential.projectId}
                  onChange={(e) => setCredential((c) => ({ ...c, projectId: e.target.value }))}
                />
              </div>

              <div>
                <label className={labelClass}>
                  {credential.id
                    ? isAr
                      ? 'مفتاح API جديد (اختياري)'
                      : 'New API Key (optional)'
                    : isAr
                    ? 'مفتاح API'
                    : 'API Key'}
                </label>
                <input
                  className={fieldClass}
                  type="password"
                  autoComplete="new-password"
                  placeholder={
                    credential.id
                      ? isAr
                        ? 'اتركه فارغًا للاحتفاظ بالمفتاح الحالي'
                        : 'Leave blank to keep current key'
                      : 'AIza...'
                  }
                  required={!credential.id}
                  value={credential.apiKey}
                  onChange={(e) => setCredential((c) => ({ ...c, apiKey: e.target.value }))}
                />
              </div>

              <div className="flex flex-wrap items-center justify-between gap-4 sm:col-span-2 lg:col-span-3 pt-1">
                <label className="inline-flex items-center gap-2.5 text-sm font-medium text-zinc-700 dark:text-zinc-300 cursor-pointer">
                  <input
                    type="checkbox"
                    className="h-4 w-4 rounded border-zinc-300 text-zinc-900 focus:ring-zinc-500"
                    checked={credential.isPaidVerified}
                    onChange={(e) =>
                      setCredential((c) => ({ ...c, isPaidVerified: e.target.checked }))
                    }
                  />
                  <span>
                    {isAr
                      ? 'تم التحقق من أنه على باقة مدفوعة (Paid Verified)'
                      : 'Verified on Paid Tier (Paid Verified)'}
                  </span>
                </label>

                <div className="flex items-center gap-2">
                  {credential.id && (
                    <Button
                      type="button"
                      variant="outline"
                      onClick={() => setCredential(emptyCredential())}
                    >
                      <RotateCcw className="h-4 w-4" />
                      <span>{isAr ? 'إلغاء' : 'Cancel'}</span>
                    </Button>
                  )}
                  <Button type="submit" disabled={busy} isLoading={busy}>
                    <KeyRound className="h-4 w-4" />
                    <span>
                      {credential.id
                        ? isAr
                          ? 'حفظ / تدوير المفتاح'
                          : 'Save / Rotate Key'
                        : isAr
                        ? 'إضافة المفتاح'
                        : 'Add Credential'}
                    </span>
                  </Button>
                </div>
              </div>
            </form>
          </Card>

          <Card className="p-0 overflow-hidden">
            <div className="border-b border-[var(--mf-border)] p-5">
              <h3 className="text-sm font-bold text-[var(--mf-text-primary)]">
                {isAr ? 'المفاتيح المحفوظة' : 'Saved Credentials'}
              </h3>
            </div>
            {config.credentials.length === 0 ? (
              <div className="p-8 text-center text-sm text-zinc-400">
                {isAr ? 'لا توجد مفاتيح مضافة بعد.' : 'No credentials added yet.'}
              </div>
            ) : (
              <div className="divide-y divide-[var(--mf-border)]">
                {config.credentials.map((c) => (
                  <div
                    key={c.id}
                    className="flex flex-col gap-3 p-4 sm:flex-row sm:items-center sm:justify-between hover:bg-zinc-50/60 dark:hover:bg-[var(--mf-hover)]"
                  >
                    <div className="space-y-1">
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="font-semibold text-[var(--mf-text-primary)]">{c.name}</span>
                        <Badge variant={c.isEnabled ? 'success' : 'default'}>
                          {c.isEnabled ? (isAr ? 'مفعل' : 'Enabled') : isAr ? 'معطل' : 'Disabled'}
                        </Badge>
                        <Badge variant={c.isPaidVerified ? 'purple' : 'warning'}>
                          {c.isPaidVerified ? (isAr ? 'مدفوع مؤكد' : 'Paid Verified') : isAr ? 'غير مؤكد' : 'Unverified'}
                        </Badge>
                      </div>
                      <p className="font-mono text-xs text-[var(--mf-text-secondary)]">
                        {isAr ? 'المشروع:' : 'Project:'} {c.projectId} · #{c.id}
                      </p>
                    </div>
                    <div className="flex flex-wrap items-center gap-2">
                      <Button
                        variant="outline"
                        size="sm"
                        onClick={() =>
                          setCredential({
                            id: c.id,
                            name: c.name,
                            projectId: c.projectId,
                            apiKey: '',
                            isPaidVerified: c.isPaidVerified,
                          })
                        }
                      >
                        <Edit2 className="h-3.5 w-3.5" />
                        <span>{isAr ? 'تدوير / تعديل' : 'Rotate / Edit'}</span>
                      </Button>
                      <Button
                        variant={c.isEnabled ? 'warning' : 'secondary'}
                        size="sm"
                        disabled={busy}
                        onClick={() =>
                          void runAction(
                            () =>
                              apiClient.patch(`/admin/ai-gateway/credentials/${c.id}/enabled`, {
                                enabled: !c.isEnabled,
                              }),
                            c.isEnabled
                              ? isAr
                                ? 'تم تعطيل المفتاح'
                                : 'Credential disabled'
                              : isAr
                              ? 'تم تفعيل المفتاح'
                              : 'Credential enabled'
                          )
                        }
                      >
                        <Power className="h-3.5 w-3.5" />
                        <span>{c.isEnabled ? (isAr ? 'تعطيل' : 'Disable') : isAr ? 'تفعيل' : 'Enable'}</span>
                      </Button>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </Card>
        </div>
      )}

      {/* ================= TAB: MODELS ================= */}
      {activeTab === 'models' && (
        <div className="space-y-6">
          <Card className="p-5 sm:p-6">
            <div className="mb-4 flex items-center gap-3 border-b border-[var(--mf-border)] pb-4">
              <div className="rounded-xl bg-zinc-100 p-2 text-zinc-700 dark:bg-zinc-800 dark:text-zinc-200">
                <Cpu className="h-4 w-4" />
              </div>
              <div>
                <h2 className="text-base font-bold text-[var(--mf-text-primary)]">
                  {model.id
                    ? isAr
                      ? 'تعديل بيانات الموديل'
                      : 'Edit Model'
                    : isAr
                    ? 'إضافة موديل جديد'
                    : 'Add Model'}
                </h2>
                <p className="text-xs text-[var(--mf-text-secondary)]">
                  {isAr
                    ? 'أدخل معرّف الموديل الدقيق لدى المزود وتكلفة كل مليون توكن لحساب التوفير التقديري.'
                    : 'Enter the exact provider model ID and USD cost per million tokens for estimated savings.'}
                </p>
              </div>
            </div>

            <form
              className="space-y-4"
              onSubmit={(e) => {
                e.preventDefault();
                if (!model.providerModelId) {
                  toast.error(
                    isAr
                      ? 'اختر موديلًا من قائمة Google أولًا.'
                      : 'Select a model from Google first.'
                  );
                  return;
                }
                void runAction(async () => {
                  if (model.id) {
                    await apiClient.put(`/admin/ai-gateway/models/${model.id}`, model);
                  } else {
                    await apiClient.post('/admin/ai-gateway/models', model);
                  }
                  setModel(emptyModel());
                }, model.id ? (isAr ? 'تم تحديث الموديل' : 'Model updated') : isAr ? 'تم إضافة الموديل' : 'Model added');
              }}
            >
              {!model.id ? (
                <>
                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    <div>
                      <label className={labelClass}>
                        {isAr ? 'المفتاح' : 'Credential'}
                      </label>
                      <select
                        className={fieldClass}
                        value={fetchCredentialId}
                        onChange={(e) => {
                          const credId = Number(e.target.value);
                          setFetchCredentialId(credId);
                          setModel(emptyModel());
                          setProviderModels([]);
                          if (credId > 0) void fetchGoogleModels(credId);
                        }}
                      >
                        <option value={0}>
                          {isAr ? 'اختر مفتاحًا...' : 'Select credential...'}
                        </option>
                        {config.credentials
                          .filter((c) => c.isEnabled)
                          .map((c) => (
                            <option key={c.id} value={c.id}>
                              {c.name} ({c.projectId})
                            </option>
                          ))}
                      </select>
                    </div>

                    <div>
                      <label className={labelClass}>
                        {isAr ? 'الموديل' : 'Model'}
                      </label>
                      <select
                        className={fieldClass}
                        required
                        disabled={fetchingModels || providerModels.length === 0}
                        value={
                          providerModels.some((pm) => pm.id === model.providerModelId)
                            ? model.providerModelId
                            : ''
                        }
                        onChange={(e) => {
                          const pickedId = e.target.value;
                          const picked = providerModels.find((pm) => pm.id === pickedId);
                          setModel((m) => ({
                            ...m,
                            providerModelId: pickedId,
                            inputUsdPerMillion: picked?.suggestedInputUsdPerMillion ?? 0,
                            outputUsdPerMillion: picked?.suggestedOutputUsdPerMillion ?? 0,
                            supportsJson: picked?.suggestedSupportsJson ?? true,
                          }));
                        }}
                      >
                        <option value="">
                          {fetchingModels
                            ? isAr
                              ? 'جاري جلب الموديلات...'
                              : 'Loading models...'
                            : providerModels.length === 0
                            ? isAr
                              ? 'اختر مفتاحًا أولًا'
                              : 'Select a credential first'
                            : isAr
                            ? `اختر من ${providerModels.length} موديل`
                            : `Pick from ${providerModels.length} models`}
                        </option>
                        {providerModels.map((pm) => (
                          <option key={pm.id} value={pm.id}>
                            {pm.displayName} ({pm.id})
                          </option>
                        ))}
                      </select>
                    </div>
                  </div>

                  {model.providerModelId && (
                    <div className="flex flex-wrap items-center justify-between gap-3 pt-1">
                      <div className="flex flex-wrap items-center gap-2 text-xs">
                        <Badge variant="default">
                          {isAr
                            ? `دخول $${model.inputUsdPerMillion} / 1M`
                            : `In $${model.inputUsdPerMillion} / 1M`}
                        </Badge>
                        <Badge variant="default">
                          {isAr
                            ? `خروج $${model.outputUsdPerMillion} / 1M`
                            : `Out $${model.outputUsdPerMillion} / 1M`}
                        </Badge>
                        <Badge variant={model.supportsJson ? 'info' : 'warning'}>
                          {model.supportsJson
                            ? isAr
                              ? 'يدعم JSON'
                              : 'JSON Supported'
                            : isAr
                            ? 'بدون JSON'
                            : 'No JSON'}
                        </Badge>
                      </div>

                      <Button type="submit" disabled={busy} isLoading={busy}>
                        <Bot className="h-4 w-4" />
                        <span>{isAr ? 'إضافة الموديل' : 'Add Model'}</span>
                      </Button>
                    </div>
                  )}
                </>
              ) : (
                <>
                  <div className="flex items-center gap-2 text-sm text-zinc-700 dark:text-zinc-300">
                    <span className="text-[var(--mf-text-secondary)]">
                      {isAr ? 'الموديل:' : 'Model:'}
                    </span>
                    <span className="font-mono font-semibold text-[var(--mf-text-primary)]">
                      {model.providerModelId}
                    </span>
                  </div>

                  <div className="grid grid-cols-1 gap-4 sm:grid-cols-2">
                    <div>
                      <label className={labelClass}>
                        {isAr ? 'سعر الدخول ($ / 1M)' : 'Input USD / 1M'}
                      </label>
                      <input
                        className={fieldClass}
                        type="number"
                        min="0"
                        step="0.000001"
                        value={model.inputUsdPerMillion}
                        onChange={(e) =>
                          setModel((m) => ({ ...m, inputUsdPerMillion: Number(e.target.value) }))
                        }
                      />
                    </div>

                    <div>
                      <label className={labelClass}>
                        {isAr ? 'سعر الخروج ($ / 1M)' : 'Output USD / 1M'}
                      </label>
                      <input
                        className={fieldClass}
                        type="number"
                        min="0"
                        step="0.000001"
                        value={model.outputUsdPerMillion}
                        onChange={(e) =>
                          setModel((m) => ({ ...m, outputUsdPerMillion: Number(e.target.value) }))
                        }
                      />
                    </div>
                  </div>

                  <div className="flex flex-wrap items-center justify-between gap-4 pt-1">
                    <div className="flex flex-wrap items-center gap-5">
                      <label className="inline-flex items-center gap-2 text-sm font-medium text-zinc-700 dark:text-zinc-300 cursor-pointer">
                        <input
                          type="checkbox"
                          className="h-4 w-4 rounded border-zinc-300 text-zinc-900 focus:ring-zinc-500"
                          checked={model.supportsJson}
                          onChange={(e) =>
                            setModel((m) => ({ ...m, supportsJson: e.target.checked }))
                          }
                        />
                        <span>{isAr ? 'يدعم JSON المنظم' : 'Supports JSON'}</span>
                      </label>

                      <label className="inline-flex items-center gap-2 text-sm font-medium text-zinc-700 dark:text-zinc-300 cursor-pointer">
                        <input
                          type="checkbox"
                          className="h-4 w-4 rounded border-zinc-300 text-zinc-900 focus:ring-zinc-500"
                          checked={model.isEnabled}
                          onChange={(e) =>
                            setModel((m) => ({ ...m, isEnabled: e.target.checked }))
                          }
                        />
                        <span>{isAr ? 'مفعل' : 'Enabled'}</span>
                      </label>
                    </div>

                    <div className="flex items-center gap-2">
                      <Button type="button" variant="outline" onClick={() => setModel(emptyModel())}>
                        <RotateCcw className="h-4 w-4" />
                        <span>{isAr ? 'إلغاء' : 'Cancel'}</span>
                      </Button>
                      <Button type="submit" disabled={busy} isLoading={busy}>
                        <Bot className="h-4 w-4" />
                        <span>{isAr ? 'حفظ' : 'Save'}</span>
                      </Button>
                    </div>
                  </div>
                </>
              )}
            </form>
          </Card>

          <Card className="p-0 overflow-hidden">
            <div className="border-b border-[var(--mf-border)] p-5">
              <h3 className="text-sm font-bold text-[var(--mf-text-primary)]">
                {isAr ? 'الموديلات المسجلة' : 'Configured Models'}
              </h3>
            </div>
            {config.models.length === 0 ? (
              <div className="p-8 text-center text-sm text-zinc-400">
                {isAr ? 'لا توجد موديلات مسجلة بعد.' : 'No models configured yet.'}
              </div>
            ) : (
              <div className="divide-y divide-[var(--mf-border)]">
                {config.models.map((m) => (
                  <div
                    key={m.id}
                    className="flex flex-col gap-3 p-4 sm:flex-row sm:items-center sm:justify-between hover:bg-zinc-50/60 dark:hover:bg-[var(--mf-hover)]"
                  >
                    <div className="space-y-1">
                      <div className="flex flex-wrap items-center gap-2">
                        <span className="font-mono font-semibold text-[var(--mf-text-primary)]">
                          {m.providerModelId}
                        </span>
                        <Badge variant={m.isEnabled ? 'success' : 'default'}>
                          {m.isEnabled ? (isAr ? 'مفعل' : 'Enabled') : isAr ? 'معطل' : 'Disabled'}
                        </Badge>
                        {m.supportsJson && <Badge variant="info">JSON</Badge>}
                      </div>
                      <p className="text-xs text-[var(--mf-text-secondary)]">
                        {isAr
                          ? `$${m.inputUsdPerMillion} دخول / $${m.outputUsdPerMillion} خروج لكل 1M توكن`
                          : `$${m.inputUsdPerMillion} in / $${m.outputUsdPerMillion} out per 1M tokens`}
                      </p>
                    </div>
                    <div className="flex flex-wrap items-center gap-2">
                      <Button variant="outline" size="sm" onClick={() => setModel({ ...m })}>
                        <Edit2 className="h-3.5 w-3.5" />
                        <span>{isAr ? 'تعديل' : 'Edit'}</span>
                      </Button>
                      <Button
                        variant={m.isEnabled ? 'warning' : 'secondary'}
                        size="sm"
                        disabled={busy}
                        onClick={() =>
                          void runAction(
                            () =>
                              apiClient.put(`/admin/ai-gateway/models/${m.id}`, {
                                ...m,
                                isEnabled: !m.isEnabled,
                              }),
                            m.isEnabled
                              ? isAr
                                ? 'تم تعطيل الموديل'
                                : 'Model disabled'
                              : isAr
                              ? 'تم تفعيل الموديل'
                              : 'Model enabled'
                          )
                        }
                      >
                        <Power className="h-3.5 w-3.5" />
                        <span>{m.isEnabled ? (isAr ? 'تعطيل' : 'Disable') : isAr ? 'تفعيل' : 'Enable'}</span>
                      </Button>
                      <Button
                        variant="danger"
                        size="sm"
                        disabled={busy || config.routes.some((r) => r.modelId === m.id)}
                        title={
                          config.routes.some((r) => r.modelId === m.id)
                            ? isAr
                              ? 'مرتبط بمسار؛ عدّل أو احذف المسار أولًا'
                              : 'Used by a route; update or remove the route first'
                            : isAr
                            ? 'حذف الموديل'
                            : 'Delete model'
                        }
                        onClick={() => {
                          if (
                            !window.confirm(
                              isAr
                                ? `حذف الموديل ${m.providerModelId} نهائيًا؟`
                                : `Delete model ${m.providerModelId}?`
                            )
                          )
                            return;
                          void runAction(
                            () => apiClient.delete(`/admin/ai-gateway/models/${m.id}`),
                            isAr ? 'تم حذف الموديل' : 'Model deleted'
                          );
                        }}
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                        <span>{isAr ? 'حذف' : 'Delete'}</span>
                      </Button>
                    </div>
                  </div>
                ))}
              </div>
            )}
          </Card>
        </div>
      )}

      {/* ================= TAB: ROUTES & QUOTAS ================= */}
      {activeTab === 'routes' && (
        <div className="space-y-6">
          <Card className="p-5 sm:p-6">
            <div className="mb-4 flex items-center gap-3 border-b border-[var(--mf-border)] pb-4">
              <div className="rounded-xl bg-zinc-100 p-2 text-zinc-700 dark:bg-zinc-800 dark:text-zinc-200">
                <Gauge className="h-4 w-4" />
              </div>
              <div>
                <h2 className="text-base font-bold text-[var(--mf-text-primary)]">
                  {route.id
                    ? isAr
                      ? 'تعديل المسار والحدود'
                      : 'Edit Plan Route & Quotas'
                    : isAr
                    ? 'إضافة مسار خطة جديد'
                    : 'Add Plan Route'}
                </h2>
                <p className="text-xs text-[var(--mf-text-secondary)]">
                  {isAr
                    ? 'اربط كل خطة وميزة بمفتاح وموديل وحدود منفصلة. يُمنع مشاركة نفس مشروع Google بين plan-free والخطط المدفوعة.'
                    : 'Bind each plan and feature to a credential, model, and limits. Sharing a Google project between plan-free and paid plans is blocked.'}
                </p>
              </div>
            </div>

            <form
              className="space-y-5"
              onSubmit={(e) => {
                e.preventDefault();
                void runAction(async () => {
                  if (route.id) {
                    await apiClient.put(`/admin/ai-gateway/routes/${route.id}`, route);
                  } else {
                    await apiClient.post('/admin/ai-gateway/routes', route);
                  }
                  setRoute(emptyRoute());
                }, route.id ? (isAr ? 'تم تحديث المسار' : 'Route updated') : isAr ? 'تم إضافة المسار' : 'Route added');
              }}
            >
              <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
                <div>
                  <label className={labelClass}>{isAr ? 'الميزة' : 'Feature'}</label>
                  <select
                    className={fieldClass}
                    value={route.feature}
                    onChange={(e) => setRoute((r) => ({ ...r, feature: e.target.value }))}
                  >
                    {['voice', 'ask', 'receipt', 'insights'].map((x) => (
                      <option key={x} value={x}>
                        {featureLabel(x)} ({x})
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <label className={labelClass}>{isAr ? 'الخطة' : 'Plan'}</label>
                  <select
                    className={fieldClass}
                    value={route.planId}
                    onChange={(e) => setRoute((r) => ({ ...r, planId: e.target.value }))}
                    required
                  >
                    {plans.length > 0 ? (
                      plans.map((plan) => (
                        <option key={plan.id} value={plan.id}>
                          {isAr ? plan.nameAr || plan.name : plan.name} ({plan.id})
                        </option>
                      ))
                    ) : (
                      <option value="plan-free">
                        {isAr ? 'مجانية (plan-free)' : 'Free (plan-free)'}
                      </option>
                    )}
                    {route.planId &&
                      plans.length > 0 &&
                      !plans.some((plan) => plan.id === route.planId) && (
                        <option value={route.planId}>{route.planId}</option>
                      )}
                  </select>
                </div>

                <div>
                  <label className={labelClass}>{isAr ? 'الدور' : 'Role'}</label>
                  <select
                    className={fieldClass}
                    value={route.role}
                    onChange={(e) => setRoute((r) => ({ ...r, role: e.target.value }))}
                  >
                    {['primary', 'fallback', 'emergency'].map((x) => (
                      <option key={x} value={x}>
                        {roleLabel(x)} ({x})
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <label className={labelClass}>{isAr ? 'المفتاح (Credential)' : 'Credential'}</label>
                  <select
                    className={fieldClass}
                    value={route.credentialId}
                    onChange={(e) => setRouteNumber('credentialId', e.target.value)}
                  >
                    <option value={0}>{isAr ? 'اختر مفتاحًا...' : 'Select credential...'}</option>
                    {config.credentials.map((c) => (
                      <option key={c.id} value={c.id}>
                        {c.name} ({c.projectId})
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <label className={labelClass}>{isAr ? 'الموديل' : 'Model'}</label>
                  <select
                    className={fieldClass}
                    value={route.modelId}
                    onChange={(e) => setRouteNumber('modelId', e.target.value)}
                  >
                    <option value={0}>{isAr ? 'اختر موديلًا...' : 'Select model...'}</option>
                    {config.models
                      .filter(
                        (m) =>
                          m.isEnabled &&
                          (route.feature === 'ask' || m.supportsJson) &&
                          !/tts|imagen|image|veo|embedding|aqa|audio|robotics|computer-use|transcribe|live/i.test(
                            m.providerModelId
                          )
                      )
                      .map((m) => (
                        <option key={m.id} value={m.id}>
                          {m.providerModelId}
                        </option>
                      ))}
                  </select>
                </div>
              </div>

              <div className="space-y-3">
                <div className="flex flex-wrap items-center justify-between gap-2">
                  <button
                    type="button"
                    onClick={() => setShowAdvancedRoute((v) => !v)}
                    className="inline-flex items-center gap-2 rounded-xl border border-[var(--mf-border)] bg-zinc-50 dark:bg-zinc-800/70 px-3.5 py-2 text-xs font-semibold text-zinc-700 dark:text-zinc-200 hover:bg-zinc-100 dark:hover:bg-[var(--mf-hover)] transition cursor-pointer"
                  >
                    <Gauge className="h-3.5 w-3.5" />
                    <span>
                      {showAdvancedRoute
                        ? isAr
                          ? 'إخفاء حدود الأمان (متقدم)'
                          : 'Hide limits & quotas (Advanced)'
                        : isAr
                        ? 'تعديل حدود الأمان (متقدم)'
                        : 'Edit limits & quotas (Advanced)'}
                    </span>
                  </button>
                  <span dir="ltr" className="font-mono text-xs text-[var(--mf-text-secondary)]">
                    {route.userDailyLimit}/d · {route.userMonthlyLimit}/m · ${route.globalDailyBudgetUsd}/d · RPM {route.rpm} · RPD {route.rpd}
                  </span>
                </div>

                {showAdvancedRoute && (() => {
                  const selectedCred = config.credentials.find((c) => c.id === route.credentialId);
                  const isPaidCred = selectedCred?.isPaidVerified === true;
                  return (
                  <div className="space-y-3 pt-2">
                    <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 lg:grid-cols-3">
                      {routeNumberFields.map((f) => {
                        const lockedByFreeKey =
                          !isPaidCred && (f.key === 'rpm' || f.key === 'rpd' || f.key === 'tpm');
                        return (
                        <div key={f.key}>
                          <label className={labelClass}>{f.label}</label>
                          <input
                            className={`${fieldClass} ${lockedByFreeKey ? 'opacity-60 cursor-not-allowed' : ''}`}
                            type="number"
                            disabled={lockedByFreeKey}
                            placeholder={f.placeholder}
                            min={f.min ?? 0}
                            max={f.max}
                            step={f.step ?? '1'}
                            value={
                              route[f.key] === 0 && f.key !== 'priority'
                                ? ''
                                : (route[f.key] as number)
                            }
                            onChange={(e) => setRouteNumber(f.key, e.target.value)}
                          />
                          {(lockedByFreeKey || f.hint) && (
                            <p className="mt-1 text-[11px] text-zinc-400">
                              {lockedByFreeKey
                                ? isAr
                                  ? 'مقفول لأن المفتاح غير Paid'
                                  : 'Locked for non-paid API key'
                                : f.hint}
                            </p>
                          )}
                        </div>
                        );
                      })}
                    </div>
                  </div>
                  );
                })()}
              </div>

              <div className="flex flex-wrap items-center justify-between gap-4 border-t border-[var(--mf-border)] pt-4">
                <label className="inline-flex items-center gap-2 text-sm font-medium text-zinc-700 dark:text-zinc-300 cursor-pointer">
                  <input
                    type="checkbox"
                    className="h-4 w-4 rounded border-zinc-300 text-zinc-900 focus:ring-zinc-500"
                    checked={route.isEnabled}
                    onChange={(e) => setRoute((r) => ({ ...r, isEnabled: e.target.checked }))}
                  />
                  <span>{isAr ? 'تفعيل هذا المسار' : 'Enable this route'}</span>
                </label>

                <div className="flex flex-col-reverse gap-2 sm:flex-row sm:items-center">
                  {route.id && (
                    <Button
                      type="button"
                      variant="outline"
                      className="w-full sm:w-auto"
                      onClick={() => setRoute(emptyRoute())}
                    >
                      <RotateCcw className="h-4 w-4" />
                      <span>{isAr ? 'إلغاء التعديل' : 'Cancel Edit'}</span>
                    </Button>
                  )}
                  <Button type="submit" className="w-full sm:w-auto" disabled={busy} isLoading={busy}>
                    <RouteIcon className="h-4 w-4" />
                    <span>
                      {route.id
                        ? isAr
                          ? 'حفظ المسار'
                          : 'Save Route'
                        : isAr
                        ? 'إضافة المسار'
                        : 'Add Route'}
                    </span>
                  </Button>
                </div>
              </div>
            </form>
          </Card>

          <Card className="p-0 overflow-hidden">
            <div className="border-b border-[var(--mf-border)] p-4 sm:p-5">
              <h3 className="text-sm font-bold text-[var(--mf-text-primary)]">
                {isAr ? 'المسارات الحالية' : 'Configured Routes'}
              </h3>
            </div>

            {/* Mobile stacked cards */}
            <div className="divide-y divide-[var(--mf-border)] md:hidden">
              {config.routes.length === 0 ? (
                <div className="p-6 text-center text-sm text-zinc-400">
                  {isAr ? 'لا توجد مسارات مضافة بعد.' : 'No routes configured yet.'}
                </div>
              ) : (
                config.routes.map((r) => {
                  const modelName =
                    config.models.find((m) => m.id === r.modelId)?.providerModelId ??
                    `#${r.modelId}`;
                  const credName =
                    config.credentials.find((c) => c.id === r.credentialId)?.name ??
                    `#${r.credentialId}`;
                  return (
                    <div key={r.id} className="space-y-2.5 p-4">
                      <div className="flex items-start justify-between gap-2">
                        <div className="min-w-0">
                          <div className="font-semibold text-[var(--mf-text-primary)] truncate">
                            {r.planId} · {featureLabel(r.feature)}
                          </div>
                          <div className="font-mono text-xs text-[var(--mf-text-secondary)] truncate">
                            {modelName}
                          </div>
                          <div className="text-xs text-zinc-400 truncate">{credName}</div>
                        </div>
                        <Badge variant={r.isEnabled ? 'success' : 'default'}>
                          {r.isEnabled ? (isAr ? 'مفعل' : 'On') : isAr ? 'معطل' : 'Off'}
                        </Badge>
                      </div>
                      <div className="flex flex-wrap items-center justify-between gap-2">
                        <div className="flex flex-wrap items-center gap-1.5 text-xs text-[var(--mf-text-secondary)]">
                          <Badge variant={roleBadgeVariant(r.role)}>
                            {roleLabel(r.role)} #{r.priority}
                          </Badge>
                          <span>
                            {r.userDailyLimit}/d · RPM {r.rpm} · ${r.globalDailyBudgetUsd}/d
                          </span>
                        </div>
                        <Button
                          variant="outline"
                          size="sm"
                          onClick={() => setRoute({ ...r })}
                        >
                          <Edit2 className="h-3.5 w-3.5" />
                          <span>{isAr ? 'تعديل' : 'Edit'}</span>
                        </Button>
                      </div>
                    </div>
                  );
                })
              )}
            </div>

            {/* Desktop table */}
            <div className="hidden md:block overflow-x-auto">
              <table className={tableClasses.table}>
                <thead className={tableClasses.thead}>
                  <tr>
                    <th className="px-5 py-3 text-start">{isAr ? 'الخطة / الميزة' : 'Plan / Feature'}</th>
                    <th className="px-5 py-3 text-start">{isAr ? 'الدور / الأولوية' : 'Role / Priority'}</th>
                    <th className="px-5 py-3 text-start">{isAr ? 'الموديل / المفتاح' : 'Model / Credential'}</th>
                    <th className="px-5 py-3 text-start">{isAr ? 'الحدود' : 'Limits'}</th>
                    <th className="px-5 py-3 text-start">{isAr ? 'الحالة' : 'Status'}</th>
                    <th className="px-5 py-3 text-end">{isAr ? 'إجراء' : 'Action'}</th>
                  </tr>
                </thead>
                <tbody className={tableClasses.tbody}>
                  {config.routes.length === 0 ? (
                    <tr>
                      <td colSpan={6} className="px-5 py-8 text-center text-sm text-zinc-400">
                        {isAr ? 'لا توجد مسارات مضافة بعد.' : 'No routes configured yet.'}
                      </td>
                    </tr>
                  ) : (
                    config.routes.map((r) => {
                      const modelName =
                        config.models.find((m) => m.id === r.modelId)?.providerModelId ??
                        `#${r.modelId}`;
                      const credName =
                        config.credentials.find((c) => c.id === r.credentialId)?.name ??
                        `#${r.credentialId}`;
                      return (
                        <tr key={r.id} className="hover:bg-zinc-50/60 dark:hover:bg-[var(--mf-hover)]">
                          <td className="px-5 py-3.5 whitespace-nowrap">
                            <div className="font-semibold text-[var(--mf-text-primary)]">{r.planId}</div>
                            <div className="text-xs text-zinc-400">{featureLabel(r.feature)}</div>
                          </td>
                          <td className="px-5 py-3.5 whitespace-nowrap">
                            <Badge variant={roleBadgeVariant(r.role)}>
                              {roleLabel(r.role)} #{r.priority}
                            </Badge>
                          </td>
                          <td className="px-5 py-3.5 whitespace-nowrap">
                            <div className="font-mono text-xs font-semibold text-[var(--mf-text-primary)]">
                              {modelName}
                            </div>
                            <div className="text-xs text-zinc-400">{credName}</div>
                          </td>
                          <td className="px-5 py-3.5 text-xs text-zinc-600 dark:text-zinc-300 whitespace-nowrap">
                            <div>
                              {r.userDailyLimit}/d · {r.userMonthlyLimit}/m · ${r.globalDailyBudgetUsd}/d
                            </div>
                            <div className="text-zinc-400">
                              RPM {r.rpm} · RPD {r.rpd} · TPM {r.tpm.toLocaleString()}
                            </div>
                          </td>
                          <td className="px-5 py-3.5">
                            <Badge variant={r.isEnabled ? 'success' : 'default'}>
                              {r.isEnabled ? (isAr ? 'مفعل' : 'On') : isAr ? 'معطل' : 'Off'}
                            </Badge>
                          </td>
                          <td className="px-5 py-3.5 text-end">
                            <Button
                              variant="outline"
                              size="sm"
                              onClick={() => setRoute({ ...r })}
                            >
                              <Edit2 className="h-3.5 w-3.5" />
                              <span>{isAr ? 'تعديل' : 'Edit'}</span>
                            </Button>
                          </td>
                        </tr>
                      );
                    })
                  )}
                </tbody>
              </table>
            </div>
          </Card>
        </div>
      )}
    </div>
  );
};
