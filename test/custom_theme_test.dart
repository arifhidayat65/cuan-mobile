import 'package:cuan_mobile/core/theme/ledger_theme.dart';
import 'package:cuan_mobile/features/settings/bloc/theme_cubit.dart';
import 'package:cuan_mobile/features/settings/presentation/theme_page.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05;
  final y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => LedgerTheme.configure(dark: true, seed: LedgerTheme.cobalt));
  for (final dark in [false, true]) {
    test('RGB contrast dark=$dark', () {
      for (final seed in [
        0,
        0xFFFFFF,
        0xFFFF00,
        0x00FF00,
        0xFF0000,
        0xFF00FF,
        0x00FFFF,
        0x0000FF,
        0x777777,
        0x047857,
        0x7C3AED,
        0xBE185D,
        0xDB5B12,
        0x077D99,
        for (var i = 0; i < 256; i++) i * 65793,
      ]) {
        LedgerTheme.configure(dark: dark, seed: seed);
        for (final bg in [
          LedgerTheme.bg,
          LedgerTheme.surface,
          LedgerTheme.surface2,
          LedgerTheme.accentDim,
        ]) {
          for (final fg in [
            LedgerTheme.accent,
            LedgerTheme.text,
            LedgerTheme.muted,
            LedgerTheme.expense,
            LedgerTheme.income,
            LedgerTheme.amber,
            LedgerTheme.sky,
          ]) {
            expect(
              contrast(bg, fg),
              greaterThanOrEqualTo(4.5),
              reason: '$seed $bg $fg',
            );
          }
        }
        expect(
          contrast(LedgerTheme.accent, LedgerTheme.onAccent),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          contrast(LedgerTheme.chartBar, LedgerTheme.surface),
          greaterThanOrEqualTo(3),
        );
        for (final color in LedgerTheme.heroGradient.colors) {
          expect(
            contrast(color, LedgerTheme.heroCaption),
            greaterThanOrEqualTo(4.5),
          );
        }
      }
    });
  }

  test('restore valid preferences and ignore invalid RGB', () async {
    SharedPreferences.setMockInitialValues({
      'theme_dark': false,
      'theme_rgb': -1,
    });
    final c = ThemeCubit();
    await c.load();
    expect(c.state, (dark: false, seed: LedgerTheme.cobalt));
    await c.saveColor(0);
    expect(c.state.dark, isFalse);
    await c.toggle();
    final next = ThemeCubit();
    await next.load();
    expect(next.state, (dark: true, seed: 0));
    await c.close();
    await next.close();
  });

  testWidgets('preset, HEX validation, slider, reset, cancel and save', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = ThemeCubit();
    await c.load();
    addTearDown(c.close);
    await t.pumpWidget(
      BlocProvider.value(
        value: c,
        child: MaterialApp(
          theme: LedgerTheme.current,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => openThemePage(context),
                child: const Text('Tema'),
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(Finder finder) async {
      if (finder.hitTestable().evaluate().isEmpty)
        await t.ensureVisible(finder);
      await t.pumpAndSettle();
      await t.tap(finder);
      await t.pumpAndSettle();
    }

    await tap(find.text('Tema'));
    await tap(find.byKey(const ValueKey('Purple')));
    expect(find.text('Purple'), findsOneWidget);
    Navigator.of(t.element(find.byType(ThemePage))).pop();
    await t.pumpAndSettle();
    expect(c.state.seed, LedgerTheme.cobalt);
    await tap(find.text('Tema'));
    final field = find.byType(TextField);
    await t.ensureVisible(field);
    await t.enterText(field, '#ZXY');
    await t.pump();
    expect(find.textContaining('Use 6'), findsOneWidget);
    await tap(find.byType(Slider).first);
    expect(find.textContaining('Use 6'), findsNothing);
    await tap(find.text('Restore default color'));
    await t.ensureVisible(find.byType(TextField));
    expect(t.widget<TextField>(field).controller!.text, '1744B6');
    await t.enterText(field, '#bcA905');
    await t.pump();
    expect(find.byType(Switch), findsNothing);
    await tap(find.text('Apply theme'));
    expect(c.state, (seed: 0xBCA905, dark: true));
  });
}
