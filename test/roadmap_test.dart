import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:cuan_mobile/features/activity/data/ledger_report.dart';
import 'package:cuan_mobile/features/activity/data/local_ledger.dart';
import 'package:cuan_mobile/features/activity/presentation/report_page.dart';
import 'package:cuan_mobile/features/settings/data/archive_service.dart';
import 'package:cuan_mobile/features/settings/presentation/personalization.dart';
import 'package:cuan_mobile/features/settings/bloc/theme_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final row = <String, dynamic>{
    'id': 'x',
    'date': '2025-01-03',
    'type': 'expense',
    'category': 'Jajan',
    'amount': 12500,
    'description': '=A1<&',
    'accountId': 'a',
  };
  final report = LedgerReport([
    row,
    {...row, 'id': 'z'},
    {...row, 'type': 'income', 'amount': 50000},
  ]);
  test('report dates, accounts, ranges and duplicate signal', () {
    expect(report.net, 25000);
    expect(report.month(DateTime(2024, 12)).rows, isEmpty);
    expect(report.insights(DateTime(2025, 1, 12)).join(), contains('duplicate expenses'));
    expect(
      const LedgerFilter(
        min: 12500,
        max: 12500,
        account: 'a',
        category: 'Jajan',
        start: '2025-01-03',
        end: '2025-01-03',
      ).matches(row),
      isTrue,
    );
    expect(const LedgerFilter(account: 'b').matches(row), isFalse);
    expect(const LedgerFilter(end: '2024-12-31').matches(row), isFalse);
  });
  test('XLSX contains literal user text and numeric amounts', () {
    final file = ZipDecoder().decodeBytes(report.xlsx({}));
    final xml = utf8.decode(file.findFile('xl/worksheets/sheet1.xml')!.content);
    expect(xml, contains('=A1&lt;&amp;'));
    expect(xml, isNot(contains('<f>')));
    expect(xml, contains('<v>12500</v>'));
  });
  test('PDF export succeeds with embedded font', () async {
    final bytes = await report.pdf({});
    expect(ascii.decode(bytes.take(4).toList()), '%PDF');
  });
  test('OCR identifies totals but ignores subtotal and change', () {
    expect(
      receiptAmount('SUB TOTAL 1.000\nTOTAL Rp 42.500,00\nKembali 7.500'),
      42500,
    );
    expect(receiptAmount('Subtotal 100.000'), isNull);
  });
  test('import rejects foreign data, invalid dates and duplicate ids', () {
    expect(
      restoreRows(
        {
          'transactions': [row, row],
        },
        'user',
        [],
      ),
      hasLength(1),
    );
    expect(
      restoreRows(
        {
          'transactions': [row],
        },
        'user',
        [row],
      ),
      isEmpty,
    );
    expect(
      () => restoreRows(
        {
          'owner': 'other',
          'transactions': [row],
        },
        'user',
        [],
      ),
      throwsFormatException,
    );
    for (final bad in [
      {'amount': -1},
      {'date': '2025-02-31'},
      {'type': 'invalid'},
      {'userId': 'other'},
    ]) {
      expect(
        () => restoreRows(
          {
            'transactions': [
              {...row, ...bad},
            ],
          },
          'user',
          [],
        ),
        throwsFormatException,
      );
    }
  });
  test('authenticated archive round-trip and modification rejection', () async {
    const password = 'unit test phrase only';
    final bytes = await sealBackup((
      password: password,
      payload: <String, dynamic>{
        'transactions': [row],
      },
    ));
    expect(
      (await openBackup((password: password, bytes: bytes)))['transactions'],
      [row],
    );
    final changed = Uint8List.fromList(bytes);
    changed.last ^= 1;
    await expectLater(
      openBackup((password: password, bytes: changed)),
      throwsA(anything),
    );
  }, timeout: const Timeout(Duration(minutes: 3)));
  test(
    'dashboard order, mask, hidden menus and theme mode persist independently',
    () async {
      SharedPreferences.setMockInitialValues({});
      final base = DashboardPreferences()
        ..mask = true
        ..compact = true
        ..hidden = {'AI'}
        ..order = DashboardPreferences.sections.reversed.toList();
      await base.save();
      final next = DashboardPreferences();
      await next.load();
      expect(next.order.first, 'Activity');
      expect(next.hidden, {'AI'});
      expect(next.mask, isTrue);
      final mode = ThemeCubit();
      await mode.load();
      await mode.followSystem(true);
      await mode.saveColor(0x123456);
      await mode.followSystem(false);
      expect(mode.state.seed, 0x123456);
      expect(mode.state.dark, isTrue);
      await mode.close();
    },
  );
  test('a new login cannot inherit widget balance consent', () async {
    SharedPreferences.setMockInitialValues({
      'home.widget': true,
      'home.mask': true,
    });
    final before = DashboardPreferences();
    await before.load();
    expect(before.widgetBalance, isTrue);
    await before.resetWidgetConsent();
    final after = DashboardPreferences();
    await after.load();
    expect(before.widgetBalance, isFalse);
    expect(after.widgetBalance, isFalse);
    expect(after.mask, isTrue);
  });
  testWidgets('calendar and filter render on narrow screens', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: ReportPage(rows: report.rows, accounts: const [], balance: 100),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Reports & calendar'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
