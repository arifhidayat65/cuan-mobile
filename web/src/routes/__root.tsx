import { createRootRoute, Link, Outlet } from '@tanstack/react-router';
import {
  Bot,
  HandCoins,
  History,
  LayoutDashboard,
  LayoutGrid,
  Moon,
  PiggyBank,
  Receipt,
  Repeat,
  Sun,
  Target,
  User,
  Wallet,
  X,
} from 'lucide-react';
import { lazy, useState } from 'react';
import { useTranslation } from 'react-i18next';
import { Footer } from '@/components/footer';
import { NotFound } from '@/components/not-found';
import { RootErrorFallback } from '@/components/root-error-fallback';
import { authClient } from '@/core/http';
import { useTheme } from '@/core/theme-context';

const TanStackRouterDevtools = import.meta.env.PROD
  ? () => null // Render nothing in production
  : lazy(() =>
      import('@tanstack/router-devtools').then(res => ({
        default: res.TanStackRouterDevtools,
      })),
    );

export const Route = createRootRoute({
  notFoundComponent: NotFound,
  errorComponent: RootErrorFallback,
  component: function RootComponent() {
    const { data: session } = authClient.useSession();
    const showNav = !!session;
    const { resolvedTheme, setTheme } = useTheme();
    const { t } = useTranslation();
    const [moreOpen, setMoreOpen] = useState(false);

    const navItems: {
      to: string;
      icon: React.ComponentType<{
        size?: number | string;
        strokeWidth?: number | string;
        className?: string;
      }>;
      label: string;
      isPrimary?: boolean;
    }[] = [
      { to: '/', icon: LayoutDashboard, label: t('nav.dashboard') },
      { to: '/transactions', icon: History, label: t('nav.activity') },
      { to: '/chat', icon: Bot, label: t('nav.assistant'), isPrimary: true },
      { to: '/accounts', icon: Wallet, label: t('nav.accounts') },
      { to: '/budgets', icon: PiggyBank, label: t('nav.budgets') },
      { to: '/recurring', icon: Repeat, label: t('nav.recurring') },
      { to: '/savings-goals', icon: Target, label: t('nav.savingsGoals') },
      { to: '/debts', icon: HandCoins, label: t('nav.debts') },
      { to: '/split-bill', icon: Receipt, label: t('nav.splitBill') },
      { to: '/profile', icon: User, label: t('nav.profile') },
    ];

    // Mobile: 5 items max (Dashboard, Activity, AI center, Budgets, More)
    const mobilePrimary = [
      navItems[0], // Dashboard
      navItems[1], // Activity
      navItems[2], // AI (primary)
      navItems[4], // Budgets
    ];
    const mobileMore = [
      navItems[3], // Accounts
      navItems[5], // Recurring
      navItems[6], // Savings Goals
      navItems[7], // Debts
      navItems[8], // Split Bill
      navItems[9], // Profile
    ];

    return (
      <div className="flex flex-col lg:flex-row h-dvh overflow-hidden bg-background text-foreground lg:p-2 lg:gap-2">
        <a href="#main-content" className="skip-link">
          {t('common.skipToContent')}
        </a>

        {/* Desktop sidebar - Borderless rail on canvas */}
        {showNav && (
          <aside className="hidden lg:flex flex-col w-60 shrink-0 bg-transparent text-sidebar-foreground z-10 select-none py-1">
            <div className="px-6 pt-7 pb-6 flex items-center gap-3">
              <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-primary/10 border border-primary/25 text-primary shadow-sm">
                <Bot size={18} strokeWidth={2} />
              </div>
              <span className="font-serif logo-weight text-xl tracking-tight text-foreground">
                Cuan
              </span>
            </div>
            <nav aria-label={t('a11y.mainNav')} className="flex-1 px-3 py-2 flex flex-col gap-1.5">
              {navItems.map(({ to, icon: Icon, label }) => (
                <Link
                  key={to}
                  to={to}
                  className="group relative flex items-center gap-3 px-3.5 py-2.5 rounded-lg text-sm font-medium text-muted-foreground transition-all duration-150 hover:bg-muted/70 hover:text-foreground [&.active]:bg-primary/12 [&.active]:text-primary [&.active]:font-semibold"
                  activeProps={{ className: 'active' }}
                >
                  <span className="hidden group-[.active]:block absolute left-0 top-1.5 bottom-1.5 w-1 rounded-r bg-primary" />
                  <Icon
                    size={18}
                    strokeWidth={1.8}
                    className="transition-transform group-hover:scale-105 shrink-0"
                  />
                  <span>{label}</span>
                </Link>
              ))}
            </nav>
            <div className="px-5 py-3 border-t border-border/40 flex items-center justify-between mt-auto">
              <span className="text-[11px] font-semibold text-muted-foreground uppercase tracking-wider">
                {t('profile.theme')}
              </span>
              <button
                type="button"
                onClick={() => setTheme(resolvedTheme === 'dark' ? 'light' : 'dark')}
                className="flex items-center justify-center p-2 rounded-lg text-muted-foreground hover:text-foreground hover:bg-muted transition-all cursor-pointer active:scale-95"
                title={`Switch to ${resolvedTheme === 'dark' ? t('nav.themeLight') : t('nav.themeDark')}`}
              >
                {resolvedTheme === 'dark' ? <Sun size={17} /> : <Moon size={17} />}
              </button>
            </div>
          </aside>
        )}

        {/* Inset Content / Workspace area */}
        <div
          className={`flex-1 flex flex-col min-h-0 overflow-hidden ${
            showNav
              ? 'lg:rounded-2xl lg:border lg:border-border bg-workspace text-foreground shadow-sm card-inner-highlight'
              : 'bg-background'
          }`}
        >
          <main
            id="main-content"
            className="flex-1 flex flex-col min-h-0 overflow-hidden relative z-0"
          >
            <Outlet />
          </main>

          {showNav && <Footer />}

          {/* Mobile bottom nav - Floating Dock (5 items max) */}
          {showNav && (
            <>
              <div className="lg:hidden fixed bottom-6 left-0 right-0 z-50 flex justify-center pointer-events-none px-4">
                <nav
                  aria-label={t('a11y.mobileNav')}
                  className="pointer-events-auto bg-card/95 backdrop-blur-2xl border border-border shadow-2xl flex justify-between items-center px-3 py-2 rounded-full w-full max-w-[340px] relative card-inner-highlight"
                >
                  {mobilePrimary.slice(0, 2).map(({ to, icon: Icon, label }) => (
                    <Link
                      key={to}
                      to={to}
                      className="flex flex-col items-center justify-center px-2 pt-2 pb-1.5 transition-all active:scale-95 flex-1 relative min-w-0 rounded-2xl text-muted-foreground hover:text-foreground"
                    >
                      {({ isActive }) => (
                        <>
                          {isActive && (
                            <div className="absolute inset-0 bg-primary/10 rounded-2xl z-0" />
                          )}
                          <Icon
                            size={22}
                            strokeWidth={2}
                            className={`relative z-10 transition-transform ${
                              isActive ? 'text-primary scale-110' : ''
                            }`}
                          />
                          <span
                            className={`relative z-10 text-[10px] font-medium mt-0.5 leading-none ${
                              isActive ? 'text-primary' : ''
                            }`}
                          >
                            {label}
                          </span>
                        </>
                      )}
                    </Link>
                  ))}

                  {/* AI Center Button — context-aware: protrudes as shortcut when
                      inactive, sits flush as regular tab when active */}
                  {(() => {
                    const ai = mobilePrimary[2];
                    const Icon = ai.icon;
                    return (
                      <Link
                        key={ai.to}
                        to={ai.to}
                        aria-label={ai.label}
                        className="flex flex-col items-center justify-center transition-all active:scale-95 flex-none text-primary-foreground"
                      >
                        {({ isActive }) => (
                          <>
                            <span
                              className={`flex items-center justify-center rounded-full transition-all ${
                                isActive
                                  ? 'h-12 w-12 bg-primary/15 text-primary'
                                  : '-mt-7 h-14 w-14 bg-primary text-primary-foreground shadow-lg shadow-primary/30'
                              }`}
                            >
                              <Icon
                                size={isActive ? 22 : 24}
                                strokeWidth={2.5}
                              />
                            </span>
                            <span
                              className={`text-[10px] font-medium mt-0.5 leading-none ${
                                isActive ? 'text-primary' : 'text-muted-foreground'
                              }`}
                            >
                              {ai.label}
                            </span>
                          </>
                        )}
                      </Link>
                    );
                  })()}

                  {mobilePrimary.slice(3).map(({ to, icon: Icon, label }) => (
                    <Link
                      key={to}
                      to={to}
                      className="flex flex-col items-center justify-center px-2 pt-2 pb-1.5 transition-all active:scale-95 flex-1 relative min-w-0 rounded-2xl text-muted-foreground hover:text-foreground"
                    >
                      {({ isActive }) => (
                        <>
                          {isActive && (
                            <div className="absolute inset-0 bg-primary/10 rounded-2xl z-0" />
                          )}
                          <Icon
                            size={22}
                            strokeWidth={2}
                            className={`relative z-10 transition-transform ${
                              isActive ? 'text-primary scale-110' : ''
                            }`}
                          />
                          <span
                            className={`relative z-10 text-[10px] font-medium mt-0.5 leading-none ${
                              isActive ? 'text-primary' : ''
                            }`}
                          >
                            {label}
                          </span>
                        </>
                      )}
                    </Link>
                  ))}

                  {/* More button */}
                  <button
                    type="button"
                    onClick={() => setMoreOpen(true)}
                    aria-label={t('nav.more')}
                    className="flex flex-col items-center justify-center px-2 pt-2 pb-1.5 transition-all active:scale-95 flex-1 relative min-w-0 rounded-2xl text-muted-foreground hover:text-foreground"
                  >
                    <LayoutGrid size={22} strokeWidth={2} className="relative z-10" />
                    <span className="relative z-10 text-[10px] font-medium mt-0.5 leading-none">
                      {t('nav.more')}
                    </span>
                  </button>
                </nav>
              </div>

              {/* More sheet */}
              {moreOpen && (
                <div
                  className="lg:hidden fixed inset-0 z-[60] flex items-end justify-center"
                  role="dialog"
                  aria-modal="true"
                  aria-label={t('nav.more')}
                >
                  <button
                    type="button"
                    aria-label={t('common.close')}
                    onClick={() => setMoreOpen(false)}
                    className="absolute inset-0 bg-black/50 backdrop-blur-sm"
                  />
                  <div className="relative w-full max-w-md bg-card border-t border-x border-border rounded-t-3xl p-6 pb-10 shadow-2xl">
                    <div className="flex items-center justify-between mb-5">
                      <h2 className="font-serif text-lg font-semibold text-foreground">
                        {t('nav.more')}
                      </h2>
                      <button
                        type="button"
                        onClick={() => setMoreOpen(false)}
                        aria-label={t('common.close')}
                        className="p-2 rounded-full text-muted-foreground hover:text-foreground hover:bg-muted"
                      >
                        <X size={20} />
                      </button>
                    </div>
                    <div className="grid grid-cols-3 gap-3">
                      {mobileMore.map(({ to, icon: Icon, label }) => (
                        <Link
                          key={to}
                          to={to}
                          onClick={() => setMoreOpen(false)}
                          className="flex flex-col items-center gap-2 p-4 rounded-2xl border border-border bg-muted/30 text-muted-foreground hover:text-foreground hover:border-primary/40 hover:bg-primary/5 transition-all active:scale-95"
                        >
                          {({ isActive }) => (
                            <>
                              <Icon
                                size={24}
                                strokeWidth={1.8}
                                className={isActive ? 'text-primary' : ''}
                              />
                              <span
                                className={`text-xs font-medium text-center leading-tight ${
                                  isActive ? 'text-primary' : ''
                                }`}
                              >
                                {label}
                              </span>
                            </>
                          )}
                        </Link>
                      ))}
                    </div>
                  </div>
                </div>
              )}
            </>
          )}
        </div>

        <TanStackRouterDevtools position="bottom-right" />
      </div>
    );
  },
});
