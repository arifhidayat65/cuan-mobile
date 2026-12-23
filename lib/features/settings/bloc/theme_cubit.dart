import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/ledger_theme.dart';

typedef ThemeChoice = ({bool dark, int seed});

class ThemeCubit extends Cubit<ThemeChoice> with WidgetsBindingObserver {
  ThemeCubit() : super((dark: true, seed: LedgerTheme.cobalt));

  static const _modeKey = 'theme_dark';
  static const _colorKey = 'theme_rgb';
  bool _loaded = false;
  bool automatic = false;
  bool get _systemDark =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness ==
      Brightness.dark;
  @override
  void didChangePlatformBrightness() {
    if (automatic && !isClosed) _apply((dark: _systemDark, seed: state.seed));
  }

  @override
  Future<void> close() {
    WidgetsBinding.instance.removeObserver(this);
    return super.close();
  }

  Future<void> followSystem(bool value) async {
    automatic = value;
    final p = await SharedPreferences.getInstance();
    if (isClosed) return;
    _apply((
      dark: value ? _systemDark : p.getBool(_modeKey) ?? true,
      seed: state.seed,
    ));
    await p.setBool('theme_auto', value);
  }

  void _apply(ThemeChoice choice) {
    _loaded = true;
    LedgerTheme.configure(dark: choice.dark, seed: choice.seed);
    emit(choice);
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    if (isClosed || _loaded) return;
    WidgetsBinding.instance.addObserver(this);
    automatic = prefs.getBool('theme_auto') ?? false;
    final seed = prefs.get(_colorKey);
    _apply((
      dark: automatic ? _systemDark : prefs.getBool(_modeKey) ?? true,
      seed: seed is int && seed >= 0 && seed <= 0xFFFFFF
          ? seed
          : LedgerTheme.cobalt,
    ));
  }

  Future<void> toggle() async {
    _apply((dark: !state.dark, seed: state.seed));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_modeKey, state.dark);
  }

  Future<void> saveColor(int seed) async {
    RangeError.checkValueInInterval(seed, 0, 0xFFFFFF);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setInt(_colorKey, seed)) {
      throw StateError('Theme storage unavailable');
    }
    if (!isClosed) _apply((dark: state.dark, seed: seed));
  }
}
