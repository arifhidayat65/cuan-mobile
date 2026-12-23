import 'entry_tools.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/ledger_theme.dart';
import '../../../core/widgets/error_state_card.dart';
import '../../../core/widgets/fade_in.dart';
import '../../../core/widgets/transaction_tile.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../bloc/activity_cubit.dart';
import '../bloc/activity_state.dart';
import '../../recurring/presentation/recurring_page.dart';
import 'add_transaction_sheet.dart';
import 'report_page.dart';
import '../../home/bloc/home_cubit.dart';

/// Activity — transaction ledger with filter chips. Flush list, no cards.
class ActivityPage extends StatefulWidget {
  const ActivityPage({super.key});

  @override
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  @override
  void initState() {
    super.initState();
    context.read<ActivityCubit>().load();
  }

  Future<void> _openAddSheet() async {
    final saved = await AddTransactionSheet.show(context);
    if (saved && mounted) {
      context.read<ActivityCubit>().load();
      context.read<HomeCubit>().load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LedgerTheme.bg,
      appBar: AppBar(
        // Title style comes from the theme (displaySerif 26).
        title: const Text('Activity'),
        actions: [
          IconButton(
            tooltip: 'Offline drafts',
            icon: const Icon(Icons.cloud_off),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const DraftsPage()),
            ),
          ),
          IconButton(
            tooltip: 'Reports, calendar, and filters',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: () {
              final home = context.read<HomeCubit>().state;
              final rows = context.read<ActivityCubit>().state.transactions;
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ReportPage(
                    rows: rows,
                    accounts: home.accounts,
                    balance: home.accounts.isEmpty ? null : home.total,
                  ),
                ),
              );
            },
          ),
          IconButton(
            tooltip: 'Recurring transactions',
            icon: Icon(Icons.repeat),
            onPressed: () =>
                Navigator.of(context)
                    .push(MaterialPageRoute(builder: (_) => RecurringPage())),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddSheet,
        backgroundColor: LedgerTheme.accent,
        foregroundColor: LedgerTheme.onAccent,
        tooltip: 'Add transaction',
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: Column(
          children: [
            FadeIn(
              duration: const Duration(milliseconds: 250),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  style: LedgerTheme.bodyMedium,
                  decoration: InputDecoration(
                    hintText: 'Search transactions…',
                    prefixIcon: Icon(Icons.search, color: LedgerTheme.muted),
                    contentPadding: EdgeInsets.symmetric(vertical: 12),
                  ),
                  onChanged: (v) => context.read<ActivityCubit>().setQuery(v),
                ),
              ),
            ),
            FadeIn(
              delay: const Duration(milliseconds: 60),
              duration: const Duration(milliseconds: 250),
              child: BlocBuilder<ActivityCubit, ActivityState>(
                buildWhen: (a, b) => a.filter != b.filter,
                builder: (context, state) {
                  return SizedBox(
                    height: 40,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        _chip(context, state, 'all', 'All'),
                        _chip(context, state, 'expense', 'Expenses'),
                        _chip(context, state, 'income', 'Income'),
                      ],
                    ),
                  );
                },
              ),
            ),
            BlocBuilder<ActivityCubit, ActivityState>(
              builder: (_, state) => state.status == ActivityStatus.loaded
                  ? Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              state.errorMessage.isEmpty
                                  ? 'Searching ${state.transactions.length} loaded transactions.'
                                  : state.errorMessage,
                              style: LedgerTheme.caption,
                            ),
                          ),
                          if (state.canLoadMore)
                            TextButton(
                              onPressed: context.read<ActivityCubit>().loadMore,
                              child: const Text('Load more'),
                            ),
                        ],
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: 4),
            Expanded(
              child: BlocConsumer<ActivityCubit, ActivityState>(
                listenWhen: (prev, curr) =>
                    curr.sessionExpired && !prev.sessionExpired,
                listener: (context, _) {
                  context.read<AuthBloc>().add(const AuthLogoutRequested());
                },
                builder: (context, state) {
                  if (state.status == ActivityStatus.loading ||
                      state.status == ActivityStatus.initial) {
                    return Center(
                      child: CircularProgressIndicator(
                        color: LedgerTheme.accent,
                      ),
                    );
                  }
                  if (state.status == ActivityStatus.error) {
                    return ErrorStateCard(
                      message: state.errorMessage,
                      onRetry: () => context.read<ActivityCubit>().load(),
                    );
                  }
                  final visible = state.visible;
                  return RefreshIndicator(
                    color: LedgerTheme.accent,
                    backgroundColor: LedgerTheme.surface,
                    onRefresh: () => context.read<ActivityCubit>().load(),
                    child: visible.isEmpty
                        ? FadeIn(
                            delay: const Duration(milliseconds: 120),
                            duration: const Duration(milliseconds: 250),
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 40,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 64,
                                      height: 64,
                                      decoration: BoxDecoration(
                                        color: LedgerTheme.surface2,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: LedgerTheme.border,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.receipt_long_outlined,
                                        color: LedgerTheme.muted,
                                        size: 28,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      state.transactions.isEmpty
                                          ? 'No transactions yet'
                                          : 'No results',
                                      style: LedgerTheme.headlineMedium
                                          .copyWith(fontSize: 16),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      state.transactions.isEmpty
                                          ? 'Record a transaction in chat or use the add button.'
                                          : 'Try a different search or filter.',
                                      style: LedgerTheme.caption,
                                      textAlign: TextAlign.center,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.fromLTRB(20, 8, 20, 24),
                            itemCount: visible.length,
                            separatorBuilder: (_, __) =>
                                Divider(color: LedgerTheme.border, height: 1),
                            itemBuilder: (ctx, i) => InkWell(
                              onTap: () => showEntry(context, visible[i]),
                              child: TransactionTile(tx: visible[i]),
                            ),
                          ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chip(
    BuildContext context,
    ActivityState state,
    String value,
    String label,
  ) {
    final active = state.filter == value;
    return Padding(
      padding: EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) => context.read<ActivityCubit>().setFilter(value),
        selectedColor: LedgerTheme.accentDim,
        backgroundColor: LedgerTheme.surface,
        side: BorderSide(
          color: active ? LedgerTheme.accent : LedgerTheme.border,
        ),
        labelStyle: LedgerTheme.bodyMedium.copyWith(
          // Selected chip label keeps the accent: it IS the interactive
          // control's selected state, not body copy.
          color: active ? LedgerTheme.accent : LedgerTheme.muted,
          fontSize: 13,
        ),
      ),
    );
  }
}
