import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/security/app_pin_service.dart';
import '../../../core/security/biometric_service.dart';

class AppLockState {
  const AppLockState({this.busy = false, this.error});

  final bool busy;
  final String? error;
}

class AppLockCubit extends Cubit<AppLockState> {
  AppLockCubit() : super(const AppLockState());

  Future<bool> tryBiometric() => _verify(() async {
    final ok = await BiometricService.instance.authenticate();
    return ok ? null : 'Verification failed. Try again.';
  });

  Future<bool> tryPin(String pin) =>
      _verify(() => AppPinService.instance.verify(pin));

  Future<bool> _verify(Future<String?> Function() verify) async {
    if (state.busy) return false;
    emit(const AppLockState(busy: true));
    String? error;
    try {
      error = await verify();
    } catch (_) {
      error = 'Verification unavailable. Try again.';
    }
    if (isClosed) return false;
    emit(AppLockState(error: error));
    return error == null;
  }
}
