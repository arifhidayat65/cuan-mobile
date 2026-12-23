import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cuan_mobile/core/theme/ledger_theme.dart';
import 'package:cuan_mobile/features/activity/presentation/activity_page.dart';
import 'package:cuan_mobile/features/activity/presentation/report_page.dart';
import 'package:cuan_mobile/features/activity/presentation/transaction_receipt.dart';
import 'package:cuan_mobile/features/activity/data/activity_repository.dart';
import 'package:cuan_mobile/features/activity/bloc/activity_cubit.dart';
import 'package:cuan_mobile/features/settings/bloc/theme_cubit.dart';
import 'package:cuan_mobile/features/settings/presentation/theme_page.dart';

final entries = <Map<String, dynamic>>[
  for (final (i, e) in [
    ('Coffee', 'Morning coffee', 25000),
    ('Transit', 'Train pass', 70000),
    ('Income', 'Freelance project', 650000),
    ('Groceries', 'Weekly market', 118000),
    ('Dining', 'Lunch with friends', 92000),
    ('Books', 'Bookstore', 45000),
    ('Income', 'Tutoring', 275000),
    ('Home', 'Household supplies', 57000),
    ('Travel', 'Bus ticket', 60000),
  ].indexed)
    {
      'id': 'DEMO000$i',
      'category': e.$1,
      'description': e.$2,
      'type': e.$1 == 'Income' ? 'income' : 'expense',
      'amount': e.$3,
      'date': DateTime.now()
          .subtract(Duration(days: i))
          .toIso8601String()
          .split('T')
          .first,
    },
];

class Demo extends ActivityRepository {
  @override
  Future<List<Map<String, dynamic>>> transactions({int limit = 100}) async =>
      entries;
}

void main() {
  testWidgets('Render Cuan store screens with synthetic entries', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1200, 2133);
    tester.view.devicePixelRatio = 3;
    final folder = Directory(Platform.environment['CUAN_SCREENSHOTS']!);
    await tester.runAsync(() async {
      for (final (family, file) in [
        ('Inter', 'Inter'),
        ('Playfair Display', 'PlayfairDisplay'),
        ('MaterialIcons', 'MaterialIcons-Regular'),
      ]) {
        final loader = FontLoader(family)
          ..addFont(
            rootBundle.load(
              family == 'MaterialIcons'
                  ? 'fonts/$file.otf'
                  : 'assets/fonts/$file.ttf',
            ),
          );
        await loader.load();
      }
    });
    final mark = await tester.runAsync(() async {
      final file = Directory('assets/icon')
          .listSync()
          .whereType<File>()
          .singleWhere((f) => f.path.endsWith('.webp'));
      final codec = await ui.instantiateImageCodec(await file.readAsBytes());
      return (await codec.getNextFrame()).image;
    });
    for (final banner in [false, true]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = banner
          ? const Size(1024, 500)
          : const Size(512, 512);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ColoredBox(
              color: const Color(0xfffaf7f0),
              child: banner
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        RawImage(
                          image: mark,
                          width: 236,
                          height: 236,
                          fit: BoxFit.cover,
                        ),
                        const SizedBox(width: 52),
                        const Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Cuan',
                              style: TextStyle(
                                fontFamily: 'Playfair Display',
                                fontSize: 96,
                                color: Color(0xff15263f),
                                height: 1.18,
                                inherit: false,
                              ),
                            ),
                            SizedBox(height: 22),
                            Text(
                              'Track expenses. Plan your budget.',
                              style: TextStyle(
                                fontFamily: 'Inter',
                                fontSize: 30,
                                color: Color(0xff1642be),
                                inherit: false,
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  : RawImage(image: mark, fit: BoxFit.cover),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.runAsync(() async {
        final img =
            await (key.currentContext!.findRenderObject()
                    as RenderRepaintBoundary)
                .toImage();
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('${folder.path}/${banner ? "Feature" : "Icon"}.png')
            .writeAsBytes(data!.buffer.asUint8List());
        img.dispose();
      });
    }
    tester.view.devicePixelRatio = 3;
    tester.view.physicalSize = const Size(1200, 2133);
    for (final name in ['Activity', 'Receipt', 'Report', 'Theme']) {
      LedgerTheme.setDark(name == 'Theme');
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: LedgerTheme.current,
            home: switch (name) {
              'Report' => ReportPage(
                rows: entries,
                accounts: const [],
                balance: 460000,
              ),
              'Theme' => BlocProvider(
                create: (_) => ThemeCubit(),
                child: const ThemePage(),
              ),
              _ => BlocProvider(
                create: (_) => ActivityCubit(Demo()),
                child: const ActivityPage(),
              ),
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (name == 'Receipt') {
        showDialog<void>(
          context: tester.element(find.byType(ActivityPage)),
          builder: (_) => TransactionReceipt(
            row: entries.first,
            loadPhoto: () async => null,
          ),
        );
        await tester.pumpAndSettle();
      }
      await tester.runAsync(() async {
        final boundary =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await boundary.toImage(pixelRatio: 3);
        final data = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('${folder.path}/$name.png')
            .writeAsBytes(data!.buffer.asUint8List());
        img.dispose();
      });
    }
  });
}
