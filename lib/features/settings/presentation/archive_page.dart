import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:file_selector/file_selector.dart' show openFile;
import 'package:share_plus/share_plus.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/cuan_api.dart';
import '../../activity/data/local_ledger.dart';
import '../data/archive_service.dart';

class ArchivePage extends StatefulWidget {
  const ArchivePage({super.key});
  @override
  State<ArchivePage> createState() => _ArchivePageState();
}

class _ArchivePageState extends State<ArchivePage> {
  final password = TextEditingController();
  bool busy = false;
  String message = '';
  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  Future<void> run(bool restore) async {
    if (busy) return;
    final generation = api.sessionGeneration;
    bool current() => mounted && generation == api.sessionGeneration;
    setState(() {
      busy = true;
      message = '';
    });
    try {
      final owner = await LocalLedger.owner(online: true);
      if (!current()) return;
      if (restore) {
        final file = await openFile();
        if (file == null || !current()) return;
        if (await file.length() > archiveLimit) throw const FormatException();
        final bytes = await file.readAsBytes();
        if (bytes.length > archiveLimit || !current())
          throw const FormatException();
        final legacy = file.name.toLowerCase().endsWith('.json');
        final data = legacy
            ? jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>
            : await compute(openBackup, (
                password: password.text,
                bytes: bytes,
              ));
        if (!current()) return;
        final drafts = await LocalLedger.drafts(owner);
        final live = await api.transactions(limit: 2000);
        final rows = restoreRows(data, owner, [...drafts, ...live]);
        if (!current()) return;
        if (rows.isEmpty) {
          message = 'No new transactions to review.';
          return;
        }
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Import ${rows.length} drafts?'),
            content: Text(
              '${legacy ? "Use JSON from a trusted source. " : ""}Check for duplicates and select an account and category before sending each transaction. Balances will not change automatically.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Import drafts'),
              ),
            ],
          ),
        );
        if (confirm != true || !current()) return;
        await LocalLedger.store(owner, [...drafts, ...rows]);
        message =
            'Go to Activity → Offline drafts to review ${rows.length} transactions.';
      } else {
        if (password.text.length < 12) {
          message = 'Use at least 12 characters.';
          return;
        }
        final payload = await api.backupExport();
        if (payload.isEmpty || payload['success'] == false)
          throw const FormatException();
        if (!current()) return;
        final bytes = await compute(sealBackup, (
          password: password.text,
          payload: {...payload, 'owner': owner},
        ));
        if (!current()) return;
        await SharePlus.instance.share(
          ShareParams(
            files: [
              XFile.fromData(bytes, mimeType: 'application/octet-stream'),
            ],
            fileNameOverrides: [
              'cuan-${DateTime.now().millisecondsSinceEpoch}.cuan',
            ],
          ),
        );
        message = 'Check where the backup was saved.';
      }
    } catch (_) {
      message =
          'Check your connection, account, password, file format, and size.';
    } finally {
      if (mounted) {
        password.clear();
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Backup & recovery')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Choose a long, unique password. Store it separately. Lost passwords cannot be recovered. Backups include server data only. Local drafts and photos stay on this device.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: password,
          enabled: !busy,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Password for .cuan file',
          ),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : () => run(false),
          child: const Text('Create encrypted backup'),
        ),
        const Divider(height: 36),
        const Text(
          'Import up to 2,000 transactions from .cuan or legacy JSON into drafts. Maximum size 8 MB. Existing data is preserved. An internet connection is needed to check your account and history.',
        ),
        OutlinedButton(
          onPressed: busy ? null : () => run(true),
          child: const Text('Choose file to review'),
        ),
        if (busy) const LinearProgressIndicator(),
        if (message.isNotEmpty) Text(message),
      ],
    ),
  );
}
