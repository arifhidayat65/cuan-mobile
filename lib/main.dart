import 'features/settings/presentation/personalization.dart';

import 'dart:async';

import 'features/settings/data/backup_service.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'app.dart';
import 'core/api/cuan_api.dart';
import 'core/pro/pro_service.dart';
import 'core/theme/ledger_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: LedgerTheme.bg,
    ),
  );
  runApp(StartupGate(initialize: _initialize, child: const CuanApp()));
}

Future<void> _initialize() async {
  unawaited(BackupService.cleanup());
  await Future.wait([
    api.init(),
    dashboard.load(),
    ProService.instance.init(),
  ]);
  // AuthBloc starts notifications only for a verified or restored session.
}

/// Keep platform storage and cookie migration off the first frame's critical
/// path. Do not mount any repositories or routes before initialization succeeds.
class StartupGate extends StatefulWidget {
  const StartupGate({super.key, required this.initialize, required this.child});

  final Future<void> Function() initialize;
  final Widget child;

  @override
  State<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends State<StartupGate> {
  late Future<void> _ready;

  @override
  void initState() {
    super.initState();
    _ready = _start();
  }

  Future<void> _start() async {
    await WidgetsBinding.instance.endOfFrame;
    if (mounted) await widget.initialize();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: _ready,
    builder: (_, snapshot) {
      if (snapshot.connectionState == ConnectionState.done) {
        if (!snapshot.hasError) return widget.child;
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: LedgerTheme.current,
          home: Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unable to open Cuan.'),
                  TextButton(
                    onPressed: () => setState(() {
                      _ready = _start();
                    }),
                    child: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
        );
      }
      return Directionality(
        textDirection: TextDirection.ltr,
        child: ColoredBox(
          color: LedgerTheme.bg,
          child: Center(
            child: CircularProgressIndicator(color: LedgerTheme.accent),
          ),
        ),
      );
    },
  );
}
