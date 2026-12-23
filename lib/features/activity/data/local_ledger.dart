import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/api/cuan_api.dart';
import 'ledger_report.dart';

/// Never share local drafts between different signed-in users.
class LocalLedger {
  static const storage = FlutterSecureStorage();
  static const active = 'cuan.active_owner.v1';
  static final cipher = AesGcm.with256bits();

  static Future<void> eraseUser(String userId) async {
    if (userId.isEmpty) return;
    final user = base64Url.encode(utf8.encode(userId));
    await storage.delete(key: draftKey(user));
    await storage.delete(key: 'cuan.sessions.$user');
    for (final k in (await storage.readAll()).keys.where(
      (k) => k.startsWith('cuan.photo.$user.'),
    )) {
      await storage.delete(key: k);
    }
    final folder = Directory(
      '${(await getApplicationSupportDirectory()).path}/receipts/$user',
    );
    if (await folder.exists()) await folder.delete(recursive: true);
    if (await storage.read(key: active) == user) await forget();
  }

  static Future<void> forget() async {
    await storage.delete(key: active);
  }

  static Future<String> owner({bool online = false}) async {
    final generation = api.sessionGeneration;
    if (!online) {
      final saved = await storage.read(key: active);
      if (saved != null &&
          saved.isNotEmpty &&
          generation == api.sessionGeneration)
        return saved;
    }
    final response = await api.dio.get('/auth/api/get-session');
    final body = response.data;
    final user = body['data']?['user'] ?? body['user'];
    final id = user?['id']?.toString();
    if (id == null || id.isEmpty || generation != api.sessionGeneration)
      throw StateError('Session unavailable');
    final key = base64Url.encode(utf8.encode(id));
    await storage.write(key: active, value: key);
    if (generation != api.sessionGeneration) {
      await forget();
      throw StateError('Session changed');
    }
    return key;
  }

  static String draftKey(String owner) => 'cuan.entries.1.$owner';
  static Future<List<Entry>> drafts(String owner) async {
    final data = await storage.read(key: draftKey(owner));
    return data == null ? [] : List<Entry>.from(jsonDecode(data) as List);
  }

  static Future<void> store(String owner, List<Entry> items) async {
    if (items.length > 2000) throw StateError('Too many drafts');
    await storage.write(key: draftKey(owner), value: jsonEncode(items));
  }

  static Future<File> _file(String user, String id) async {
    final folder = Directory(
      '${(await getApplicationSupportDirectory()).path}/receipts/$user',
    );
    await folder.create(recursive: true);
    return File('${folder.path}/${base64Url.encode(utf8.encode(id))}.bin');
  }

  static Future<void> attach(String user, String id, Uint8List image) async {
    if (image.length > 5000000) throw StateError('Image too large');
    final file = await _file(user, id);
    final stored = await storage.read(key: 'cuan.photo.$user.$id');
    final key = stored == null
        ? await cipher.newSecretKey()
        : SecretKey(base64Decode(stored));
    final box = await cipher.encrypt(
      image,
      secretKey: key,
      aad: utf8.encode('$user:$id'),
    );
    final temp = File('${file.path}.tmp');
    await temp.writeAsBytes(box.concatenation(), flush: true);
    if (stored == null)
      await storage.write(
        key: 'cuan.photo.$user.$id',
        value: base64Encode(await key.extractBytes()),
      );
    await temp.rename(file.path);
  }

  static Future<Uint8List?> photo(String user, String id) async {
    final file = await _file(user, id);
    final key = await storage.read(key: 'cuan.photo.$user.$id');
    if (key == null || !await file.exists()) return null;
    final box = SecretBox.fromConcatenation(
      await file.readAsBytes(),
      nonceLength: 12,
      macLength: 16,
    );
    return Uint8List.fromList(
      await cipher.decrypt(
        box,
        secretKey: SecretKey(base64Decode(key)),
        aad: utf8.encode('$user:$id'),
      ),
    );
  }

  static Future<void> removePhoto(String user, String id) async {
    final file = await _file(user, id);
    if (await file.exists()) await file.delete();
    await storage.delete(key: 'cuan.photo.$user.$id');
  }
}

int? receiptAmount(String text) {
  final totals = <int>[];
  for (final line in text.split('\n')) {
    if (!RegExp(
          r'\b(grand total|total|tagihan|jumlah bayar)\b',
          caseSensitive: false,
        ).hasMatch(line) ||
        RegExp(
          r'sub\s*total|diskon|kembali|pajak',
          caseSensitive: false,
        ).hasMatch(line))
      continue;
    final match = RegExp(r'(\d{1,3}(?:[., ]\d{3})+|\d+)(?:[.,]00)?\s*$')
        .firstMatch(line.trim());
    if (match != null) {
      final n = int.tryParse(match[1]!.replaceAll(RegExp(r'\D'), ''));
      if (n != null && n > 0 && n <= 999999999999) totals.add(n);
    }
  }
  return totals.lastOrNull;
}
