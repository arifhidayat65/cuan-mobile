import 'entry_tools.dart';
import '../data/local_ledger.dart';
import '../data/ledger_report.dart';
import '../../../core/utils/rupiah.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/ledger_theme.dart';
import '../../activity/data/activity_repository.dart';
import '../bloc/add_transaction_cubit.dart';
import '../bloc/add_transaction_state.dart';

/// Bottom sheet: manual add-transaction form (Task 13 — QA audit MEDIUM).
/// Opens from the Activity page FAB; returns true when a transaction was saved.
class AddTransactionSheet extends StatelessWidget {
  const AddTransactionSheet({super.key, this.draft});
  final Entry? draft;

  static Future<bool> show(BuildContext context, {Entry? draft}) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: LedgerTheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => BlocProvider(
        create: (_) => AddTransactionCubit(ActivityRepository())..load(),
        child: AddTransactionSheet(draft: draft),
      ),
    );
    return saved == true;
  }

  @override
  Widget build(BuildContext context) => _AddTransactionForm(draft);
}

const _months = [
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

String _formatDate(DateTime d) => '${_months[d.month]} ${d.day}, ${d.year}';

class _AddTransactionForm extends StatefulWidget {
  const _AddTransactionForm(this.draft);
  final Entry? draft;

  @override
  State<_AddTransactionForm> createState() => _AddTransactionFormState();
}

class _AddTransactionFormState extends State<_AddTransactionForm> {
  final _amount = TextEditingController();
  final _description = TextEditingController();
  int? _categoryId;
  String? _accountId;
  DateTime _date = DateTime.now();

  bool localBusy = false;
  @override
  void initState() {
    super.initState();
    final row = widget.draft;
    if (row != null) {
      _amount.text = amountOf(row).toInt().toString();
      _description.text = row['description']?.toString() ?? '';
      _date = DateTime.tryParse(dayOf(row)) ?? DateTime.now();
      context.read<AddTransactionCubit>().setType(
        row['type'] == 'income' ? 'income' : 'expense',
      );
    }
  }

  Future<void> _draft() async {
    final value = parseRupiah(_amount.text);
    if (value == null) {
      notice(context, 'Enter a valid amount.');
      return;
    }
    final type = context.read<AddTransactionCubit>().state.type;
    setState(() => localBusy = true);
    try {
      final user = await LocalLedger.owner();
      final rows = await LocalLedger.drafts(user);
      rows.add({
        'amount': value,
        'description': _description.text,
        'type': type,
        'date': _date.toIso8601String().split('T').first,
        'accountId': _accountId,
        'categoryId': _categoryId,
      });
      await LocalLedger.store(user, rows);
      if (mounted) {
        notice(context, 'Saved to offline drafts.');
        Navigator.pop(context, false);
      }
    } catch (_) {
      notice(context, 'Could not save draft. Sign in online first.');
    } finally {
      if (mounted) setState(() => localBusy = false);
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showTransactionDatePicker(context, _date);
    if (mounted && picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    final cubit = context.read<AddTransactionCubit>();
    final dateKey =
        '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}';
    final ok = await cubit.submit(
      amountText: _amount.text,
      categoryId: _categoryId,
      accountId: _accountId,
      description: _description.text,
      date: dateKey,
    );
    if (ok && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AddTransactionCubit, AddTransactionState>(
      builder: (context, state) {
        final categories = categoriesForType(state.categories, state.type);
        // Reset category if it doesn't belong to the current type.
        if (_categoryId != null &&
            !categories.any((c) => (c['id'] as num).toInt() == _categoryId)) {
          _categoryId = null;
        }
        return SingleChildScrollView(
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.draft == null ? 'Add transaction' : 'Review draft',
                      style: LedgerTheme.displaySerif(22),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Scan receipt total',
                    icon: const Icon(Icons.document_scanner_outlined),
                    onPressed: () => scanReceipt(context, _amount),
                  ),
                ],
              ),
              if (widget.draft != null)
                Text(
                  'Select an account and category for ${categoryOf(widget.draft!)}',
                ),
              const SizedBox(height: 16),
              _TypeToggle(
                type: state.type,
                onChanged: (t) {
                  context.read<AddTransactionCubit>().setType(t);
                  setState(() => _categoryId = null);
                },
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _amount,
                keyboardType: TextInputType.number,
                style: LedgerTheme.bodyLarge.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: InputDecoration(
                  hintText: 'Amount (IDR)',
                  prefixIcon: Icon(
                    Icons.payments_outlined,
                    color: LedgerTheme.muted,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              if (state.status == AddTransactionStatus.loading)
                Center(
                  child: Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: CircularProgressIndicator(color: LedgerTheme.accent),
                  ),
                )
              else ...[
                DropdownButtonFormField<int>(
                  // ignore: deprecated_member_use — consistent with budgets sheet
                  isExpanded: true,
                  initialValue: _categoryId,
                  items: categories
                      .map(
                        (c) => DropdownMenuItem<int>(
                          value: (c['id'] as num).toInt(),
                          child: Text(
                            (c['label'] as String?) ??
                                (c['name'] as String?) ??
                                '-',
                            style: TextStyle(color: LedgerTheme.text),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _categoryId = v),
                  decoration: const InputDecoration(
                    hintText: 'Choose category',
                  ),
                  dropdownColor: LedgerTheme.surface2,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  // ignore: deprecated_member_use — consistent with budgets sheet
                  isExpanded: true,
                  initialValue: _accountId,
                  items: state.accounts
                      .map(
                        (a) => DropdownMenuItem<String>(
                          value: a['id'] as String,
                          child: Text(
                            (a['name'] as String?) ?? '-',
                            style: TextStyle(color: LedgerTheme.text),
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _accountId = v),
                  decoration: const InputDecoration(hintText: 'Choose account'),
                  dropdownColor: LedgerTheme.surface2,
                ),
              ],
              const SizedBox(height: 12),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: LedgerTheme.surface2,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: LedgerTheme.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.calendar_today_outlined,
                        color: LedgerTheme.muted,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Text(_formatDate(_date), style: LedgerTheme.bodyMedium),
                      const Spacer(),
                      Icon(
                        Icons.chevron_right,
                        color: LedgerTheme.muted,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _description,
                style: LedgerTheme.bodyMedium,
                decoration: InputDecoration(
                  hintText: 'Note (optional)',
                  prefixIcon: Icon(
                    Icons.note_outlined,
                    color: LedgerTheme.muted,
                  ),
                ),
              ),
              if (widget.draft == null)
                TextButton.icon(
                  icon: const Icon(Icons.cloud_off),
                  label: const Text('Save offline draft'),
                  onPressed:
                      localBusy || state.status == AddTransactionStatus.saving
                      ? null
                      : _draft,
                ),
              if (state.status == AddTransactionStatus.failure &&
                  (state.categories.isEmpty || state.accounts.isEmpty))
                TextButton(
                  onPressed: context.read<AddTransactionCubit>().load,
                  child: const Text('Reload categories and accounts'),
                ),
              if (state.errorMessage != null) ...[
                const SizedBox(height: 12),
                Text(
                  state.errorMessage!,
                  style: LedgerTheme.caption.copyWith(
                    color: LedgerTheme.expense,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed:
                      localBusy || state.status == AddTransactionStatus.saving
                      ? null
                      : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: LedgerTheme.accent,
                    foregroundColor: LedgerTheme.onAccent,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: state.status == AddTransactionStatus.saving
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: LedgerTheme.onAccent,
                          ),
                        )
                      : const Text(
                          'Save',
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

/// Keluar / Masuk segmented toggle.
class _TypeToggle extends StatelessWidget {
  const _TypeToggle({required this.type, required this.onChanged});

  final String type;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: LedgerTheme.surface2,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: LedgerTheme.border),
      ),
      child: Row(
        children: [
          _option(
            'expense',
            'Expenses',
            Icons.arrow_downward,
            LedgerTheme.expense,
          ),
          _option('income', 'Income', Icons.arrow_upward, LedgerTheme.income),
        ],
      ),
    );
  }

  Widget _option(String value, String label, IconData icon, Color color) {
    final active = type == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => onChanged(value),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: active ? LedgerTheme.accentDim : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: active ? color : LedgerTheme.muted),
              const SizedBox(width: 6),
              Text(
                label,
                style: LedgerTheme.bodyMedium.copyWith(
                  fontWeight: FontWeight.w600,
                  color: active ? LedgerTheme.text : LedgerTheme.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<DateTime?> showTransactionDatePicker(
  BuildContext context,
  DateTime initial,
) => showDatePicker(
  context: context,
  initialDate: initial,
  firstDate: DateTime(2020),
  lastDate: DateTime.now(),
);
