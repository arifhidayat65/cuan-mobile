import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class AppPinService {
  AppPinService({FlutterSecureStorage? storage, DateTime Function()? now})
    : _storage = storage ?? const FlutterSecureStorage(),
      _now = now ?? DateTime.now;

  static final instance = AppPinService();
  static const _key = 'cuan.app_pin.v1';
  static final _pinPattern = RegExp(r'^[0-9]{6}$');

  final FlutterSecureStorage _storage;
  final DateTime Function() _now;
  bool _busy = false;

  static bool isValid(String pin) =>
      pin.length == 6 && _pinPattern.hasMatch(pin);

  Future<bool> get isEnabled async => await _read() != null;

  /// Returns an error message or null when the PIN has been verified.
  Future<String?> verify(String pin) => _run(() async {
    final record = await _read();
    if (record == null) return 'App PIN unavailable.';
    final error = await _verify(pin, record);
    if (error == null && record.failures != 0) {
      await _write(_PinRecord(record.salt, record.verifier));
    }
    return error;
  });

  /// A null new PIN removes the lock after the current PIN is verified.
  Future<String?> change({String? currentPin, String? newPin}) =>
      _run(() async {
        final record = await _read();
        if (newPin != null && !isValid(newPin)) return 'Enter a six-digit PIN.';
        if (record != null) {
          if (currentPin == null) return 'Enter your current PIN.';
          final error = await _verify(currentPin, record);
          if (error != null) return error;
        } else if (currentPin != null || newPin == null) {
          return 'App PIN unavailable.';
        }
        if (newPin == null) {
          await _storage.delete(key: _key);
        } else {
          final random = Random.secure();
          final salt = List<int>.generate(16, (_) => random.nextInt(256));
          final verifier = await compute(_derive, (pin: newPin, salt: salt));
          await _write(_PinRecord(salt, verifier));
        }
        return null;
      });

  Future<String?> _run(Future<String?> Function() operation) async {
    if (_busy) return 'Verification in progress.';
    _busy = true;
    try {
      return await operation();
    } finally {
      _busy = false;
    }
  }

  Future<String?> _verify(String pin, _PinRecord record) async {
    final remaining = record.retryAfter - _now().millisecondsSinceEpoch;
    if (remaining > 0) return _waitMessage((remaining + 999) ~/ 1000);
    if (!isValid(pin)) return 'Enter a six-digit PIN.';

    final verifier = await compute(_derive, (pin: pin, salt: record.salt));
    if (Mac(verifier) == Mac(record.verifier)) return null;

    final failures = min(record.failures + 1, 10);
    final waitSeconds = failures < 5 ? 0 : 30 * (1 << (failures - 5));
    await _write(
      _PinRecord(
        record.salt,
        record.verifier,
        failures: failures,
        retryAfter: waitSeconds == 0
            ? 0
            : _now().millisecondsSinceEpoch + waitSeconds * 1000,
      ),
    );
    return waitSeconds == 0
        ? 'Incorrect PIN. Try again.'
        : _waitMessage(waitSeconds);
  }

  String _waitMessage(int seconds) =>
      'Too many attempts. Try again in $seconds seconds.';

  Future<_PinRecord?> _read() async {
    final value = await _storage.read(key: _key);
    return value == null ? null : _PinRecord.decode(value);
  }

  Future<void> _write(_PinRecord record) =>
      _storage.write(key: _key, value: record.encode());
}

Future<List<int>> _derive(({String pin, List<int> salt}) input) async {
  final algorithm = Argon2id(
    memory: 19456,
    parallelism: 1,
    iterations: 2,
    hashLength: 32,
  );
  final key = await algorithm.deriveKeyFromPassword(
    password: input.pin,
    nonce: input.salt,
  );
  try {
    return List<int>.of(await key.extractBytes());
  } finally {
    key.destroy();
  }
}

class _PinRecord {
  const _PinRecord(
    this.salt,
    this.verifier, {
    this.failures = 0,
    this.retryAfter = 0,
  });

  factory _PinRecord.decode(String value) {
    final json = jsonDecode(value) as Map<String, dynamic>;
    final salt = base64Decode(json['salt'] as String);
    final verifier = base64Decode(json['verifier'] as String);
    final failures = json['failures'] as int;
    final retryAfter = json['retryAfter'] as int;
    if (salt.length != 16 ||
        verifier.length != 32 ||
        failures < 0 ||
        failures > 10 ||
        retryAfter < 0) {
      throw const FormatException('Invalid PIN record');
    }
    return _PinRecord(
      salt,
      verifier,
      failures: failures,
      retryAfter: retryAfter,
    );
  }

  final List<int> salt;
  final List<int> verifier;
  final int failures;
  final int retryAfter;

  String encode() => jsonEncode({
    'salt': base64Encode(salt),
    'verifier': base64Encode(verifier),
    'failures': failures,
    'retryAfter': retryAfter,
  });
}
