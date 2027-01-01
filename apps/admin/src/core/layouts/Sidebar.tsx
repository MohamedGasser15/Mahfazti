import React, { useState, useEffect, useMemo } from 'react';
import { NavLink, useLocation, useNavigate } from 'react-router-dom';
import {
  LayoutDashboard,
  Users,
  Layers,
  ArrowLeftRight,
  LogOut,
  CreditCard,
  Bell,
  ChevronDown,
  Activity,
  PanelLeftClose,
  PanelLeftOpen,
} from 'lucide-react';
import { useAuth } from '../../features/auth/context/AuthContext';
import { useLocale } from '../context/LocaleContext';
import { MahfaztiLogo } from '../components/ui/MahfaztiLogo';

interface SidebarProps {
  isOpen: boolean;
  onClose?: () => void;
}

interface NavChild {
  label: string;
  path: string;
  badge?: string;
}

interface NavGroup {
  id: string;
  label: string;
  icon: React.ElementType;
  children: NavChild[];
}

const STORAGE_COLLAPSED_KEY = 'mahfazti_sidebar_collapsed';
const STORAGE_GROUPS_KEY = 'mahfazti_sidebar_groups';

const DEFAULT_GROUPS: Record<string, boolean> = {
  finance: true,
  users: true,
  monetization: true,
  engagement: true,
  system: true,
  dev_ops: true,
};

export const Sidebar: React.FC<SidebarProps> = ({ isOpen, onClose }) => {
  const { logout, user } = useAuth();
  const { dir, t, isAr } = useLocale();
  const navigate = useNavigate();
  const location = useLocation();

  const [isCollapsed, setIsCollapsed] = useState<boolean>(() => {
    try {
      return localStorage.getItem(STORAGE_COLLAPSED_KEY) === 'true';
    } catch {
      return false;
    }
  });

  const [expandedGroups, setExpandedGroups] = useState<Record<string, boolean>>(() => {
    try {
      const saved = localStorage.getItem(STORAGE_GROUPS_KEY);
      return saved ? { ...DEFAULT_GROUPS, ...JSON.parse(saved) } : DEFAULT_GROUPS;
    } catch {
      return DEFAULT_GROUPS;
    }
  });

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_COLLAPSED_KEY, String(isCollapsed));
    } catch {
      // ignore storage errors
    }
  }, [isCollapsed]);

  useEffect(() => {
    try {
      localStorage.setItem(STORAGE_GROUPS_KEY, JSON.stringify(expandedGroups));
    } catch {
      // ignore storage errors
    }
  }, [expandedGroups]);

  const navGroups: NavGroup[] = useMemo(
    () => [
      {
        id: 'finance',
        label: t.sidebar.groups.finance.label,
        icon: ArrowLeftRight,
        children: [
          { label: t.sidebar.groups.finance.transactions, path: '/transactions' },
          { label: t.sidebar.groups.finance.currencies, path: '/currencies' },
        ],
      },
      {
        id: 'users',
        label: t.sidebar.groups.users.label,
        icon: Users,
        children: [
          { label: t.sidebar.groups.users.directory, path: '/users' },
          { label: t.sidebar.groups.users.roles, path: '/roles' },
        ],
      },
      {
        id: 'monetization',
        label: t.sidebar.groups.monetization.label,
        icon: CreditCard,
        children: [
          { label: t.sidebar.groups.monetization.subscriptions, path: '/subscriptions' },
          { label: t.sidebar.groups.monetization.plans, path: '/plans' },
          { label: t.sidebar.groups.monetization.payments, path: '/payments' },
          { label: t.sidebar.groups.monetization.promoCodes, path: '/promo-codes' },
        ],
      },
      {
        id: 'engagement',
        label: t.sidebar.groups.engagement.label,
        icon: Bell,
        children: [
          { label: t.sidebar.groups.engagement.notifications, path: '/notifications' },
          { label: t.sidebar.groups.engagement.support, path: '/support', badge: isAr ? '3 مفتوحة' : '3 Open' },
        ],
      },
      {
        id: 'system',
        label: t.sidebar.groups.system.label,
        icon: Layers,
        children: [
          { label: t.sidebar.groups.system.aiLogs, path: '/ai-logs' },
          { label: t.sidebar.groups.system.categories, path: '/categories' },
          { label: t.sidebar.groups.system.auditLogs, path: '/audit-logs' },
        ],
      },
      {
        id: 'dev_ops',
        label: t.sidebar.groups.devOps.label,
        icon: Activity,
        children: [
          { label: t.sidebar.groups.devOps.webhooks, path: '/webhooks' },
          { label: t.sidebar.groups.devOps.health, path: '/health' },
          { label: t.sidebar.groups.devOps.settings, path: '/settings' },
        ],
      },
    ],
    [t, isAr]
  );

  useEffect(() => {
    navGroups.forEach((group) => {
      if (
        group.children.some(
          (child) =>
            location.pathname === child.path ||
            (child.path !== '/' && location.pathname.startsWith(child.path))
        )
      ) {
        setExpandedGroups((prev) => (prev[group.id] ? prev : { ...prev, [group.id]: true }));
      }
    });
  }, [location.pathname, navGroups]);

  const toggleGroup = (id: string) => {
    setExpandedGroups((prev) => ({ ...prev, [id]: !prev[id] }));
  };

  const handleNavClick = () => {
    if (onClose && window.innerWidth < 1024) {
      onClose();
    }
  };

  const handleLogout = async () => {
    await logout();
    navigate('/login');
  };

  const handleGroupClick = (group: NavGroup) => {
    if (isCollapsed) {
      navigate(group.children[0].path);
      handleNavClick();
      return;
    }
    toggleGroup(group.id);
  };

  return (
    <>
      {isOpen && (
        <div
          className="fixed inset-0 z-40 bg-black/60 backdrop-blur-xs lg:hidden"
          onClick={onClose}
        />
      )}

      <aside
        className={`fixed top-0 z-50 flex h-screen max-h-screen shrink-0 flex-col overflow-hidden bg-[var(--mf-nav)] text-[var(--mf-text-primary)] transition-[width,transform] duration-200 lg:sticky lg:top-0 lg:translate-x-0 select-none ${
          isCollapsed ? 'w-64 lg:w-[72px]' : 'w-64 lg:w-[276px] 2xl:w-[288px]'
        } ${
          dir === 'rtl'
            ? 'right-0 border-l border-[var(--mf-border)]'
            : 'left-0 border-r border-[var(--mf-border)]'
        } ${
          isOpen
            ? 'translate-x-0'
            : dir === 'rtl'
            ? 'translate-x-full lg:translate-x-0'
            : '-translate-x-full lg:translate-x-0'
        }`}
      >
        {/* Tier 1: Brand Header + Collapse Toggle */}
        <div
          className={`shrink-0 flex h-16 items-center border-b border-[var(--mf-border)] ${
            isCollapsed ? 'justify-center px-2 lg:px-0' : 'justify-between px-4'
          }`}
        >
          <div className={`flex items-center gap-2.5 min-w-0 ${isCollapsed ? 'lg:justify-center' : ''}`}>
            <MahfaztiLogo size={32} className="shrink-0" />
            <div className={`min-w-0 text-start ${isCollapsed ? 'lg:hidden' : ''}`}>
              <span className="block text-sm font-bold text-black dark:text-white truncate leading-tight">
                {t.sidebar.workspaceTitle}
              </span>
              <span className="block text-[10px] text-zinc-500 dark:text-zinc-400 truncate">
                {t.sidebar.workspaceSubtitle}
              </span>
            </div>
          </div>

          <button
            type="button"
            onClick={() => setIsCollapsed((prev) => !prev)}
            title={isCollapsed ? 'Expand sidebar' : 'Collapse sidebar'}
            aria-label={isCollapsed ? 'Expand sidebar' : 'Collapse sidebar'}
            className={`hidden lg:flex h-7 w-7 shrink-0 items-center justify-center rounded-lg border border-zinc-200 dark:border-[#27272A] text-zinc-500 hover:text-black dark:hover:text-white hover:bg-zinc-100 dark:hover:bg-[#141418] transition-colors cursor-pointer ${
              isCollapsed ? 'absolute top-4.5 ' + (dir === 'rtl' ? '-left-3.5' : '-right-3.5') + ' bg-white dark:bg-[#141418] shadow-xs z-10' : ''
            }`}
          >
            {isCollapsed ? (
              <PanelLeftOpen className={`h-3.5 w-3.5 ${dir === 'rtl' ? 'rotate-180' : ''}`} />
            ) : (
              <PanelLeftClose className={`h-3.5 w-3.5 ${dir === 'rtl' ? 'rotate-180' : ''}`} />
            )}
          </button>
        </div>

        {/* Tier 2: Navigation */}
        <div className={`flex-1 min-h-0 overflow-y-auto overscroll-y-contain space-y-2 ${isCollapsed ? 'p-3 lg:px-2.5' : 'p-3.5'}`}>
          <NavLink
            to="/"
            end
            title={t.sidebar.overview}
            onClick={handleNavClick}
            className={({ isActive }) =>
              `group flex items-center rounded-lg py-2.5 text-sm font-semibold select-none cursor-pointer transition-colors border ${
                isCollapsed ? 'lg:justify-center lg:px-0 px-3 gap-3' : 'px-3 gap-3'
              } ${
                isActive
                  ? 'bg-black text-white border-black dark:bg-[#141418] dark:text-white dark:border-[#27272A]'
                  : 'border-transparent text-zinc-600 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-[#141418] hover:text-black dark:hover:text-white'
              }`
            }
          >
            <LayoutDashboard className="h-[18px] w-[18px] shrink-0" />
            <span className={`truncate ${isCollapsed ? 'lg:hidden' : ''}`}>{t.sidebar.overview}</span>
          </NavLink>

          <div className={`pt-4 pb-1 ${isCollapsed ? 'lg:hidden' : ''}`}>
            <p className="px-3 text-[11px] font-semibold uppercase tracking-wider text-zinc-500 dark:text-zinc-400 text-start">
              {t.sidebar.modulesTitle}
            </p>
          </div>

          {navGroups.map((group) => {
            const Icon = group.icon;
            const isExpanded = !!expandedGroups[group.id];
            const isAnyChildActive = group.children.some(
              (child) =>
                location.pathname === child.path ||
                (child.path !== '/' && location.pathname.startsWith(child.path))
            );

            return (
              <div key={group.id} className="space-y-1">
                <button
                  type="button"
                  title={group.label}
                  onClick={() => handleGroupClick(group)}
                  className={`group flex w-full items-center rounded-lg py-2.5 text-sm font-semibold select-none cursor-pointer transition-colors border ${
                    isCollapsed ? 'lg:justify-center lg:px-0 px-3 justify-between' : 'px-3 justify-between'
                  } ${
                    isAnyChildActive
                      ? isCollapsed
                        ? 'text-black dark:text-white border-transparent lg:bg-zinc-100 lg:dark:bg-[#141418] lg:border-zinc-200 lg:dark:border-[#27272A]'
                        : 'text-black dark:text-white border-transparent'
                      : 'border-transparent text-zinc-600 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-[#141418] hover:text-black dark:hover:text-white'
                  }`}
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <Icon
                      className={`h-[18px] w-[18px] shrink-0 ${
                        isAnyChildActive
                          ? 'text-black dark:text-white'
                          : 'text-zinc-400 dark:text-zinc-500 group-hover:text-black dark:group-hover:text-white'
                      }`}
                    />
                    <span className={`truncate ${isCollapsed ? 'lg:hidden' : ''}`}>{group.label}</span>
                  </div>
                  <ChevronDown
                    className={`h-4 w-4 shrink-0 text-zinc-400 transition-transform duration-150 ${
                      isCollapsed ? 'lg:hidden' : ''
                    } ${
                      isExpanded
                        ? 'rotate-0'
                        : dir === 'rtl'
                        ? 'rotate-90 opacity-60'
                        : '-rotate-90 opacity-60'
                    }`}
                  />
                </button>

                {isExpanded && (
                  <div
                    className={`relative space-y-1 py-1 ${isCollapsed ? 'lg:hidden' : ''} ${
                      dir === 'rtl'
                        ? 'mr-4 pr-3 before:absolute before:right-0 before:top-1 before:bottom-1 before:w-[1px] before:bg-zinc-200 dark:before:bg-[#27272A]'
                        : 'ml-4 pl-3 before:absolute before:left-0 before:top-1 before:bottom-1 before:w-[1px] before:bg-zinc-200 dark:before:bg-[#27272A]'
                    }`}
                  >
                    {group.children.map((child) => (
                      <NavLink
                        key={child.path}
                        to={child.path}
                        onClick={handleNavClick}
                        className={({ isActive }) =>
                          `flex items-center justify-between rounded-lg px-2.5 py-2 text-[13.5px] select-none cursor-pointer transition-colors ${
                            isActive
                              ? 'bg-white text-[#212121] font-semibold border border-[#BDBDBD] shadow-2xs dark:bg-[#141418] dark:text-white dark:border-[#27272A]'
                              : 'border border-transparent text-[var(--mf-text-secondary)] font-medium hover:bg-[var(--mf-hover)] hover:text-[var(--mf-text-primary)]'
                          }`
                        }
                      >
                        {({ isActive }) => (
                          <>
                            <span className="truncate">{child.label}</span>
                            {child.badge && (
                              <span
                                className={`text-[11px] font-mono font-semibold px-1.5 py-0.5 rounded ${
                                  isActive
                                    ? 'bg-black text-white dark:bg-white dark:text-black'
                                    : 'bg-zinc-100 text-zinc-600 dark:bg-zinc-900 dark:text-zinc-300'
                                }`}
                              >
                                {child.badge}
                              </span>
                            )}
                          </>
                        )}
                      </NavLink>
                    ))}
                  </div>
                )}
              </div>
            );
          })}
        </div>

        {/* Tier 3: Compact Administrator Footer */}
        <div className={`shrink-0 border-t border-[var(--mf-border)] ${isCollapsed ? 'p-3 lg:p-2' : 'p-3'}`}>
          <div
            className={`flex items-center rounded-xl bg-[var(--mf-surface)] border border-[var(--mf-border)] ${
              isCollapsed ? 'p-2.5 justify-between lg:flex-col lg:gap-2 lg:p-2' : 'p-2.5 justify-between gap-2'
            }`}
          >
            <div className="flex items-center gap-2.5 min-w-0">
              <div className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg bg-black text-white dark:bg-white dark:text-black text-xs font-bold">
                {user?.fullName?.charAt(0) || 'M'}
              </div>
              <div className={`min-w-0 text-start ${isCollapsed ? 'lg:hidden' : ''}`}>
                <p className="truncate text-xs font-bold text-black dark:text-white leading-tight">
                  {user?.fullName || 'Mohamed Gasser'}
                </p>
                <p className="truncate text-[10px] text-zinc-500 dark:text-zinc-400 font-mono">
                  {user?.email || 'admin@mahfazti.app'}
                </p>
              </div>
            </div>

            <button
              type="button"
              onClick={handleLogout}
              title={t.sidebar.signOutTooltip}
              aria-label={t.sidebar.signOutTooltip}
              className="flex h-7 w-7 shrink-0 items-center justify-center rounded-lg text-zinc-400 hover:text-[#D32F2F] hover:bg-[#D32F2F]/10 transition-colors cursor-pointer"
            >
              <LogOut className={`h-3.5 w-3.5 ${dir === 'rtl' ? 'rotate-180' : ''}`} />
            </button>
          </div>
        </div>
      </aside>
    </>
  );
};
