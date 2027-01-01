import React, { useEffect, useRef, useState } from 'react';
import { useLocation, useNavigate } from 'react-router-dom';
import {
  Menu,
  Bell,
  Search,
  Sun,
  Moon,
  ChevronRight,
  Command,
  Languages,
  LogOut,
  Settings,
  X,
} from 'lucide-react';
import { useAuth } from '../../features/auth/context/AuthContext';
import { useTheme } from '../context/ThemeContext';
import { useLocale } from '../context/LocaleContext';

interface NavbarProps {
  onToggleSidebar: () => void;
}

export const Navbar: React.FC<NavbarProps> = ({ onToggleSidebar }) => {
  const { user, logout } = useAuth();
  const { theme, toggleTheme } = useTheme();
  const { locale, dir, toggleLocale, t } = useLocale();
  const location = useLocation();
  const navigate = useNavigate();

  const searchInputRef = useRef<HTMLInputElement>(null);
  const mobileSearchRef = useRef<HTMLInputElement>(null);
  const profileRef = useRef<HTMLDivElement>(null);

  const [searchQuery, setSearchQuery] = useState('');
  const [mobileSearchOpen, setMobileSearchOpen] = useState(false);
  const [profileOpen, setProfileOpen] = useState(false);

  const currentRoute = t.navbar.routes[location.pathname] || {
    section: t.sidebar.workspaceTitle,
    title:
      location.pathname.replace('/', '').replace('-', ' ') ||
      t.navbar.routes['/']?.title ||
      'Dashboard',
  };

  useEffect(() => {
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') {
        e.preventDefault();
        if (window.innerWidth < 768) {
          setMobileSearchOpen(true);
          requestAnimationFrame(() => mobileSearchRef.current?.focus());
        } else {
          searchInputRef.current?.focus();
        }
      }
      if (e.key === 'Escape') {
        setProfileOpen(false);
        setMobileSearchOpen(false);
      }
    };
    window.addEventListener('keydown', onKeyDown);
    return () => window.removeEventListener('keydown', onKeyDown);
  }, []);

  useEffect(() => {
    const onClickOutside = (e: MouseEvent) => {
      if (profileRef.current && !profileRef.current.contains(e.target as Node)) {
        setProfileOpen(false);
      }
    };
    document.addEventListener('mousedown', onClickOutside);
    return () => document.removeEventListener('mousedown', onClickOutside);
  }, []);

  const handleLogout = async () => {
    setProfileOpen(false);
    await logout();
    navigate('/login');
  };

  return (
    <header className="sticky top-0 z-30 w-full shrink-0 border-b border-[var(--mf-border)] bg-[var(--mf-nav)]/95 backdrop-blur-md transition-colors">
      <div className="flex h-16 items-center justify-between gap-2 px-4 sm:px-6 lg:px-8">
        {/* Start: Mobile menu + Breadcrumbs */}
        <div className="flex items-center gap-2.5 sm:gap-3 min-w-0">
          <button
            type="button"
            onClick={onToggleSidebar}
            aria-label="Toggle navigation sidebar"
            className="flex h-9 w-9 shrink-0 items-center justify-center rounded-lg border border-zinc-200 dark:border-[#27272A] bg-zinc-50 dark:bg-[#141418] text-zinc-700 dark:text-zinc-300 lg:hidden cursor-pointer hover:bg-zinc-100 dark:hover:bg-[#1C1C22] transition-colors"
          >
            <Menu className="h-4 w-4" />
          </button>

          <div className="flex items-center gap-1.5 text-xs font-medium text-zinc-500 dark:text-zinc-400 min-w-0">
            <span className="hidden sm:inline truncate text-zinc-400 dark:text-zinc-500">
              {currentRoute.section}
            </span>
            <ChevronRight
              className={`hidden sm:inline h-3.5 w-3.5 shrink-0 text-zinc-300 dark:text-zinc-700 ${
                dir === 'rtl' ? 'rotate-180' : ''
              }`}
            />
            <span className="font-bold text-black dark:text-white truncate">
              {currentRoute.title}
            </span>
          </div>
        </div>

        {/* End: Adaptive Search + Controls + Profile Menu */}
        <div className="flex items-center gap-1.5 sm:gap-2 shrink-0">
          {/* Desktop & Medium Search */}
          <div className="relative hidden md:flex items-center w-52 lg:w-80 xl:w-96">
            <Search
              className={`absolute top-1/2 -translate-y-1/2 h-4 w-4 text-zinc-400 dark:text-zinc-500 pointer-events-none ${
                dir === 'rtl' ? 'right-3' : 'left-3'
              }`}
            />
            <input
              ref={searchInputRef}
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder={t.navbar.searchPlaceholder}
              className={`h-10 w-full rounded-lg border border-[var(--mf-border)] bg-[var(--mf-surface)] py-2 text-[13px] text-[var(--mf-text-primary)] placeholder:text-[var(--mf-text-muted)] focus:border-[var(--mf-focus)] focus:outline-none transition-colors ${
                dir === 'rtl' ? 'pr-9 pl-12 text-right' : 'pl-9 pr-12 text-left'
              }`}
            />
            <div
              className={`hidden lg:flex absolute top-1/2 -translate-y-1/2 items-center gap-0.5 rounded px-1.5 py-0.5 bg-zinc-200/60 dark:bg-[#1C1C22] border border-zinc-300/60 dark:border-[#27272A] text-[10px] font-mono text-zinc-500 dark:text-zinc-300 pointer-events-none ${
                dir === 'rtl' ? 'left-2' : 'right-2'
              }`}
            >
              <Command className="h-2.5 w-2.5" />
              <span>{t.navbar.searchShortcut}</span>
            </div>
          </div>

          {/* Mobile Search Trigger */}
          <button
            type="button"
            onClick={() => {
              setMobileSearchOpen((prev) => !prev);
              requestAnimationFrame(() => mobileSearchRef.current?.focus());
            }}
            aria-label="Search"
            className="flex md:hidden h-10 w-10 shrink-0 items-center justify-center rounded-lg border border-zinc-200 dark:border-[#27272A] bg-zinc-50 dark:bg-[#141418] text-zinc-700 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-[#1C1C22] cursor-pointer transition-colors"
          >
            <Search className="h-4 w-4" />
          </button>

          {/* Language Toggle */}
          <button
            type="button"
            onClick={toggleLocale}
            title={t.common.switchLanguage}
            aria-label="Toggle language"
            className="flex h-10 items-center gap-1.5 px-3 rounded-lg border border-[var(--mf-border)] bg-[var(--mf-surface)] text-[var(--mf-text-primary)] hover:bg-[var(--mf-hover)] transition-colors cursor-pointer text-[13px] font-semibold"
          >
            <Languages className="h-4 w-4" />
            <span className="font-mono text-xs font-bold">
              {locale === 'en' ? 'AR' : 'EN'}
            </span>
          </button>

          {/* Theme Toggle */}
          <button
            type="button"
            onClick={toggleTheme}
            title={theme === 'dark' ? t.common.lightMode : t.common.darkMode}
            aria-label={t.common.toggleTheme}
            className="flex h-10 w-10 shrink-0 items-center justify-center rounded-lg border border-[var(--mf-border)] bg-[var(--mf-surface)] text-[var(--mf-text-primary)] hover:bg-[var(--mf-hover)] transition-colors cursor-pointer"
          >
            {theme === 'dark' ? <Sun className="h-4 w-4" /> : <Moon className="h-4 w-4" />}
          </button>

          {/* Notifications */}
          <button
            type="button"
            onClick={() => navigate('/notifications')}
            title={t.navbar.notificationsTooltip}
            aria-label={t.navbar.notificationsTooltip}
            className="relative flex h-10 w-10 shrink-0 items-center justify-center rounded-lg border border-[var(--mf-border)] bg-[var(--mf-surface)] text-[var(--mf-text-primary)] hover:bg-[var(--mf-hover)] transition-colors cursor-pointer"
          >
            <Bell className="h-4 w-4" />
            <span
              className={`absolute top-2.5 h-1.5 w-1.5 rounded-full bg-[#2962FF] ${
                dir === 'rtl' ? 'left-2.5' : 'right-2.5'
              }`}
            />
          </button>

          {/* Profile Menu */}
          <div className="relative" ref={profileRef}>
            <button
              type="button"
              onClick={() => setProfileOpen((prev) => !prev)}
              aria-expanded={profileOpen}
              aria-haspopup="menu"
              className={`flex items-center gap-2 rounded-lg border border-[var(--mf-border)] bg-[var(--mf-surface)] hover:bg-[var(--mf-hover)] py-1 cursor-pointer transition-colors ${
                dir === 'rtl' ? 'pr-1 pl-1 lg:pl-3' : 'pl-1 pr-1 lg:pr-3'
              }`}
            >
              <div className="flex h-7 w-7 items-center justify-center rounded-md bg-black text-white dark:bg-white dark:text-black text-xs font-bold shrink-0">
                {user?.fullName?.charAt(0) || 'M'}
              </div>
              <div className="hidden lg:block text-start max-w-[140px]">
                <span className="block text-xs font-bold text-black dark:text-white leading-tight truncate">
                  {user?.fullName || 'Mohamed Gasser'}
                </span>
                <span className="block text-[10px] text-zinc-500 dark:text-zinc-400 font-mono truncate">
                  {t.navbar.superAdmin}
                </span>
              </div>
            </button>

            {profileOpen && (
              <div
                role="menu"
                className={`absolute top-full mt-2 w-56 rounded-xl border border-zinc-200 dark:border-[#27272A] bg-white dark:bg-[#141418] p-1.5 shadow-lg z-50 ${
                  dir === 'rtl' ? 'left-0' : 'right-0'
                }`}
              >
                <div className="border-b border-zinc-200 dark:border-[#27272A] px-2.5 py-2 mb-1">
                  <p className="text-xs font-bold text-black dark:text-white truncate">
                    {user?.fullName || 'Mohamed Gasser'}
                  </p>
                  <p className="text-[11px] text-zinc-500 dark:text-zinc-400 font-mono truncate">
                    {user?.email || 'admin@mahfazti.app'}
                  </p>
                </div>
                <button
                  type="button"
                  role="menuitem"
                  onClick={() => {
                    setProfileOpen(false);
                    navigate('/settings');
                  }}
                  className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-xs font-medium text-zinc-700 dark:text-zinc-300 hover:bg-zinc-100 dark:hover:bg-[#1C1C22] cursor-pointer transition-colors"
                >
                  <Settings className="h-3.5 w-3.5" />
                  <span>{t.sidebar.groups.devOps.settings}</span>
                </button>
                <button
                  type="button"
                  role="menuitem"
                  onClick={handleLogout}
                  className="flex w-full items-center gap-2 rounded-lg px-2.5 py-2 text-xs font-medium text-[#D32F2F] dark:text-[#EF5350] hover:bg-[#D32F2F]/10 cursor-pointer transition-colors"
                >
                  <LogOut className={`h-3.5 w-3.5 ${dir === 'rtl' ? 'rotate-180' : ''}`} />
                  <span>{t.sidebar.signOutTooltip}</span>
                </button>
              </div>
            )}
          </div>
        </div>
      </div>

      {/* Expandable Mobile Search Row */}
      {mobileSearchOpen && (
        <div className="flex items-center gap-2 border-t border-zinc-200 dark:border-[#27272A] px-4 py-2.5 md:hidden bg-white dark:bg-[#000000]">
          <div className="relative flex-1 min-w-0">
            <Search className="pointer-events-none absolute top-1/2 start-3 h-3.5 w-3.5 -translate-y-1/2 text-zinc-400" />
            <input
              ref={mobileSearchRef}
              type="text"
              value={searchQuery}
              onChange={(e) => setSearchQuery(e.target.value)}
              placeholder={t.navbar.searchPlaceholder}
              className="w-full rounded-lg border border-zinc-200 dark:border-[#27272A] bg-zinc-50 dark:bg-[#141418] py-2 ps-9 pe-3 text-xs text-black dark:text-white placeholder:text-zinc-400 focus:border-black dark:focus:border-white focus:outline-none"
            />
          </div>
          <button
            type="button"
            onClick={() => setMobileSearchOpen(false)}
            aria-label="Close search"
            className="flex h-8 w-8 shrink-0 items-center justify-center rounded-lg border border-zinc-200 dark:border-[#27272A] text-zinc-500 hover:text-black dark:hover:text-white cursor-pointer"
          >
            <X className="h-3.5 w-3.5" />
          </button>
        </div>
      )}
    </header>
  );
};
