import '../../settings/presentation/personalization.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/ledger_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/animated_balance.dart';
import '../../../core/widgets/error_state_card.dart';
import '../../../core/widgets/fade_in.dart';
import '../../../core/widgets/gradient_avatar.dart';
import '../../../core/widgets/transaction_tile.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../../settings/presentation/settings_page.dart';
import '../../shell/bloc/navigation_cubit.dart';
import '../../savings/presentation/savings_page.dart';
import '../../debts/presentation/debts_page.dart';
import '../../splitbill/presentation/split_bill_page.dart';
import '../bloc/home_cubit.dart';
import '../bloc/home_state.dart';
import 'weekly_expense_chart.dart';
import 'health_score_card.dart';

/// Home — "one big object": balance hero → AI prompt → recent activity.
/// Deliberately NOT the web's KPI card grid.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  void initState() {
    super.initState();
    context.read<HomeCubit>().load();
  }

  @override
  Widget build(BuildContext context) {
    final hour = DateTime.now().hour;
    final greeting = hour < 11
        ? 'Good morning'
        : hour < 15
        ? 'Good afternoon'
        : hour < 19
        ? 'Good afternoon'
        : 'Good evening';

    return Scaffold(
      backgroundColor: LedgerTheme.bg,
      body: SafeArea(
        child: RefreshIndicator(
          color: LedgerTheme.accent,
          backgroundColor: LedgerTheme.surface,
          onRefresh: () => context.read<HomeCubit>().load(),
          child: BlocConsumer<HomeCubit, HomeState>(
            listenWhen: (prev, curr) =>
                curr.sessionExpired && !prev.sessionExpired,
            listener: (context, _) {
              // Session died mid-use — back to the login form.
              context.read<AuthBloc>().add(const AuthLogoutRequested());
            },
            builder: (context, state) {
              if (state.status == HomeStatus.loading ||
                  state.status == HomeStatus.initial) {
                return Center(
                  child: CircularProgressIndicator(color: LedgerTheme.accent),
                );
              }
              if (state.status == HomeStatus.error) {
                return Column(
                  children: [
                    Align(
                      alignment: Alignment.centerRight,
                      child: IconButton(
                        tooltip: 'Settings',
                        icon: const Icon(Icons.settings_outlined),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const SettingsPage(),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: ErrorStateCard(
                        message: state.errorMessage,
                        onRetry: () => context.read<HomeCubit>().load(),
                      ),
                    ),
                  ],
                );
              }
              final recent = state.transactions;
              return ListView(
                padding: EdgeInsets.fromLTRB(20, 12, 20, 24),
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        greeting,
                        style: LedgerTheme.bodyMedium.copyWith(
                          color: LedgerTheme.muted,
                        ),
                      ),
                      Tooltip(
                        message: 'Settings',
                        child: GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => SettingsPage()),
                          ),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: LedgerTheme.surface,
                              shape: BoxShape.circle,
                              border: Border.all(color: LedgerTheme.border),
                            ),
                            child: Icon(
                              Icons.settings_outlined,
                              color: LedgerTheme.muted,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ...dashboard.arrange({
                    'Balance': FadeIn(
                      duration: const Duration(milliseconds: 250),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          gradient: LedgerTheme.heroGradient,
                          borderRadius: BorderRadius.circular(
                            LedgerTheme.radiusHero,
                          ),
                          border: Border.all(
                            color: LedgerTheme.heroCaption.withValues(
                              alpha: 0.3,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: LedgerTheme.heroCaption,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'Total balance',
                                    style: TextStyle(
                                      color:
                                          LedgerTheme.heroGradient.colors.first,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.0,
                                    ),
                                  ),
                                ),
                                const Spacer(),
                                IconButton(
                                  tooltip: dashboard.mask
                                      ? 'Show balance'
                                      : 'Hide balance',
                                  onPressed: dashboard.toggleMask,
                                  icon: Icon(
                                    dashboard.mask
                                        ? Icons.visibility_off
                                        : Icons.visibility,
                                    color: LedgerTheme.onHero,
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 10),
                            if (dashboard.mask)
                              Text(
                                '••••••',
                                style: LedgerTheme.displaySerif(
                                  32,
                                  color: LedgerTheme.onHero,
                                ),
                              )
                            else
                              AnimatedBalance(
                                value: state.total,
                                // Hero card bg is always dark — keep text light.
                                color: LedgerTheme.onHero,
                              ),
                            SizedBox(height: 6),
                            Text(
                              '${state.accounts.length} linked accounts',
                              // Hero card bg is always dark — caption sized,
                              // use the same light ink in both modes.
                              style: LedgerTheme.caption.copyWith(
                                fontSize: 13,
                                color: LedgerTheme.heroCaption,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    'Assistant': FadeIn(
                      delay: const Duration(milliseconds: 60),
                      duration: const Duration(milliseconds: 250),
                      child: _AiPromptBar(onTap: () => _goAssistant(context)),
                    ),
                    'Quick actions': FadeIn(
                      delay: const Duration(milliseconds: 120),
                      duration: const Duration(milliseconds: 250),
                      child: Row(
                        children: [
                          _quickAction(
                            context,
                            Icons.savings_outlined,
                            'Goals',
                            const SavingsPage(),
                          ),
                          const SizedBox(width: 10),
                          _quickAction(
                            context,
                            Icons.handshake_outlined,
                            'Debts',
                            const DebtsPage(),
                          ),
                          const SizedBox(width: 10),
                          _quickAction(
                            context,
                            Icons.groups_outlined,
                            'Split bill',
                            const SplitBillPage(),
                          ),
                        ],
                      ),
                    ),
                    'Summary': FadeIn(
                      delay: const Duration(milliseconds: 180),
                      duration: const Duration(milliseconds: 250),
                      child: _MonthStrip(stats: state.monthlyStats),
                    ),
                    'Activity': Column(
                      children: [
                        FadeIn(
                          delay: const Duration(milliseconds: 220),
                          duration: const Duration(milliseconds: 250),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Recent',
                                style: LedgerTheme.headlineMedium.copyWith(
                                  fontSize: 16,
                                ),
                              ),
                              TextButton(
                                onPressed: () => context
                                    .read<NavigationCubit>()
                                    .selectTab(1),
                                child: Text(
                                  'View all',
                                  // Interactive link — accent is correct here.
                                  style: TextStyle(
                                    color: LedgerTheme.accent,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 8),
                        FadeIn(
                          delay: const Duration(milliseconds: 260),
                          duration: const Duration(milliseconds: 250),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (recent.isEmpty)
                                Padding(
                                  padding: EdgeInsets.symmetric(vertical: 32),
                                  child: Center(
                                    child: Text(
                                      'No transactions yet.\nTell Cuan about one in chat.',
                                      textAlign: TextAlign.center,
                                      style: LedgerTheme.bodyMedium.copyWith(
                                        color: LedgerTheme.muted,
                                      ),
                                    ),
                                  ),
                                )
                              else ...[
                                WeeklyExpenseChart(transactions: recent),
                                const SizedBox(height: 12),
                                HealthScoreCard(),
                                const SizedBox(height: 16),
                                ...recent
                                    .take(6)
                                    .map((t) => TransactionTile(tx: t)),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  }),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _goAssistant(BuildContext context) {
    context.read<NavigationCubit>().selectTab(2);
  }

  Widget _quickAction(
    BuildContext context,
    IconData icon,
    String label,
    Widget page,
  ) {
    return Expanded(
      child: GestureDetector(
        onTap: () =>
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => page)),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: LedgerTheme.surface,
            borderRadius: BorderRadius.circular(LedgerTheme.radiusTile),
            border: Border.all(color: LedgerTheme.border),
          ),
          child: Column(
            children: [
              GradientAvatar.solid(
                icon: icon,
                iconColor: LedgerTheme.accent,
                size: 40,
                iconSize: 20,
              ),
              const SizedBox(height: 8),
              Text(
                label,
                style: LedgerTheme.caption.copyWith(
                  color: LedgerTheme.text,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AiPromptBar extends StatelessWidget {
  final VoidCallback onTap;
  const _AiPromptBar({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: LedgerTheme.accent,
          borderRadius: BorderRadius.circular(LedgerTheme.radiusCard),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: LedgerTheme.surface,
            borderRadius: BorderRadius.circular(LedgerTheme.radiusTile),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: LedgerTheme.accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.auto_awesome,
                  color: LedgerTheme.onAccent,
                  size: 20,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Describe your spending…',
                  style: LedgerTheme.bodyMedium.copyWith(
                    color: LedgerTheme.muted,
                  ),
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: LedgerTheme.accent,
                size: 16,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthStrip extends StatelessWidget {
  /// Real monthly stats from /api/transactions/stats — empty if unavailable.
  final Map<String, double> stats;
  const _MonthStrip({required this.stats});

  @override
  Widget build(BuildContext context) {
    final income = stats['income'] ?? 0;
    final expense = stats['expense'] ?? 0;
    final net = stats['net'] ?? (income - expense);
    final now = DateTime.now();
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: LedgerTheme.surface,
        borderRadius: BorderRadius.circular(LedgerTheme.radiusCard),
        border: Border.all(color: LedgerTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'This month · ${months[now.month]} ${now.year}',
            style: LedgerTheme.caption.copyWith(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.6,
            ),
          ),
          SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _stat(
                  'Income',
                  income,
                  LedgerTheme.income,
                  Icons.arrow_upward,
                ),
              ),
              Container(width: 1, height: 40, color: LedgerTheme.border),
              Expanded(
                child: _stat(
                  'Expenses',
                  expense,
                  LedgerTheme.expense,
                  Icons.arrow_downward,
                ),
              ),
              Container(width: 1, height: 40, color: LedgerTheme.border),
              Expanded(
                child: _stat('Net', net, LedgerTheme.text, Icons.balance),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, double value, Color color, IconData icon) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: color),
            SizedBox(width: 4),
            Text(label, style: LedgerTheme.caption.copyWith(fontSize: 11)),
          ],
        ),
        const SizedBox(height: 6),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label == 'Income'
                ? '+${idrCompact(value.abs())}'
                : label == 'Expenses'
                ? '−${idrCompact(value.abs())}'
                : idrCompact(value),
            // Semantic data color (income/expense/neutral) — kept by design;
            // hierarchy comes from the bodyMedium token + tabular figures.
            style: LedgerTheme.bodyMedium.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ],
    );
  }
}
