import 'package:cuan_mobile/features/activity/presentation/add_transaction_sheet.dart';
import 'package:cuan_mobile/core/widgets/animated_balance.dart';
import 'package:cuan_mobile/core/widgets/transaction_tile.dart';
import 'package:cuan_mobile/features/settings/bloc/theme_cubit.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cuan_mobile/core/theme/ledger_theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

/// Task 1 (UI redesign): text hierarchy tokens must map to neutral colors —
/// never the cobalt accent — in both theme modes.
void main() {
  double contrast(Color a, Color b) {
    final x = a.computeLuminance() + .05;
    final y = b.computeLuminance() + .05;
    return x > y ? x / y : y / x;
  }

  for (final dark in [true, false]) {
    testWidgets('transaction date picker preserves active theme dark=$dark', (
      tester,
    ) async {
      LedgerTheme.setDark(dark);
      final brightness = dark ? Brightness.dark : Brightness.light;
      final scheme = LedgerTheme.scheme;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: const Scaffold(body: Text('Open date')),
        ),
      );
      final pending = showTransactionDatePicker(
        tester.element(find.text('Open date')),
        DateTime(2024, 1, 2),
      );
      await tester.pumpAndSettle();
      final dialog = tester.element(find.byType(DatePickerDialog));
      final actual = Theme.of(dialog).colorScheme;
      expect(
        contrast(actual.primary, actual.onPrimary),
        greaterThanOrEqualTo(4.5),
      );
      expect(actual.brightness, brightness);
      Navigator.of(dialog).pop();
      await tester.pumpAndSettle();
      await pending;
    });
    test(
      'text, money, selection and controls have readable contrast dark=$dark',
      () {
        LedgerTheme.setDark(dark);
        for (final surface in [
          LedgerTheme.bg,
          LedgerTheme.surface,
          LedgerTheme.surface2,
          LedgerTheme.accentDim,
        ]) {
          for (final ink in [
            LedgerTheme.text,
            LedgerTheme.muted,
            LedgerTheme.accent,
            LedgerTheme.income,
            LedgerTheme.expense,
            LedgerTheme.amber,
            LedgerTheme.sky,
          ]) {
            expect(
              contrast(ink, surface),
              greaterThanOrEqualTo(4.5),
              reason: '$ink on $surface',
            );
          }
        }
        expect(
          contrast(LedgerTheme.accent, LedgerTheme.onAccent),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  }

  testWidgets('balance renders on first frame with reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: AnimatedBalance(value: 25000),
        ),
      ),
    );
    expect(find.text('IDR 25,000'), findsOneWidget);
  });
  test(
    'theme preference survives restart and chart and hero remain legible',
    () async {
      SharedPreferences.setMockInitialValues({'theme_dark': true});
      final mode = ThemeCubit();
      await mode.load();
      for (final dark in [false, true]) {
        await mode.toggle();
        final restored = ThemeCubit();
        await restored.load();
        expect(restored.state.dark, dark);
        expect(LedgerTheme.isDark, dark);
        expect(
          contrast(LedgerTheme.chartBar, LedgerTheme.surface),
          greaterThanOrEqualTo(3),
        );
        for (final bg in LedgerTheme.heroGradient.colors) {
          for (final fg in [LedgerTheme.onHero, LedgerTheme.heroCaption]) {
            expect(contrast(fg, bg), greaterThanOrEqualTo(4.5));
          }
        }
        await restored.close();
      }
      await mode.close();
    },
  );
  testWidgets('transaction direction stays identifiable without color', (
    tester,
  ) async {
    for (final dark in [false, true]) {
      LedgerTheme.setDark(dark);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                for (final type in ['income', 'expense'])
                  TransactionTile(
                    tx: {'type': type, 'amount': -25000, 'category': 'Demo'},
                  ),
              ],
            ),
          ),
        ),
      );
      expect(find.text('+IDR 25,000'), findsOneWidget);
      expect(find.text('−IDR 25,000'), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('−IDR 25,000')).style?.color,
        LedgerTheme.expense,
      );
    }
  });

  tearDown(() => LedgerTheme.setDark(true));

  group('LedgerTheme text hierarchy', () {
    test('displayLarge uses primary text color in dark mode', () {
      LedgerTheme.setDark(true);
      expect(LedgerTheme.displayLarge.color, const Color(0xFFF6F4EE));
    });

    test('displayLarge uses primary text color in light mode', () {
      LedgerTheme.setDark(false);
      expect(LedgerTheme.displayLarge.color, const Color(0xFF15263F));
    });

    test('headlineMedium uses primary text color in both modes', () {
      LedgerTheme.setDark(true);
      expect(LedgerTheme.headlineMedium.color, const Color(0xFFF6F4EE));
      LedgerTheme.setDark(false);
      expect(LedgerTheme.headlineMedium.color, const Color(0xFF15263F));
    });

    test('bodyLarge uses primary text color in both modes', () {
      LedgerTheme.setDark(true);
      expect(LedgerTheme.bodyLarge.color, const Color(0xFFF6F4EE));
      LedgerTheme.setDark(false);
      expect(LedgerTheme.bodyLarge.color, const Color(0xFF15263F));
    });

    test('bodyMedium uses primary text color in both modes', () {
      LedgerTheme.setDark(true);
      expect(LedgerTheme.bodyMedium.color, const Color(0xFFF6F4EE));
      LedgerTheme.setDark(false);
      expect(LedgerTheme.bodyMedium.color, const Color(0xFF15263F));
    });

    test('caption uses muted color in both modes', () {
      LedgerTheme.setDark(true);
      expect(LedgerTheme.caption.color, const Color(0xFFB5C3D9));
      LedgerTheme.setDark(false);
      expect(LedgerTheme.caption.color, const Color(0xFF49586C));
    });

    test('no hierarchy style uses the accent color', () {
      for (final dark in [true, false]) {
        LedgerTheme.setDark(dark);
        for (final style in [
          LedgerTheme.displayLarge,
          LedgerTheme.headlineMedium,
          LedgerTheme.bodyLarge,
          LedgerTheme.bodyMedium,
          LedgerTheme.caption,
        ]) {
          expect(
            style.color,
            isNot(LedgerTheme.accent),
            reason: 'dark=$dark memakai warna accent',
          );
        }
      }
    });

    test('displayLarge uses tabular figures for aligned numerals', () {
      expect(
        LedgerTheme.displayLarge.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );
    });

    test('hierarchy sizes are ordered display > headline > body > caption', () {
      final sizes = [
        LedgerTheme.displayLarge.fontSize!,
        LedgerTheme.headlineMedium.fontSize!,
        LedgerTheme.bodyLarge.fontSize!,
        LedgerTheme.bodyMedium.fontSize!,
        LedgerTheme.caption.fontSize!,
      ];
      for (var i = 0; i < sizes.length - 1; i++) {
        expect(
          sizes[i],
          greaterThan(sizes[i + 1]),
          reason: 'ukuran tidak menurun pada indeks $i',
        );
      }
    });
  });
}
