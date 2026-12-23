import 'package:material_ui/material_ui.dart';

/// Shared palette. The default keeps the original ink and paper colors.
abstract final class LedgerTheme {
  static const cobalt = 0x1744B6;
  static int _seed = cobalt;
  static int get seed => _seed;
  static bool _isDark = true;
  static bool get isDark => _isDark;
  static void setDark(bool value) => configure(dark: value, seed: _seed);
  static void configure({required bool dark, required int seed}) {
    _isDark = dark;
    _seed = seed;
    _accent = accentFor(seed, dark);
  }

  static Color rgb(int seed) => Color(0xFF000000 | seed);
  static Color _pair(int dark, int light) => Color(_isDark ? dark : light);
  static Color _tint(Color base, double amount) =>
      _seed == cobalt ? base : Color.lerp(base, rgb(_seed), amount)!;

  static Color get bg => _seed == cobalt
      ? _pair(0xFF101A2B, 0xFFFAF7F0)
      : _tint(_pair(0xFF111114, 0xFFFEFEFE), .04);
  static Color get surface => _seed == cobalt
      ? _pair(0xFF19263B, 0xFFFFFEFB)
      : _tint(_pair(0xFF1B1B1E, 0xFFFFFFFF), .025);
  static Color get surface2 => _seed == cobalt
      ? _pair(0xFF23334C, 0xFFF0EDE6)
      : _tint(_pair(0xFF222225, 0xFFFCFCFC), .07);
  static Color get border => _seed == cobalt
      ? _pair(0xFF394B65, 0xFFD9D7CF)
      : _tint(_pair(0xFF39393D, 0xFFE4E4E4), .12);
  static Color get text => _pair(0xFFF6F4EE, 0xFF15263F);
  static Color get muted => _pair(0xFFB5C3D9, 0xFF49586C);

  /// Text hierarchy — startup-fintech standard. All body text uses neutral
  /// colors; the cobalt accent is reserved for interactive elements only.
  /// displayLarge: hero numbers (balance) — tabular figures keep digits aligned.
  static TextStyle get displayLarge => TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    color: text,
    letterSpacing: -0.5,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// headlineMedium: section/card titles.
  static TextStyle get headlineMedium => TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    color: text,
    letterSpacing: -0.25,
  );

  /// bodyLarge: primary body copy.
  static TextStyle get bodyLarge =>
      TextStyle(fontSize: 16, fontWeight: FontWeight.w400, color: text);

  /// bodyMedium: secondary body copy, list values.
  static TextStyle get bodyMedium =>
      TextStyle(fontSize: 14, fontWeight: FontWeight.w400, color: text);

  /// caption: labels, hints, timestamps — always muted, never accent.
  static TextStyle get caption =>
      TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: muted);

  // Preserve the selected RGB where possible. Move towards white or black
  // until the accent also works as text on the most tinted surface.
  static Color accentFor(int seed, bool dark) {
    if (seed == cobalt)
      return dark ? const Color(0xFFA2C1FF) : const Color(0xFF1744B6);
    final raw = rgb(seed);
    for (var step = 0; step < 20; step++) {
      final candidate = Color.lerp(
        raw,
        dark ? Colors.white : Colors.black,
        step / 20,
      )!;
      final l = candidate.computeLuminance();
      if (dark ? l >= .40 : l <= .125) return candidate;
    }
    return dark ? Colors.white : Colors.black;
  }

  static Color _accent = accentFor(cobalt, true);
  static Color get accent => _accent;
  static Color get accentDim => _seed == cobalt
      ? _pair(0xFF20365B, 0xFFE1EBFF)
      : _tint(_pair(0xFF17171A, 0xFFFFFFFF), .105);
  static Color get onAccent => _seed == cobalt
      ? _pair(0xFF0A1B36, 0xFFFFFFFF)
      : (isDark ? Colors.black : Colors.white);
  static Color get income => _pair(0xFF78DCAE, 0xFF09613E);
  static Color get expense => _pair(0xFFFFAC96, 0xFF9F3422);
  static Color get amber => _pair(0xFFFFCF79, 0xFF794900);
  static Color get sky => _pair(0xFF93D5EB, 0xFF185775);
  static Color get chartBar => _seed == cobalt
      ? _pair(0xFF8296B6, 0xFF71819B)
      : Color.lerp(accent, surface, .2)!;
  static const onHero = Color(0xFFFFFCF5);
  static Color get heroCaption =>
      _seed == cobalt ? const Color(0xFFD3E3FF) : _tint(Colors.white, .1);
  static LinearGradient heroFor(int seed) => LinearGradient(
    colors: seed == cobalt
        ? const [Color(0xFF11233F), Color(0xFF193F78)]
        : [
            Color.lerp(const Color(0xFF111118), rgb(seed), .20)!,
            Color.lerp(const Color(0xFF28282D), rgb(seed), .30)!,
          ],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static LinearGradient get heroGradient => heroFor(_seed);

  static Color foregroundForColor(Color color) =>
      color.computeLuminance() > 0.179 ? Colors.black : Colors.white;

  static Color foregroundFor(Gradient gradient) =>
      foregroundForColor(gradient.colors.first);

  static ColorScheme get scheme =>
      ColorScheme.fromSeed(
        seedColor: rgb(_seed),
        brightness: isDark ? Brightness.dark : Brightness.light,
      ).copyWith(
        primary: accent,
        onPrimary: onAccent,
        primaryContainer: accentDim,
        onPrimaryContainer: text,
        secondary: accent,
        onSecondary: onAccent,
        secondaryContainer: accentDim,
        onSecondaryContainer: text,
        tertiary: amber,
        onTertiary: onAccent,
        surface: surface,
        onSurface: text,
        onSurfaceVariant: muted,
        surfaceContainerLowest: bg,
        surfaceContainerLow: surface,
        surfaceContainer: surface,
        surfaceContainerHigh: surface2,
        surfaceContainerHighest: surface2,
        outline: chartBar,
        outlineVariant: border,
        error: expense,
        onError: onAccent,
        inverseSurface: text,
        onInverseSurface: bg,
        surfaceTint: Colors.transparent,
      );

  static ThemeData get current {
    final base = isDark
        ? ThemeData.dark(useMaterial3: true)
        : ThemeData.light(useMaterial3: true);
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(radiusTile),
      borderSide: BorderSide(color: chartBar),
    );
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      canvasColor: surface,
      cardColor: surface,
      dividerColor: border,
      colorScheme: scheme,
      textTheme: base.textTheme.apply(
        fontFamily: 'Inter',
        bodyColor: text,
        displayColor: text,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: bg,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: text,
        titleTextStyle: displaySerif(26),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(radiusSheet),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surface2,
        border: inputBorder,
        enabledBorder: inputBorder,
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: accent, width: 2),
        ),
        hintStyle: TextStyle(color: muted),
      ),
    );
  }

  /// Radius system — by component role, not decoration.
  /// hero: 24 (balance hero, large feature cards)
  /// card: 20 (standard cards, dialogs, result panels)
  /// tile: 16 (list tiles, inputs, quick actions)
  /// avatar: 12 (icon avatars)
  /// sheet: 28 top (bottom sheets only)
  static const double radiusSheet = 28;
  static const double radiusHero = 24;
  static const double radiusCard = 20;
  static const double radiusTile = 16;
  static const double radiusAvatar = 12;

  /// Serif display for the balance hero — the editorial signature.
  static TextStyle displaySerif(
    double size, {
    Color? color,
    FontWeight? weight,
  }) {
    return TextStyle(
      fontFamily: 'Playfair Display',
      fontSize: size,
      fontWeight: weight ?? FontWeight.w600,
      color: color ?? text,
      letterSpacing: -0.5,
    );
  }
}
