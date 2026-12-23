import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:flutter/services.dart' show rootBundle;

import '../../../core/utils/format.dart';

typedef Entry = Map<String, dynamic>;
num amountOf(Entry t) => num.tryParse('${t['amount']}')?.abs() ?? 0;
String dayOf(Entry t) => (t['date'] ?? '').toString().split('T').first;
String categoryOf(Entry t) => (t['category'] ?? 'Other').toString();

class LedgerFilter {
  const LedgerFilter({
    this.start = '',
    this.end = '',
    this.category = '',
    this.account = '',
    this.min,
    this.max,
  });
  final String start, end, category, account;
  final num? min, max;
  bool matches(Entry t) {
    final date = dayOf(t), value = amountOf(t);
    return (start.isEmpty || date.compareTo(start) >= 0) &&
        (end.isEmpty || date.compareTo(end) <= 0) &&
        (category.isEmpty || categoryOf(t) == category) &&
        (account.isEmpty || account == t['accountId']) &&
        (min == null || value >= min!) &&
        (max == null || value <= max!);
  }
}

class LedgerReport {
  LedgerReport(this.rows);
  final List<Entry> rows;
  num sum(String type) => rows
      .where((e) => e['type'] == type)
      .fold<num>(0, (s, e) => s + amountOf(e));
  num get net => sum('income') - sum('expense');
  LedgerReport month(DateTime d) => LedgerReport(
    rows.where((e) => dayOf(e).startsWith('${monthKey(d)}-')).toList(),
  );
  List<String> insights(DateTime now, {num? balance}) {
    final current = month(now);
    final expenses = current.rows.where((e) => e['type'] == 'expense').toList();
    final total = current.sum('expense');
    final previous = month(DateTime(now.year, now.month - 1)).sum('expense');
    final remaining = DateTime(now.year, now.month + 1, 0).day - now.day;
    final groups = <String, num>{}, weekdays = List<num>.filled(7, 0);
    final seen = <String>{};
    var repeated = 0;
    for (final e in expenses) {
      final name = categoryOf(e), amount = amountOf(e);
      groups[name] = (groups[name] ?? 0) + amount;
      final date = DateTime.tryParse(dayOf(e));
      if (date != null) weekdays[date.weekday - 1] += amount;
      if (!seen.add(
        jsonEncode([
          dayOf(e),
          e['accountId'],
          amount,
          name,
          '${e['description']}'.trim().toLowerCase(),
        ]),
      ))
        repeated++;
    }
    final sorted = expenses.map(amountOf).toList()..sort();
    final top = groups.keys.fold<String>(
      '',
      (a, b) => (groups[a] ?? 0) > groups[b]! ? a : b,
    );
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final peak = weekdays.reduce((a, b) => a > b ? a : b);
    return [
      'Spending this month: ${idr(total)}. Last month: ${idr(previous)}.',
      if (balance != null && now.day >= 3 && expenses.length >= 3)
        'Estimated month-end balance: ${idr(balance + current.net / now.day * remaining)} if daily cash flow stays the same.',
      if (total > 0)
        'Top category: $top. Cutting this by 10% would save ${idr(groups[top]! * .1)}.',
      if (peak > 0)
        'You spent the most on ${days[weekdays.indexOf(peak)]} (${idr(peak)}).',
      if (repeated > 0)
        'Possible duplicate expenses: $repeated. Check dates, accounts, and amounts before deleting.',
      if (sorted.length >= 5 && sorted.last > 3 * sorted[sorted.length ~/ 2])
        'An expense of ${idr(sorted.last)} was over three times the monthly median.',
    ];
  }

  List<List<String>> table(Map<String, String> names) => [
    ['Date', 'Type', 'Category', 'Account', 'Note', 'Amount (IDR)'],
    for (final t in rows)
      [
        dayOf(t),
        t['type'] == 'income' ? 'Income' : 'Expenses',
        categoryOf(t),
        names[t['accountId']] ?? '${t['accountName'] ?? '-'}',
        '${t['description'] ?? ''}',
        amountOf(t).toString(),
      ],
  ];

  Future<Uint8List> pdf(Map<String, String> names) async {
    final doc = pw.Document();
    final font = pw.Font.ttf(await rootBundle.load('assets/fonts/Inter.ttf'));
    final data = table(names);
    doc.addPage(
      pw.MultiPage(
        maxPages: 500,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        build: (_) => [
          pw.Text(
            'Cuan    /    Transaction report',
            style: pw.TextStyle(fontSize: 20),
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            '${rows.length} transactions     Income ${idr(sum("income"))}     Expenses ${idr(sum("expense"))}',
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: data.first,
            data: data.skip(1).toList(),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerStyle: const pw.TextStyle(fontSize: 9),
          ),
        ],
      ),
    );
    return doc.save();
  }

  Uint8List xlsx(Map<String, String> names) {
    final archive = Archive();
    void add(String path, String xml) => archive.addFile(
      ArchiveFile.string(path, '<?xml version="1.0" encoding="UTF-8"?>$xml'),
    );
    const ns = 'http://schemas.openxmlformats.org';
    const rel = '$ns/officeDocument/2006/relationships';
    const main = '$ns/spreadsheetml/2006/main';
    add(
      '[Content_Types].xml',
      '<Types xmlns="$ns/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/></Types>',
    );
    void link(String file, String type, String target) => add(
      file,
      '<Relationships xmlns="$ns/package/2006/relationships"><Relationship Id="rId1" Type="$rel/$type" Target="$target"/></Relationships>',
    );
    link('_rels/.rels', 'officeDocument', 'xl/workbook.xml');
    link('xl/_rels/workbook.xml.rels', 'worksheet', 'worksheets/sheet1.xml');
    add(
      'xl/workbook.xml',
      '<workbook xmlns="$main" xmlns:r="$rel"><sheets><sheet name="Transactions" sheetId="1" r:id="rId1"/></sheets></workbook>',
    );
    final out = StringBuffer(
      '<worksheet xmlns="$main"><cols><col min="1" max="6" width="22" customWidth="1"/></cols><sheetData>',
    );
    for (final (i, row) in table(names).indexed) {
      out.write('<row>');
      for (final (j, value) in row.indexed) {
        final clean = const HtmlEscape(HtmlEscapeMode.element).convert(
          value.replaceAll(RegExp(r'[\x00-\x08\x0b\x0c\x0e-\x1f]'), ''),
        );
        out.write(
          i > 0 && j == 5
              ? '<c><v>$clean</v></c>'
              : '<c t="inlineStr"><is><t>$clean</t></is></c>',
        );
      }
      out.write('</row>');
    }
    add('xl/worksheets/sheet1.xml', '$out</sheetData></worksheet>');
    return ZipEncoder().encodeBytes(archive);
  }
}
