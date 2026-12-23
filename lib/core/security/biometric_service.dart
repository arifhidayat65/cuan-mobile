import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Biometric authentication service — fingerprint/face unlock.
class BiometricService {
  BiometricService._() : _auth = LocalAuthentication();

  @visibleForTesting
  BiometricService.forTest(this._auth);

  static BiometricService instance = BiometricService._();

  /// Swap the singleton in tests. Restored via [resetInstance].
  @visibleForTesting
  static set testInstance(BiometricService value) => instance = value;

  @visibleForTesting
  static void resetInstance() => instance = BiometricService._();

  final LocalAuthentication _auth;
  static const _keyEnabled = 'biometric_enabled';

  /// Check if device supports biometric auth.
  Future<bool> get isAvailable async {
    try {
      return await _auth.canCheckBiometrics && await _auth.isDeviceSupported();
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Get available biometric types.
  Future<List<BiometricType>> get availableTypes async {
    try {
      return await _auth.getAvailableBiometrics();
    } on LocalAuthException {
      return [];
    } on PlatformException {
      return [];
    }
  }

  /// Authenticate the user.
  Future<bool> authenticate() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Unlock Cuan with biometrics',
        biometricOnly: true,
      );
    } on LocalAuthException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// Check if biometric lock is enabled by user.
  Future<bool> get isEnabled async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_keyEnabled) ?? false;
  }

  /// Save user preference.
  Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_keyEnabled, value);
  }
}
