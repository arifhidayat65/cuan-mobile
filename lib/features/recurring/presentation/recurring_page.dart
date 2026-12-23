import '../../../core/utils/rupiah.dart';
import '../../activity/bloc/add_transaction_cubit.dart';
import '../../activity/bloc/add_transaction_state.dart';
import '../../activity/data/activity_repository.dart';
import '../../activity/bloc/activity_cubit.dart';
import '../../accounts/bloc/accounts_cubit.dart';
import '../../budgets/bloc/budgets_cubit.dart';
import '../../home/bloc/home_cubit.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/ledger_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state_card.dart';
import '../../../core/widgets/fade_in.dart';
import '../../../core/widgets/gradient_avatar.dart';
import '../../../core/widgets/ledger_fab.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../bloc/recurring_cubit.dart';
import '../bloc/recurring_form_cubit.dart';
import '../bloc/recurring_state.dart';
import '../data/recurring_repository.dart';

/// Recurring transactions page — list + create + toggle + delete.
class RecurringPage extends StatelessWidget {
  const RecurringPage({super.key});

  static const _freqLabels = {
    'daily': 'Daily',
    'weekly': 'Weekly',
    'monthly': 'Monthly',
    'yearly': 'Yearly',
  };

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => RecurringCubit(RecurringRepository())..load(),
      child: Scaffold(
        backgroundColor: LedgerTheme.bg,
        appBar: AppBar(
          backgroundColor: LedgerTheme.bg,
          elevation: 0,
          title: Text(
            'Recurring transactions',
            style: LedgerTheme.displaySerif(26),
          ),
          actions: [
            Builder(
              builder: (ctx) => IconButton(
                tooltip: 'Run now',
                icon: const Icon(Icons.refresh),
                onPressed: () async {
                  final n = await ctx.read<RecurringCubit>().generateNow();
                  if (ctx.mounted) {
                    if (n != null && n > 0) {
                      ctx.read<HomeCubit>().load();
                      ctx.read<ActivityCubit>().load();
                      ctx.read<AccountsCubit>().load();
                      ctx.read<BudgetsCubit>().load();
                    }
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(
                        content: Text(
                          n == null
                              ? 'Cannot check schedules. Review your history before trying again.'
                              : n > 0
                              ? 'Transactions created: $n'
                              : 'Nothing due',
                        ),
                      ),
                    );
                  }
                },
              ),
            ),
          ],
        ),
        floatingActionButton: Builder(
          builder: (ctx) => LedgerFab(onPressed: () => _showCreateSheet(ctx)),
        ),
        body: BlocConsumer<RecurringCubit, RecurringState>(
          listenWhen: (prev, curr) =>
              curr.sessionExpired && !prev.sessionExpired,
          listener: (context, _) {
            context.read<AuthBloc>().add(const AuthLogoutRequested());
          },
          builder: (context, state) {
            if (state.status == RecurringStatus.loading ||
                state.status == RecurringStatus.initial) {
              return Center(
                child: CircularProgressIndicator(color: LedgerTheme.accent),
              );
            }
            if (state.status == RecurringStatus.error) {
              return ErrorStateCard(
                message: state.errorMessage,
                onRetry: () => context.read<RecurringCubit>().load(),
              );
            }
            if (state.items.isEmpty) {
              return EmptyState(
                icon: Icons.repeat,
                message: 'No recurring transactions yet.\nAdd a paycheck, subscription, or loan payment.',
                actionLabel: 'Add',
                onAction: () => _showCreateSheet(context),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
              itemCount: state.items.length,
              itemBuilder: (_, i) {
                final r = state.items[i];
                final active = r['isActive'] == true || r['isActive'] == 1;
                final isIncome = r['type'] == 'income';
                return FadeIn(
                  delay: Duration(milliseconds: (i % 8) * 40),
                  child: Dismissible(
                    key: ValueKey(r['id']),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: EdgeInsets.only(right: 20),
                      decoration: BoxDecoration(
                        color: LedgerTheme.expense.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(
                        Icons.delete_outline,
                        color: LedgerTheme.expense,
                      ),
                    ),
                    confirmDismiss: (_) async {
                      final confirmed =
                          await showDialog<bool>(
                            context: context,
                            builder: (_) => AlertDialog(
                              backgroundColor: LedgerTheme.surface,
                              title: Text(
                                'Delete?',
                                style: LedgerTheme.displaySerif(22),
                              ),
                              content: Text(
                                'Delete "${r['description']}" permanently?',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: Text('Cancel'),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: Text(
                                    'Delete',
                                    style: TextStyle(
                                      color: LedgerTheme.expense,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ) ??
                          false;
                      if (!confirmed || !context.mounted) return false;
                      final removed = await context
                          .read<RecurringCubit>()
                          .remove(r['id'] as String);
                      if (!removed && context.mounted)
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Could not delete schedule.'),
                          ),
                        );
                      return false;
                    },
                    child: Container(
                      margin: EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: LedgerTheme.surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: LedgerTheme.border),
                      ),
                      child: Row(
                        children: [
                          GradientAvatar.solid(
                            icon: isIncome
                                ? Icons.arrow_downward
                                : Icons.arrow_upward,
                            iconColor: isIncome
                                ? LedgerTheme.income
                                : LedgerTheme.expense,
                            iconSize: 20,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${r['description']}',
                                  style: LedgerTheme.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_freqLabels[r['frequency']] ?? r['frequency']} • ${idr(num.tryParse('${r['amount']}') ?? 0)}',
                                  style: LedgerTheme.caption,
                                ),
                              ],
                            ),
                          ),
                          Switch(
                            value: active,
                            activeThumbColor: LedgerTheme.onAccent,
                            activeTrackColor: LedgerTheme.accent,
                            onChanged: (v) async {
                              final changed = await context
                                  .read<RecurringCubit>()
                                  .toggleActive(r['id'] as String, v);
                              if (!changed && context.mounted)
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Could not update schedule.'),
                                  ),
                                );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  void _showCreateSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerTheme.surface,
      // M5: theme radius (28) — no manual override.
      builder: (_) => MultiBlocProvider(
        providers: [
          BlocProvider.value(value: context.read<RecurringCubit>()),
          BlocProvider(create: (_) => RecurringFormCubit()),
          BlocProvider(
            create: (_) => AddTransactionCubit(ActivityRepository())..load(),
          ),
        ],
        child: const _CreateRecurringSheet(),
      ),
    );
  }
}

class _CreateRecurringSheet extends StatefulWidget {
  const _CreateRecurringSheet();

  @override
  State<_CreateRecurringSheet> createState() => _CreateRecurringSheetState();
}

class _CreateRecurringSheetState extends State<_CreateRecurringSheet> {
  int? categoryId;
  String? accountId;
  bool saving = false;
  late final TextEditingController _descCtrl;
  late final TextEditingController _amountCtrl;

  @override
  void initState() {
    super.initState();
    // QA-003: controllers must survive rebuilds (e.g. keyboard open/close
    // re-invokes the bottom-sheet builder) — create once, dispose once.
    _descCtrl = TextEditingController();
    _amountCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _descCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<RecurringFormCubit, RecurringFormState>(
      builder: (context, form) => SingleChildScrollView(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 12,
          bottom: MediaQuery.of(context).viewInsets.bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: LedgerTheme.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'New recurring transaction',
              style: LedgerTheme.displaySerif(22),
            ),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'expense', label: Text('Expenses')),
                ButtonSegment(value: 'income', label: Text('Income')),
              ],
              selected: {form.type},
              onSelectionChanged: (s) =>
                  context.read<RecurringFormCubit>().setType(s.first),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descCtrl,
              decoration: const InputDecoration(
                labelText: 'Description (e.g., Salary, Netflix)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amountCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Amount (IDR)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            BlocBuilder<AddTransactionCubit, AddTransactionState>(
              builder: (context, state) {
                if (state.status == AddTransactionStatus.failure)
                  return TextButton(
                    onPressed: context.read<AddTransactionCubit>().load,
                    child: const Text('Reload categories and accounts'),
                  );
                if (state.status != AddTransactionStatus.ready)
                  return const LinearProgressIndicator();
                if (state.categories.isEmpty || state.accounts.isEmpty)
                  return const Text('Set up categories and accounts first.');
                return Column(
                  children: [
                    DropdownButtonFormField<int>(
                      isExpanded: true,
                      initialValue: categoryId,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: state.categories
                          .map(
                            (c) => DropdownMenuItem(
                              value: (c['id'] as num).toInt(),
                              child: Text(
                                '${c["label"] ?? c["name"]}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: saving
                          ? null
                          : (v) => setState(() => categoryId = v),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: accountId,
                      decoration: const InputDecoration(labelText: 'Account'),
                      items: state.accounts
                          .map(
                            (a) => DropdownMenuItem(
                              value: a['id'] as String,
                              child: Text(
                                '${a["name"]}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: saving
                          ? null
                          : (v) => setState(() => accountId = v),
                    ),
                    const SizedBox(height: 12),
                  ],
                );
              },
            ),
            DropdownButtonFormField<String>(
              initialValue: form.frequency,
              decoration: const InputDecoration(
                labelText: 'Frequency',
                border: OutlineInputBorder(),
              ),
              items: RecurringPage._freqLabels.entries
                  .map(
                    (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                  )
                  .toList(),
              onChanged: (v) => context.read<RecurringFormCubit>().setFrequency(
                v ?? 'monthly',
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: LedgerTheme.accent,
                  foregroundColor: LedgerTheme.onAccent,
                ),
                onPressed: saving
                    ? null
                    : () async {
                        final desc = _descCtrl.text.trim();
                        final nominal = parseRupiah(_amountCtrl.text);
                        if (nominal == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Enter a whole rupiah amount, such as 25000.',
                              ),
                            ),
                          );
                          return;
                        }
                        final amount = nominal.toString();
                        if (desc.isEmpty ||
                            categoryId == null ||
                            accountId == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Enter a description, category, and account.',
                              ),
                            ),
                          );
                          return;
                        }
                        setState(() => saving = true);
                        final ok = await context.read<RecurringCubit>().create(
                          type: form.type,
                          amount: amount,
                          categoryId: categoryId!,
                          accountId: accountId,
                          description: desc,
                          frequency: form.frequency,
                          startDate: DateTime.now()
                              .toIso8601String()
                              .split('T')
                              .first,
                        );
                        if (context.mounted) {
                          setState(() => saving = false);
                          if (ok) Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                ok ? 'Added successfully' : 'Cannot save schedule. Check your connection.',
                              ),
                            ),
                          );
                        }
                      },
                child: Text(
                  'Save',
                  // Inherits foregroundColor (onAccent) from the button
                  // style — explicit text color would break contrast.
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
