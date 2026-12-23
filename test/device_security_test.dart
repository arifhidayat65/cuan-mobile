import 'dart:async';

import 'package:cuan_mobile/core/security/app_pin_service.dart';
import 'package:cuan_mobile/core/security/device_security_preferences.dart';
import 'package:cuan_mobile/features/auth/bloc/app_gate_cubit.dart';
import 'package:cuan_mobile/features/auth/presentation/app_lock_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _DelayedPin extends AppPinService {
  Completer<bool>? pending;

  @override
  Future<bool> get isEnabled async => pending?.future ?? true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'onboarding_done': true});
    FlutterSecureStorage.setMockInitialValues({});
  });

  test(
    'PIN setup, persistent throttling, verification, change and removal',
    () async {
      var now = DateTime.utc(2026, 1, 1);
      AppPinService service() => AppPinService(now: () => now);
      final pin = service();
      expect(await pin.isEnabled, isFalse);
      expect(await pin.change(newPin: '123456'), isNull);
      expect(
        await const FlutterSecureStorage().read(key: 'cuan.app_pin.v1'),
        isNot(contains('123456')),
      );
      expect(await pin.change(newPin: '654321'), isNotNull);

      for (var attempt = 0; attempt < 4; attempt++) {
        expect(await pin.verify('111111'), 'Incorrect PIN. Try again.');
      }
      expect(await pin.verify('111111'), contains('30 seconds'));
      expect(await service().verify('123456'), contains('30 seconds'));
      now = now.add(const Duration(seconds: 30));
      expect(await service().verify('123456'), isNull);
      expect(await pin.change(currentPin: '123456', newPin: '654321'), isNull);
      expect(await pin.verify('123456'), isNotNull);
      expect(await pin.change(currentPin: '654321'), isNull);
      expect(await service().isEnabled, isFalse);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );

  test(
    'PIN locks at startup and after the saved time in the background',
    () async {
      final pin = AppPinService();
      await pin.change(newPin: '123456');
      await DeviceSecurityPreferences.setLockDelay(AppLockDelay.thirtySeconds);
      var elapsed = Duration.zero;
      final gate = AppGateCubit(pin: pin, elapsed: () => elapsed);
      addTearDown(gate.close);

      await gate.checkGates();
      expect(gate.state.locked, isTrue);
      expect(gate.state.pinEnabled, isTrue);
      expect(gate.state.biometricEnabled, isFalse);
      gate.unlock();
      gate.noteHidden();
      elapsed += const Duration(seconds: 29);
      await gate.protectOnResume();
      expect(gate.state.locked, isFalse);

      gate.noteHidden();
      elapsed += const Duration(seconds: 30);
      await gate.protectOnResume();
      expect(gate.state.locked, isTrue);
    },
  );

  test('a second background interval extends a pending resume check', () async {
    final pin = _DelayedPin();
    await DeviceSecurityPreferences.setLockDelay(AppLockDelay.thirtySeconds);
    var elapsed = Duration.zero;
    final gate = AppGateCubit(pin: pin, elapsed: () => elapsed);
    addTearDown(gate.close);

    await gate.checkGates();
    gate.unlock();
    pin.pending = Completer<bool>();
    gate.noteHidden();
    elapsed += const Duration(seconds: 1);
    final firstResume = gate.protectOnResume();
    expect(gate.state.checking, isTrue);
    gate.noteHidden();
    elapsed += const Duration(seconds: 30);
    await gate.protectOnResume();
    pin.pending!.complete(true);
    await firstResume;
    expect(gate.state.locked, isTrue);
  });

  test('capture protection settings use the Android channel', () async {
    const channel = MethodChannel('com.cuan.app/device_security');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    var enabled = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'getCaptureProtection') return enabled;
      expect(call.method, 'setCaptureProtection');
      enabled = call.arguments as bool;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

    expect(await DeviceSecurityPreferences.captureProtected, isTrue);
    await DeviceSecurityPreferences.setCaptureProtected(false);
    expect(await DeviceSecurityPreferences.captureProtected, isFalse);
  });

  test('unreadable PIN record keeps the gate closed', () async {
    FlutterSecureStorage.setMockInitialValues({'cuan.app_pin.v1': 'corrupt'});
    final gate = AppGateCubit();
    addTearDown(gate.close);

    await gate.checkGates();
    expect(gate.state.failed, isTrue);
    gate.unlock();
    expect(gate.state.failed, isTrue);
  });

  testWidgets('PIN-only lock checks a submitted PIN', (tester) async {
    await tester.runAsync(
      () => AppPinService.instance.change(newPin: '123456'),
    );
    late final Completer<void> unlocked;
    await tester.pumpWidget(
      MaterialApp(
        home: AppLockScreen(
          biometricEnabled: false,
          pinEnabled: true,
          onUnlocked: () => unlocked.complete(),
        ),
      ),
    );
    expect(find.text('Unlock with biometrics'), findsNothing);
    expect(find.text('Unlock with PIN'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '123456');
    await tester.runAsync(() async {
      unlocked = Completer<void>();
      await tester.tap(find.text('Unlock with PIN'));
      // The PIN verifier runs in a real isolate, outside the test clock.
      await unlocked.future.timeout(const Duration(seconds: 15));
    });
    await tester.pumpAndSettle();
    expect(unlocked.isCompleted, isTrue);
  });
}
