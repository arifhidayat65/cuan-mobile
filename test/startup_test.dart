import 'dart:async';

import 'package:cuan_mobile/main.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('paints before storage returns and starts once', (tester) async {
    final ready = Completer<void>();
    var calls = 0;
    Widget build() => StartupGate(
      initialize: () {
        calls++;
        return ready.future;
      },
      child: const Placeholder(),
    );
    await tester.pumpWidget(build());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(Placeholder), findsNothing);
    await tester.pumpWidget(build());
    expect(calls, 1);
    ready.complete();
    await tester.pumpAndSettle();
    expect(find.byType(Placeholder), findsOneWidget);
  });

  testWidgets('initialization failure stays private and can retry', (
    tester,
  ) async {
    var calls = 0;
    await tester.pumpWidget(
      StartupGate(
        initialize: () async {
          if (++calls == 1) throw StateError('private detail');
        },
        child: const Placeholder(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Placeholder), findsNothing);
    expect(find.textContaining('private detail'), findsNothing);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.byType(Placeholder), findsOneWidget);
  });
}
