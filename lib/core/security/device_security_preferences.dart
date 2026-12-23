import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum AppLockDelay {
  immediate(Duration.zero, 'Immediately'),
  thirtySeconds(Duration(seconds: 30), '30 seconds'),
  oneMinute(Duration(minutes: 1), '1 minute'),
  fiveMinutes(Duration(minutes: 5), '5 minutes');

  const AppLockDelay(this.duration, this.label);

  final Duration duration;
  final String label;
}

class DeviceSecurityPreferences {
  static const _delayKey = 'app_lock_delay_seconds';
  static const _channel = MethodChannel('com.cuan.app/device_security');

  static Future<AppLockDelay> get lockDelay async {
    final prefs = await SharedPreferences.getInstance();
    final seconds = prefs.getInt(_delayKey);
    return AppLockDelay.values.firstWhere(
      (delay) => delay.duration.inSeconds == seconds,
      orElse: () => AppLockDelay.immediate,
    );
  }

  static Future<void> setLockDelay(AppLockDelay delay) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setInt(_delayKey, delay.duration.inSeconds);
    if (!saved) throw StateError('Unable to save lock delay');
  }

  static bool get supportsCaptureProtection =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> get captureProtected async =>
      await _channel.invokeMethod<bool>('getCaptureProtection') ??
      (throw StateError('Missing capture protection status'));

  static Future<void> setCaptureProtected(bool enabled) =>
      _channel.invokeMethod<void>('setCaptureProtection', enabled);
}
