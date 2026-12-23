import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/api/cuan_api.dart';

/// Thrown when a backup cannot be completed (export or file write failed).
class BackupException implements Exception {
  BackupException(this.message);

  final String message;

  @override
  String toString() => 'BackupException: $message';
}

/// Result of a successful backup: the saved file.
class BackupResult {
  BackupResult({required this.fileName, required this.filePath});

  final String fileName;
  final String filePath;
}

/// Creates a temporary, user-authorized export for the system share sheet.
class BackupService {
  BackupService({
    Future<Map<String, dynamic>> Function()? exportData,
    Future<Directory> Function()? documentsDir,
    Future<void> Function(String path)? shareFile,
  }) : _exportData = exportData ?? (() => api.backupExport()),
       _documentsDir = documentsDir ?? getTemporaryDirectory,
       _shareFile = shareFile ?? _nativeShareFile;

  final Future<Map<String, dynamic>> Function() _exportData;
  final Future<Directory> Function() _documentsDir;
  final Future<void> Function(String) _shareFile;

  static const MethodChannel _channel = MethodChannel('com.cuan.app/share');

  static Future<void> _nativeShareFile(String path) async {
    if (!Platform.isAndroid && !Platform.isIOS)
      throw UnsupportedError('shareFile');
    await _channel.invokeMethod<void>('shareFile', {'path': path});
    // Keep the URI valid long enough for the receiving application to read it.
    Timer(const Duration(minutes: 10), () => _remove(File(path)));
  }

  static Future<void> _remove(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException {
      // Retry on next startup or logout.
    }
  }

  static Future<void> cleanup() async {
    try {
      final dir = Directory('${(await getTemporaryDirectory()).path}/backups');
      if (await dir.exists()) {
        await for (final item in dir.list(followLinks: false)) {
          if (item is File &&
              item.uri.pathSegments.last.startsWith('cuan-backup-')) {
            await _remove(item);
          }
        }
      }
    } catch (_) {
      // A cache failure must not prevent login or logout.
    }
  }

  Future<BackupResult> backup() async {
    late final File file;
    late final String fileName;
    final generation = api.sessionGeneration;
    try {
      final data = await _exportData();
      if (generation != api.sessionGeneration) throw StateError('Expired');
      final dir = Directory('${(await _documentsDir()).path}/backups');
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .split('.')
          .first;
      fileName = 'cuan-backup-$stamp.json';
      await dir.create(recursive: true);
      file = File('${dir.path}/$fileName');
      await file.create(exclusive: true);
      try {
        await file.writeAsString(jsonEncode(data));
        if (generation != api.sessionGeneration) throw StateError('Expired');
        await _shareFile(file.path);
      } catch (_) {
        await _remove(file);
        throw BackupException(
          'Export failed. Check device storage and sharing apps.',
        );
      }
    } on BackupException {
      rethrow;
    } catch (_) {
      throw BackupException('Cannot prepare export. Try again.');
    }
    return BackupResult(fileName: fileName, filePath: file.path);
  }
}
