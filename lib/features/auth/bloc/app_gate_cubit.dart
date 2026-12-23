import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/security/app_pin_service.dart';
import '../../../core/security/biometric_service.dart';
import '../../../core/security/device_security_preferences.dart';
import '../../onboarding/presentation/onboarding_screen.dart';

class AppGateState {
  const AppGateState({
    this.checking = true,
    this.locked = false,
    this.failed = false,
    this.showOnboarding = false,
    this.pinEnabled = false,
    this.biometricEnabled = false,
  });

  final bool checking;
  final bool locked;
  final bool failed;
  final bool showOnboarding;
  final bool pinEnabled;
  final bool biometricEnabled;
}

class AppGateCubit extends Cubit<AppGateState> {
  AppGateCubit({AppPinService? pin, Duration Function()? elapsed})
    : _pin = pin ?? AppPinService.instance,
      _elapsed = elapsed ?? (() => _clock.elapsed),
      super(const AppGateState());

  static final _clock = Stopwatch()..start();
  final AppPinService _pin;
  final Duration Function() _elapsed;
  Duration? _hiddenAt;
  DateTime? _hiddenWallTime;
  Duration? _timeAwayBeingChecked;

  Future<void> checkGates() => _check();

  Future<void> completeOnboarding() => _check();

  void noteHidden() {
    _hiddenAt ??= _elapsed();
    _hiddenWallTime ??= DateTime.now();
  }

  Future<void> protectOnResume() async {
    final hiddenAt = _hiddenAt;
    final wallTime = _hiddenWallTime;
    _hiddenAt = null;
    _hiddenWallTime = null;
    if (hiddenAt == null || wallTime == null || state.locked || state.failed)
      return;

    final elapsed = _elapsed() - hiddenAt;
    final wallElapsed = DateTime.now().difference(wallTime);
    final timeAway = wallElapsed.isNegative
        ? AppLockDelay.fiveMinutes.duration
        : wallElapsed > elapsed
        ? wallElapsed
        : elapsed;
    if (state.checking) {
      final current = _timeAwayBeingChecked;
      if (current != null && timeAway > current)
        _timeAwayBeingChecked = timeAway;
      return;
    }
    await _check(timeAway: timeAway);
  }

  Future<void> _check({Duration? timeAway}) async {
    _timeAwayBeingChecked = timeAway;
    emit(const AppGateState());
    try {
      final onboardDone = await OnboardingScreen.isDone;
      final bioEnabled = await BiometricService.instance.isEnabled;
      final pinEnabled = await _pin.isEnabled;
      final enabled = bioEnabled || pinEnabled;
      final delay = enabled && timeAway != null
          ? (await DeviceSecurityPreferences.lockDelay).duration
          : Duration.zero;
      final elapsed = _timeAwayBeingChecked;
      final locked = enabled && (elapsed == null || elapsed >= delay);
      if (isClosed) return;
      emit(
        AppGateState(
          checking: false,
          showOnboarding: !onboardDone,
          locked: locked,
          pinEnabled: pinEnabled,
          biometricEnabled: bioEnabled,
        ),
      );
    } catch (_) {
      if (!isClosed) emit(const AppGateState(checking: false, failed: true));
    } finally {
      _timeAwayBeingChecked = null;
    }
  }

  void unlock() {
    if (!state.locked) return;
    emit(
      AppGateState(
        checking: false,
        showOnboarding: state.showOnboarding,
        pinEnabled: state.pinEnabled,
        biometricEnabled: state.biometricEnabled,
      ),
    );
  }
}
