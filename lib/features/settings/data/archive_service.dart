import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../../activity/data/ledger_report.dart';

const archiveLimit = 8 * 1024 * 1024;
const _version = 'cuan-v1';
Future<SecretKey> _derive(String password, List<int> salt) => Argon2id(
  memory: 19456,
  parallelism: 1,
  iterations: 2,
  hashLength: 32,
).deriveKeyFromPassword(password: password, nonce: salt);

Future<Uint8List> sealBackup(({String password, Entry payload}) input) async {
  if (input.password.length < 12) throw const FormatException();
  final random = Random.secure();
  final salt = List.generate(16, (_) => random.nextInt(256));
  final key = await _derive(input.password, salt);
  try {
    final data = utf8.encode(jsonEncode(input.payload));
    if (data.length > archiveLimit - 64) throw const FormatException();
    final box = await AesGcm.with256bits().encrypt(
      data,
      secretKey: key,
      aad: utf8.encode(_version),
    );
    return Uint8List.fromList([
      ...utf8.encode(_version),
      ...salt,
      ...box.concatenation(),
    ]);
  } finally {
    key.destroy();
  }
}

Future<Entry> openBackup(({String password, Uint8List bytes}) input) async {
  final b = input.bytes;
  if (b.length > archiveLimit ||
      b.length < 52 ||
      utf8.decode(b.sublist(0, 7)) != _version)
    throw const FormatException();
  final key = await _derive(input.password, b.sublist(7, 23));
  try {
    final box = SecretBox.fromConcatenation(
      b.sublist(23),
      nonceLength: 12,
      macLength: 16,
    );
    final clear = await AesGcm.with256bits().decrypt(
      box,
      secretKey: key,
      aad: utf8.encode(_version),
    );
    return jsonDecode(utf8.decode(clear)) as Entry;
  } finally {
    key.destroy();
  }
}

List<Entry> restoreRows(Entry archive, String owner, List<Entry> existing) {
  if (archive['owner'] != null && archive['owner'] != owner)
    throw const FormatException();
  final body = archive['data'] ?? archive;
  final items = body['transactions'];
  if (items is! List || items.length > 2000) throw const FormatException();
  final ids = existing
      .map((e) => e['sourceId'] ?? e['id'])
      .whereType<String>()
      .toSet();
  final out = <Entry>[];
  for (final row in items) {
    if (row is! Entry) throw const FormatException();
    final id = row['id']?.toString();
    final date = dayOf(row);
    final parsed = DateTime.tryParse(date);
    final amount = num.tryParse('${row["amount"]}');
    if (row['userId'] != null &&
        base64Url.encode(utf8.encode('${row["userId"]}')) != owner)
      throw const FormatException();
    if (id == null ||
        id.isEmpty ||
        id.length > 128 ||
        parsed == null ||
        parsed.toIso8601String().split('T').first != date ||
        parsed.year < 2020 ||
        parsed.isAfter(DateTime.now()) ||
        !['income', 'expense'].contains(row['type']) ||
        amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        amount > 999999999999 ||
        amount % 1 != 0 ||
        '${row['description'] ?? ''}'.length > 500 ||
        categoryOf(row).length > 100)
      throw const FormatException();
    if (!ids.add(id)) continue;
    out.add({
      'sourceId': id,
      'date': date,
      'amount': amount.toInt(),
      'description': '${row['description'] ?? ''}',
      'type': row['type'],
      'category': categoryOf(row),
    });
  }
  return out;
}
