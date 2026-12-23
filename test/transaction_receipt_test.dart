import 'package:cuan_mobile/features/activity/presentation/transaction_receipt.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';

void main() {
  const row = {
    'date': '2026-01-01',
    'type': 'expense',
    'description': 'Makan',
    'amount': '15000',
  };
  testWidgets('Receipt and print remain available without a photo', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionReceipt(row: row, loadPhoto: () async => null),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Makan'), findsOneWidget);
    expect(find.text('IDR 15,000'), findsOneWidget);
    expect(find.text('No receipt photo attached.'), findsOneWidget);
    expect(find.text('Print receipt'), findsOneWidget);
    const channel = MethodChannel('net.nfet.printing');
    final messenger = tester.binding.defaultBinaryMessenger;
    String? method;
    messenger.setMockMethodCallHandler(channel, (call) async {
      method = call.method;
      throw PlatformException(code: 'no_printer');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.tap(find.text('Print receipt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('System print / PDF'));
    await tester.pumpAndSettle();
    expect(method, 'printPdf');
    await tester.pumpAndSettle();
    expect(find.textContaining('Cannot print'), findsOneWidget);
  });
  testWidgets('Unreadable photo does not hide receipt', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TransactionReceipt(
            row: row,
            loadPhoto: () async => throw StateError('photo'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Cannot open photo.'), findsOneWidget);
    expect(find.text('Print receipt'), findsOneWidget);
  });
  test('sample cannot disclose transaction details or inject ESC commands', () {
    final sample = String.fromCharCodes(thermalReceipt(row, sample: true));
    expect(sample, contains('SAMPLE'));
    expect(sample, isNot(contains('Makan')));
    expect(sample, isNot(contains('IDR 15,000')));
    final real = String.fromCharCodes(
      thermalReceipt({...row, 'description': 'Makan\x1b@\n\x1d'}),
    );
    expect(real, contains('Makan?@??'));
    expect(real, contains('IDR 15,000'));
    expect(real, contains('-' * 32));
    expect(
      String.fromCharCodes(thermalReceipt(row, width: 48)),
      contains('-' * 48),
    );
  });
  testWidgets(
    'thermal print sends only an example after a printer is selected',
    (tester) async {
      const channel = MethodChannel('com.cuan.app/thermal');
      final messenger = tester.binding.defaultBinaryMessenger;
      final calls = <String>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        if (call.method == 'devices')
          return [
            {'id': '00:00:00:00:00:00', 'name': 'Printer QA'},
          ];
        final bytes = String.fromCharCodes(
          call.arguments['bytes'] as List<int>,
        );
        expect(bytes, contains('SAMPLE'));
        expect(bytes, isNot(contains('Makan')));
        return true;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransactionReceipt(row: row, loadPhoto: () async => null),
          ),
        ),
      );
      await tester.pumpAndSettle();
      for (final label in [
        'Print receipt',
        'Test printer without personal data',
        'Printer QA',
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
      }
      expect(calls, ['devices', 'print']);
      expect(find.text('Sample sent to printer.'), findsOneWidget);
    },
  );
  test('Receipt produces PDF for print service', () async {
    for (final format in [
      PdfPageFormat.a4,
      const PdfPageFormat(165, 600, marginAll: 8),
    ]) {
      final data = await receiptPdf(row, format);
      expect(String.fromCharCodes(data.take(4)), '%PDF');
    }
  });
}
