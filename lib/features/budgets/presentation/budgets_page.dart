import '../../../core/utils/rupiah.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/ledger_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_state_card.dart';
import '../../../core/widgets/fade_in.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_event.dart';
import '../bloc/budgets_cubit.dart';
import '../bloc/budgets_state.dart';

/// Budgets — progress rings per category, not the web's progress bars.
/// Add via bottom sheet.
class BudgetsPage extends StatefulWidget {
  const BudgetsPage({super.key});

  @override
  State<BudgetsPage> createState() => _BudgetsPageState();
}

class _BudgetsPageState extends State<BudgetsPage> {
  @override
  void initState() {
    super.initState();
    context.read<BudgetsCubit>().load();
  }

  void _addSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => BlocProvider.value(
        value: context.read<BudgetsCubit>(),
        child: const _AddBudgetSheet(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      backgroundColor: LedgerTheme.bg,
      appBar: AppBar(
        title: Text('Budgets', style: LedgerTheme.displaySerif(26)),
        actions: [
          IconButton(
            icon: Icon(Icons.add_circle_outline, color: LedgerTheme.accent),
            tooltip: 'Add budget',
            onPressed: _addSheet,
          ),
        ],
      ),
      body: SafeArea(
        child: BlocConsumer<BudgetsCubit, BudgetsState>(
          listenWhen: (prev, curr) =>
              curr.sessionExpired && !prev.sessionExpired,
          listener: (context, _) {
            context.read<AuthBloc>().add(const AuthLogoutRequested());
          },
          builder: (context, state) {
            if (state.status == BudgetsStatus.loading ||
                state.status == BudgetsStatus.initial) {
              return Center(
                child: CircularProgressIndicator(color: LedgerTheme.accent),
              );
            }
            if (state.status == BudgetsStatus.error) {
              return ErrorStateCard(
                message: state.errorMessage,
                onRetry: () => context.read<BudgetsCubit>().load(),
              );
            }
            final budgets = state.budgets;
            return RefreshIndicator(
              color: LedgerTheme.accent,
              backgroundColor: LedgerTheme.surface,
              onRefresh: () => context.read<BudgetsCubit>().load(),
              child: budgets.isEmpty
                  ? EmptyState(
                      icon: Icons.pie_chart_outline,
                      message: 'No budgets for this month.\n${monthLabel(now)}',
                      actionLabel: 'Create your first budget',
                      onAction: _addSheet,
                    )
                  : GridView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            childAspectRatio: 0.92,
                            crossAxisSpacing: 12,
                            mainAxisSpacing: 12,
                          ),
                      itemCount: budgets.length,
                      itemBuilder: (ctx, i) => FadeIn(
                        delay: Duration(milliseconds: (i % 8) * 40),
                        child: _BudgetRing(budget: budgets[i]),
                      ),
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _BudgetRing extends StatelessWidget {
  final Map<String, dynamic> budget;
  const _BudgetRing({required this.budget});

  @override
  Widget build(BuildContext context) {
    final limit =
        (double.tryParse(budget['amount']?.toString() ?? '') ??
        (budget['limit'] as num?)?.toDouble() ??
        1);
    final spent = ((budget['spent'] as num?)?.toDouble() ?? 0);
    final pct = (spent / limit).clamp(0.0, 1.0);
    final over = spent > limit;
    final name =
        (budget['category'] as String?) ??
        (budget['categoryName'] as String?) ??
        'Budget';
    final ringColor = over ? LedgerTheme.expense : LedgerTheme.accent;

    return Container(
      padding: EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: LedgerTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: LedgerTheme.border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: CircularProgressIndicator(
                    value: pct,
                    strokeWidth: 7,
                    backgroundColor: LedgerTheme.surface2,
                    valueColor: AlwaysStoppedAnimation(ringColor),
                  ),
                ),
                Text(
                  '${(pct * 100).toStringAsFixed(0)}%',
                  style: LedgerTheme.bodyLarge.copyWith(
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 10),
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LedgerTheme.bodyMedium.copyWith(fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 2),
          Text(
            '${idrCompact(spent)} / ${idrCompact(limit)}',
            style: LedgerTheme.caption.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _AddBudgetSheet extends StatefulWidget {
  const _AddBudgetSheet();

  @override
  State<_AddBudgetSheet> createState() => _AddBudgetSheetState();
}

class _AddBudgetSheetState extends State<_AddBudgetSheet> {
  final _limit = TextEditingController();

  @override
  void initState() {
    super.initState();
    context.read<BudgetsCubit>().loadCategories();
  }

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  Future<void> _save(int? catId) async {
    if (catId == null) return;
    final nominal = parseRupiah(_limit.text);
    if (nominal == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a whole rupiah amount, such as 25000.'),
        ),
      );
      return;
    }
    final saved = await context.read<BudgetsCubit>().createBudget(
      categoryId: catId,
      limit: nominal.toDouble(),
    );
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not save budget. Check your connection and category.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<BudgetsCubit, BudgetsState>(
      builder: (context, state) {
        return Padding(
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
              SizedBox(height: 16),
              Text('New budget', style: LedgerTheme.displaySerif(22)),
              SizedBox(height: 16),
              if (state.loadingCategories)
                const LinearProgressIndicator()
              else if (state.categoryError || state.categories.isEmpty)
                TextButton(
                  onPressed: context.read<BudgetsCubit>().loadCategories,
                  child: Text(
                    state.categoryError
                        ? 'Unable to load categories. Try again'
                        : 'No categories. Refresh',
                  ),
                )
              else
                DropdownButtonFormField<int>(
                  isExpanded: true,
                  initialValue: state.selectedCategoryId,
                  items: state.categories
                      .map(
                        (c) => DropdownMenuItem<int>(
                          value: (c['id'] as num).toInt(),
                          child: Text(
                            (c['name'] as String?) ?? '-',
                            style: TextStyle(color: LedgerTheme.text),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) =>
                      context.read<BudgetsCubit>().selectCategory(v),
                  decoration: InputDecoration(hintText: 'Choose category'),
                  dropdownColor: LedgerTheme.surface2,
                ),
              SizedBox(height: 12),
              TextField(
                controller: _limit,
                keyboardType: TextInputType.number,
                style: TextStyle(color: LedgerTheme.text),
                decoration: InputDecoration(
                  hintText: 'Monthly limit (IDR)',
                  prefixIcon: Icon(
                    Icons.payments_outlined,
                    color: LedgerTheme.muted,
                  ),
                ),
              ),
              SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: state.saving || state.selectedCategoryId == null
                      ? null
                      : () => _save(state.selectedCategoryId),
                  style: FilledButton.styleFrom(
                    backgroundColor: LedgerTheme.accent,
                    foregroundColor: LedgerTheme.onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: state.saving
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: LedgerTheme.onAccent,
                          ),
                        )
                      : Text(
                          'Save',
                          // Inherits foregroundColor (onAccent) from the
                          // button style — explicit text color here would
                          // break contrast on the teal background.
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
