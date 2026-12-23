import '../../settings/presentation/personalization.dart';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/format.dart';
import '../../../core/theme/ledger_theme.dart';
import '../../../core/widgets/transaction_tile.dart';
import '../data/ledger_report.dart';

class ReportPage extends StatefulWidget {
  const ReportPage({
    super.key,
    required this.rows,
    required this.accounts,
    required this.balance,
    this.showInsights = false,
  });
  final bool showInsights;
  final List<Entry> rows, accounts;
  final num? balance;
  @override
  State<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends State<ReportPage> {
  final low = TextEditingController(), high = TextEditingController();
  DateTime? start, end;
  DateTime month = DateTime.now();
  String category = '', account = '';
  bool busy = false;
  String keyOf(DateTime? d) => d?.toIso8601String().split('T').first ?? '';
  Map<String, String> get names => {
    for (final a in widget.accounts)
      '${a['id']}': '${a['name'] ?? a['label'] ?? a['id']}',
  };
  @override
  void dispose() {
    low.dispose();
    high.dispose();
    super.dispose();
  }

  Future<void> export(LedgerReport report, bool excel) async {
    setState(() => busy = true);
    try {
      final bytes = excel ? report.xlsx(names) : await report.pdf(names);
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
      final ext = excel ? 'xlsx' : 'pdf';
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              bytes,
              mimeType: excel
                  ? 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
                  : 'application/pdf',
            ),
          ],
          fileNameOverrides: ['Cuan-${keyOf(DateTime.now())}.$ext'],
        ),
      );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Export failed. Try a shorter date range.'),
          ),
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget dateButton(bool first) {
    final value = first ? start : end;
    return Expanded(
      child: TextButton(
        onPressed: () async {
          final result = await showDatePicker(
            context: context,
            firstDate: DateTime(1900),
            lastDate: DateTime(2200),
            initialDate: value ?? DateTime.now(),
          );
          if (mounted && result != null)
            setState(() {
              if (first) {
                start = result;
              } else {
                end = result;
              }
            });
        },
        child: Text(
          value != null
              ? keyOf(value)
              : first
              ? 'Start'
              : 'End',
        ),
      ),
    );
  }

  Widget dropdown(
    String title,
    String current,
    Map<String, String> values,
    ValueChanged<String> change,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$title$current'),
    initialValue: current,
    isExpanded: true,
    decoration: InputDecoration(labelText: title),
    items: [
      for (final item in {'': 'All', ...values}.entries)
        DropdownMenuItem(
          value: item.key,
          child: Text(item.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) => setState(() => change(v ?? '')),
  );
  @override
  Widget build(BuildContext context) {
    final filter = LedgerFilter(
      start: keyOf(start),
      end: keyOf(end),
      category: category,
      account: account,
      min: int.tryParse(low.text),
      max: int.tryParse(high.text),
    );
    final invalid =
        (start != null && end != null && start!.isAfter(end!)) ||
        [
          low,
          high,
        ].any((c) => c.text.isNotEmpty && !RegExp(r'^\d+$').hasMatch(c.text)) ||
        (filter.max ?? double.infinity) < (filter.min ?? 0);
    final report = LedgerReport(widget.rows.where(filter.matches).toList());
    final all = LedgerReport(widget.rows);
    final monthly = all.month(month);
    final previous = all.month(DateTime(month.year, month.month - 1));
    final categories = {
      for (final t in widget.rows) categoryOf(t): categoryOf(t),
    };
    final labels = names;
    final accounts = {
      for (final t in widget.rows)
        if (t['accountId'] != null)
          '${t['accountId']}': labels[t['accountId']] ?? '${t['accountId']}',
    };
    final days = DateTime(month.year, month.month + 1, 0).day;
    final offset = DateTime(month.year, month.month).weekday - 1;
    final dates = <String, List<Entry>>{};
    for (final row in monthly.rows) {
      (dates[dayOf(row)] ??= []).add(row);
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Reports & calendar')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Based on ${widget.rows.length} loaded transactions. Tap Load more in Activity for more history.',
            style: LedgerTheme.caption,
          ),
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(
                  () => month = DateTime(month.year, month.month - 1),
                ),
              ),
              Expanded(
                child: Text(
                  monthLabel(month),
                  textAlign: TextAlign.center,
                  style: LedgerTheme.headlineMedium,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(
                  () => month = DateTime(month.year, month.month + 1),
                ),
              ),
            ],
          ),
          Text(
            'Income ${idr(monthly.sum("income"))}  •  Expenses ${idr(monthly.sum("expense"))}',
          ),
          Text(
            'Net ${idr(monthly.net)}  ·  Previous ${idr(previous.net)}',
            style: LedgerTheme.caption,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final s in ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'])
                Expanded(
                  child: Center(child: Text(s, style: LedgerTheme.caption)),
                ),
            ],
          ),
          GridView.count(
            mainAxisExtent: 56,
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (int i = 0; i < offset; i++) const SizedBox.shrink(),
              for (int d = 1; d <= days; d++)
                Builder(
                  builder: (_) {
                    final date = DateTime(month.year, month.month, d);
                    final list = dates[keyOf(date)] ?? [];
                    return InkWell(
                      onTap: () async {
                        if (list.isEmpty) return;
                        await showModalBottomSheet<void>(
                          context: context,
                          builder: (_) => SafeArea(
                            child: ListView(
                              shrinkWrap: true,
                              padding: const EdgeInsets.all(18),
                              children: [
                                Text(keyOf(date)),
                                for (final e in list) TransactionTile(tx: e),
                              ],
                            ),
                          ),
                        );
                      },
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('$d'),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (list.any((e) => e['type'] == 'income'))
                                Text(
                                  '+',
                                  style: TextStyle(color: LedgerTheme.income),
                                ),
                              if (list.any((e) => e['type'] == 'expense'))
                                Text(
                                  '−',
                                  style: TextStyle(color: LedgerTheme.expense),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
            ],
          ),
          ExpansionTile(
            initiallyExpanded: widget.showInsights,
            title: const Text('Monthly trends & estimates'),
            children: [
              for (final text in all.insights(
                DateTime.now(),
                balance: dashboard.mask ? null : widget.balance,
              ))
                ListTile(title: Text(text)),
              const ListTile(
                subtitle: Text(
                  'Estimates use loaded transactions. Loading more history may change the results.',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Filter report', style: LedgerTheme.headlineMedium),
          Text(
            'Filters apply to the list and exports below.',
            style: LedgerTheme.caption,
          ),
          Row(
            children: [
              dateButton(true),
              dateButton(false),
              IconButton(
                tooltip: 'Reset',
                icon: const Icon(Icons.refresh),
                onPressed: () => setState(() {
                  start = end = null;
                  category = account = '';
                  low.clear();
                  high.clear();
                }),
              ),
            ],
          ),
          dropdown('Category', category, categories, (v) => category = v),
          const SizedBox(height: 12),
          dropdown('Account', account, accounts, (v) => account = v),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final c in [low, high])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: TextField(
                      controller: c,
                      onChanged: (_) => setState(() {}),
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: c == low ? 'Min IDR' : 'Max IDR',
                      ),
                    ),
                  ),
                ),
            ],
          ),
          if (invalid)
            const Text('Check the dates and amounts.')
          else ...[
            Text(
              '${report.rows.length} transactions  ·  Net ${idr(report.net)}',
            ),
            const Text(
              'Exports contain unprotected financial data. Share only with trusted recipients.',
            ),
            Row(
              children: [
                for (final x in [false, true])
                  Expanded(
                    child: TextButton.icon(
                      icon: const Icon(Icons.ios_share),
                      onPressed: busy || report.rows.isEmpty
                          ? null
                          : () => export(report, x),
                      label: Text(x ? 'Excel' : 'PDF'),
                    ),
                  ),
              ],
            ),
            for (final e in report.rows.take(100)) TransactionTile(tx: e),
            if (report.rows.length > 100)
              const Text(
                'Preview limited to 100 rows. Exports include all matching entries.',
              ),
          ],
        ],
      ),
    );
  }
}
