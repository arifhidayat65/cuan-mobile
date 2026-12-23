import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import '../../../core/api/cuan_api.dart';
import '../../../core/utils/format.dart';
import '../data/local_ledger.dart';
import '../data/ledger_report.dart';
import '../bloc/activity_cubit.dart';
import '../../home/bloc/home_cubit.dart';
import 'add_transaction_sheet.dart';
import 'transaction_receipt.dart';

void notice(BuildContext c, String text) {
  if (c.mounted)
    ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(text)));
}

Future<void> scanReceipt(
  BuildContext context,
  TextEditingController amount,
) async {
  try {
    final file = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 1800,
      imageQuality: 85,
    );
    if (file == null) return;
    final reader = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final data = await reader.processImage(
        InputImage.fromFilePath(file.path),
      );
      if (!context.mounted) return;
      final total = receiptAmount(data.text);
      if (total != null) amount.text = total.toString();
      notice(
        context,
        total == null
            ? 'Total not recognized. Enter the amount manually.'
            : 'Check the receipt amount before saving.',
      );
    } finally {
      await reader.close();
      try {
        await File(file.path).delete();
      } on FileSystemException {
        /* Camera output is temporary. */
      }
    }
  } catch (_) {
    notice(context, 'Scanner unavailable. Enter the amount manually.');
  }
}

Future<void> showEntry(BuildContext context, Entry row) async {
  final id = row['id']?.toString();
  if (id == null || id.isEmpty) return;
  final generation = api.sessionGeneration;
  final action = await showModalBottomSheet<String>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text('${row["description"] ?? ""}'),
            subtitle: Text('${dayOf(row)} · ${idr(amountOf(row))}'),
          ),
          for (final option in [
            'View receipt',
            'Attach receipt photo',
            'Remove local photo',
            'Delete transaction',
          ])
            ListTile(
              title: Text(option),
              onTap: () => Navigator.pop(c, option),
            ),
        ],
      ),
    ),
  );
  if (!context.mounted || action == null || generation != api.sessionGeneration)
    return;
  try {
    if (action == 'View receipt') {
      await showDialog<void>(
        context: context,
        builder: (_) => TransactionReceipt(
          row: row,
          loadPhoto: () async {
            final user = await LocalLedger.owner();
            if (generation != api.sessionGeneration) return null;
            final bytes = await LocalLedger.photo(user, id);
            return generation == api.sessionGeneration ? bytes : null;
          },
        ),
      );
      return;
    }
    if (action == 'Delete transaction') {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Delete this transaction?'),
          content: Text('${dayOf(row)} • ${idr(amountOf(row))}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      );
      if (!context.mounted || confirm != true) return;
      var undo = false;
      final result = await ScaffoldMessenger.of(context)
          .showSnackBar(
            SnackBar(
              persist: false,
              content: const Text('Transaction pending deletion'),
              duration: const Duration(seconds: 6),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => undo = true,
              ),
            ),
          )
          .closed;
      if (!context.mounted ||
          undo ||
          result != SnackBarClosedReason.timeout ||
          generation != api.sessionGeneration)
        return;
      await api.dio.delete('/api/transactions/${Uri.encodeComponent(id)}');
      if (!context.mounted || generation != api.sessionGeneration) return;
      context.read<ActivityCubit>().load();
      context.read<HomeCubit>().load();
      notice(context, 'Transaction deleted.');
      final user = await LocalLedger.owner();
      if (generation == api.sessionGeneration)
        await LocalLedger.removePhoto(user, id);
      return;
    }
    final user = await LocalLedger.owner();
    if (!context.mounted || generation != api.sessionGeneration) return;
    if (action == 'Attach receipt photo') {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        imageQuality: 80,
      );
      if (file == null ||
          !context.mounted ||
          generation != api.sessionGeneration)
        return;
      await LocalLedger.attach(user, id, await file.readAsBytes());
      notice(context, 'Photo encrypted and saved on this device.');
    } else if (action == 'Remove local photo') {
      await LocalLedger.removePhoto(user, id);
      notice(context, 'Attachment removed.');
    }
  } catch (_) {
    notice(context, 'Action incomplete. Refresh before trying again.');
  }
}

class DraftsPage extends StatefulWidget {
  const DraftsPage({super.key});
  @override
  State<DraftsPage> createState() => _DraftsPageState();
}

class _DraftsPageState extends State<DraftsPage> {
  late String user;
  List<Entry>? rows;
  bool failed = false, busy = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      user = await LocalLedger.owner();
      final result = await LocalLedger.drafts(user);
      if (mounted) setState(() => rows = result);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> handle(Entry row, bool send) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      if (send) {
        if (await LocalLedger.owner(online: true) != user || !mounted) return;
        if (!await AddTransactionSheet.show(context, draft: row)) return;
        if (mounted) {
          context.read<ActivityCubit>().load();
          context.read<HomeCubit>().load();
        }
      } else {
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('Discard this draft?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Discard'),
              ),
            ],
          ),
        );
        if (ok != true) return;
      }
      final next = List<Entry>.of(rows!)..remove(row);
      await LocalLedger.store(user, next);
      if (mounted) setState(() => rows = next);
    } catch (_) {
      notice(context, 'Check your connection and history before resending.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Offline drafts')),
    body: ListView(
      padding: const EdgeInsets.all(18),
      children: [
        Text(
          failed ? 'Connect to the internet to identify your account.' : 'Drafts stay on this device. Review for duplicates before sending online.',
        ),
        if (rows?.isEmpty == true) const ListTile(title: Text('No drafts yet')),
        for (final row in rows ?? <Entry>[])
          ListTile(
            enabled: !busy,
            title: Text('${row["description"] ?? ""}  ${idr(amountOf(row))}'),
            subtitle: Text('${dayOf(row)} • ${categoryOf(row)}'),
            onTap: () => handle(row, true),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline),
              onPressed: busy ? null : () => handle(row, false),
            ),
          ),
      ],
    ),
  );
}
