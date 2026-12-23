import 'dart:typed_data';

import 'package:flutter/services.dart'
    show rootBundle, MethodChannel, PlatformException;
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../../core/utils/format.dart';
import '../data/ledger_report.dart';

List<String> receiptLines(Entry row) => [
  dayOf(row),
  categoryOf(row),
  if ((row['description'] ?? '').toString().trim().isNotEmpty)
    row['description'].toString().trim(),
  row['type'] == 'income' ? 'Income' : 'Expense',
  idr(amountOf(row)),
];

String receiptNo(Entry row) {
  final id = (row['id'] ?? '').toString().replaceAll(
    RegExp('[^a-zA-Z0-9]'),
    '',
  );
  return id.isEmpty
      ? '-'
      : id.substring(0, id.length.clamp(0, 8)).toUpperCase();
}

Uint8List thermalReceipt(Entry row, {bool sample = false, int width = 32}) {
  final lines = sample
      ? [
          '00/00/0000',
          'Printer test',
          'SAMPLE - NOT A TRANSACTION',
          'Test',
          'IDR 12,500',
        ]
      : receiptLines(row);
  final out = <int>[27, 64, 27, 97, 1, 27, 69, 1, 29, 33, 17];
  void text(String raw) {
    // Keep all user text out of the ESC/POS command range.
    final line = raw.replaceAll(RegExp(r'[^ -~]'), '?');
    for (var i = 0; i < line.length; i += width) {
      out.addAll(
        line.substring(i, (i + width).clamp(0, line.length)).codeUnits,
      );
      out.add(10);
    }
  }

  text('CUAN');
  out.addAll([29, 33, 0, 27, 69, 0]);
  text(sample ? 'SAMPLE' : 'TRANSACTION RECEIPT');
  text('-' * width);
  out.addAll([27, 97, 0]);
  text('No. ${sample ? "TEST" : receiptNo(row)}');
  for (final line in lines.take(lines.length - 2)) {
    text(line);
  }
  text('-' * width);
  out.addAll([27, 97, 1, 27, 69, 1]);
  text('TOTAL / ${lines[lines.length - 2].toUpperCase()}');
  if (lines.last.length <= width ~/ 2) out.addAll([29, 33, 17]);
  text(lines.last);
  out.addAll([29, 33, 0, 27, 69, 0]);
  text('-' * width);
  text(sample ? 'CUAN PRINT TEST' : 'Thank you');
  out.addAll([10, 10, 10, 10]);
  return Uint8List.fromList(out);
}

Future<Uint8List> receiptPdf(Entry row, PdfPageFormat format) async {
  final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter.ttf'));
  final pdf = pw.Document();
  pdf.addPage(
    pw.MultiPage(
      pageFormat: format,
      theme: pw.ThemeData.withFont(base: font, bold: font),
      build: (_) => [
        pw.Center(child: pw.Text('CUAN', style: pw.TextStyle(fontSize: 20))),
        pw.Center(
          child: pw.Text(
            'TRANSACTION RECEIPT',
            style: pw.TextStyle(fontSize: 9),
          ),
        ),
        pw.Divider(),
        pw.Text('No. ${receiptNo(row)}'),
        for (final line in receiptLines(row).take(receiptLines(row).length - 1))
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 5),
            child: pw.Text(line),
          ),
        pw.Divider(),
        pw.Text('TOTAL', style: pw.TextStyle(fontSize: 10)),
        pw.Text(idr(amountOf(row)), style: pw.TextStyle(fontSize: 17)),
        pw.Divider(),
        pw.Center(child: pw.Text('Thank you')),
      ],
    ),
  );
  return pdf.save();
}

class TransactionReceipt extends StatefulWidget {
  const TransactionReceipt({
    super.key,
    required this.row,
    required this.loadPhoto,
  });
  final Entry row;
  final Future<Uint8List?> Function() loadPhoto;

  @override
  State<TransactionReceipt> createState() => _TransactionReceiptState();
}

class _TransactionReceiptState extends State<TransactionReceipt> {
  late final photo = widget.loadPhoto();
  bool busy = false;
  String? error;

  static const thermal = MethodChannel('com.cuan.app/thermal');
  String? sent;
  Future<void> choosePrint() async {
    if (busy) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in [
              ('thermal', 'Bluetooth printer', Icons.bluetooth),
              ('pdf', 'System print / PDF', Icons.picture_as_pdf_outlined),
              (
                'test',
                'Test printer without personal data',
                Icons.receipt_long_outlined,
              ),
            ])
              ListTile(
                leading: Icon(option.$3),
                title: Text(option.$2),
                onTap: () => Navigator.pop(sheet, option.$1),
              ),
          ],
        ),
      ),
    );
    if (!mounted || choice == null) return;
    setState(() {
      sent = null;
      error = null;
    });
    if (choice == 'pdf') return printTransaction();
    final sample = choice == 'test';
    setState(() => busy = true);
    try {
      final list = await thermal.invokeListMethod<dynamic>('devices') ?? [];
      if (!mounted) return;
      if (list.isEmpty) {
        setState(
          () =>
              error = 'Pair your printer in Android Bluetooth settings first.',
        );
        return;
      }
      var width = 32;
      final device = await showDialog<String>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (ctx, change) => AlertDialog(
            scrollable: true,
            title: Text(sample ? 'Print sample' : 'Print transaction'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  children: [
                    for (final n in [32, 48])
                      ChoiceChip(
                        label: Text(n == 32 ? '58 mm' : '80 mm'),
                        selected: width == n,
                        onSelected: (_) => change(() => width = n),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text('Select a printer to print immediately.'),
                for (final d in list)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.print_outlined),
                    title: Text(d['name'] as String),
                    subtitle: Text(
                      (d['id'] as String).split(':').skip(4).join(':'),
                    ),
                    onTap: () => Navigator.pop(dialog, d['id'] as String),
                  ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Cancel'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || device == null) return;
      final ok = await thermal.invokeMethod<bool>('print', {
        'id': device,
        'bytes': thermalReceipt(widget.row, sample: sample, width: width),
      });
      if (ok != true) throw StateError('print');
      if (mounted)
        setState(
          () => sent = sample
              ? 'Sample sent to printer.'
              : 'Receipt sent to printer.',
        );
    } catch (e) {
      if (mounted)
        setState(
          () => error = switch (e is PlatformException ? e.code : '') {
            'OFF' => 'Turn on Bluetooth to print.',
            'PERMISSION' => 'Allow Nearby devices in Android settings.',
            _ => 'Could not print. Check the connection and printer paper.',
          },
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> printTransaction() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final row = widget.row;
      final printed = await Printing.layoutPdf(
        name: 'Cuan receipt',
        onLayout: (format) => receiptPdf(row, format),
      );
      if (!printed && mounted)
        setState(() => error = 'Printing canceled or unavailable.');
    } catch (_) {
      if (mounted)
        setState(
          () => error = 'Cannot print. Check your device print service.',
        );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    contentPadding: const EdgeInsets.fromLTRB(18, 20, 18, 6),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 320,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 20),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: Theme.of(context).colorScheme.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'CUAN',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.primary,
                  fontSize: 25,
                  letterSpacing: 5,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const Text(
                'TRANSACTION RECEIPT',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 10, letterSpacing: 2),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Text('No. ${receiptNo(widget.row)}'),
                  Text(dayOf(widget.row)),
                ],
              ),
              const TicketRule(),
              Text(
                categoryOf(widget.row),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              if ((widget.row['description'] ?? '')
                  .toString()
                  .trim()
                  .isNotEmpty)
                Text(widget.row['description'].toString().trim()),
              const TicketRule(),
              Text(
                widget.row['type'] == 'income'
                    ? 'TOTAL INCOME'
                    : 'TOTAL EXPENSE',
                style: const TextStyle(
                  fontSize: 11,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                idr(amountOf(widget.row)),
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const TicketRule(),
              const Text(
                'Thank you',
                textAlign: TextAlign.center,
                style: TextStyle(fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (sent != null)
          Text(
            sent!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
        FutureBuilder<Uint8List?>(
          future: photo,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done)
              return const LinearProgressIndicator();
            if (snapshot.hasError) return const Text('Cannot open photo.');
            final bytes = snapshot.data;
            if (bytes == null) return const Text('No receipt photo attached.');
            return TextButton.icon(
              icon: const Icon(Icons.photo_outlined),
              label: const Text('View receipt photo'),
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => Dialog(
                  child: InteractiveViewer(
                    child: Image.memory(
                      bytes,
                      errorBuilder: (_, _, _) =>
                          const Text('Cannot open photo.'),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton.icon(
        onPressed: busy ? null : choosePrint,
        icon: const Icon(Icons.print_outlined),
        label: Text(busy ? 'Processing…' : 'Print receipt'),
      ),
    ],
  );
}

class TicketRule extends StatelessWidget {
  const TicketRule({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      children: List.generate(
        24,
        (_) => Expanded(
          child: Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            color: Theme.of(context).colorScheme.outline,
          ),
        ),
      ),
    ),
  );
}
