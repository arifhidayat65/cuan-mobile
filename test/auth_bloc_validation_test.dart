import 'dart:async';

import 'package:cuan_mobile/features/auth/bloc/auth_bloc.dart';
import 'package:cuan_mobile/features/auth/bloc/auth_event.dart';
import 'package:cuan_mobile/features/auth/bloc/auth_state.dart';
import 'package:cuan_mobile/features/auth/data/auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

/// No network — validation errors must surface without touching the API.
class _FakeAuthRepository extends AuthRepository {
  @override
  Future<bool> isLoggedIn() async => false;
}

/// Validation errors flow through the same inline error UI as server errors
/// (QA-004), without triggering a network call.
class PendingLogout extends AuthRepository {
  final done = Completer<void>();
  final expiredEvents = StreamController<void>.broadcast();
  @override
  Stream<void> get expired => expiredEvents.stream;
  @override
  Future<bool> isLoggedIn() async => true;
  @override
  Future<void> signOut() => done.future;
}

class _FailedStorage extends AuthRepository {
  @override
  Future<bool> isLoggedIn() async => throw StateError('private detail');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'a failed session read never reveals data or leaves loading stuck',
    () async {
      final bloc = AuthBloc(_FailedStorage())..add(const AuthAppStarted());
      addTearDown(bloc.close);
      final form =
          await bloc.stream
                  .firstWhere((s) => s is AuthFormState)
                  .timeout(const Duration(seconds: 2))
              as AuthFormState;
      expect(form.errorMessage, isNotNull);
      expect(form.errorMessage, isNot(contains('private detail')));
    },
  );
  test(
    'session expiration clears authenticated UI even without a page listener',
    () async {
      final repo = PendingLogout();
      final bloc = AuthBloc(repo)..add(const AuthAppStarted());
      await bloc.stream.firstWhere((s) => s is AuthAuthenticated);
      final result = bloc.stream.firstWhere((s) => s is AuthFormState);
      repo.done.complete();
      repo.expiredEvents.add(null);
      await result.timeout(const Duration(seconds: 2));
      expect(bloc.state, isA<AuthFormState>());
      await repo.expiredEvents.close();
      await bloc.close();
    },
  );
  test('hide private UI before logout network completes', () async {
    final repo = PendingLogout();
    final bloc = AuthBloc(repo)..add(const AuthAppStarted());
    await bloc.stream.firstWhere((s) => s is AuthAuthenticated);
    bloc.add(const AuthLogoutRequested());
    await Future<void>.delayed(Duration.zero);
    final during = bloc.state;
    repo.done.complete();
    await bloc.close();
    expect(during, isA<AuthLoading>());
  });
  test('AuthValidationError sets errorMessage without submitting', () async {
    final bloc = AuthBloc(_FakeAuthRepository());
    bloc.add(const AuthAppStarted());
    await bloc.stream.firstWhere((s) => s is AuthFormState);

    bloc.add(const AuthValidationError('Invalid email address.'));
    final withError = await bloc.stream.firstWhere(
      (s) => s is AuthFormState && s.errorMessage == 'Invalid email address.',
    ) as AuthFormState;

    expect(withError.submitting, isFalse);
    expect(withError.errorMessage, 'Invalid email address.');
    await bloc.close();
  });

  test('toggling mode clears the validation error', () async {
    final bloc = AuthBloc(_FakeAuthRepository());
    bloc.add(const AuthAppStarted());
    await bloc.stream.firstWhere((s) => s is AuthFormState);

    bloc.add(const AuthValidationError('Use at least 8 characters.'));
    await bloc.stream.firstWhere(
      (s) =>
          s is AuthFormState && s.errorMessage == 'Use at least 8 characters.',
    );

    bloc.add(AuthModeToggled());
    final toggled = await bloc.stream.firstWhere(
      (s) => s is AuthFormState && s.mode == AuthMode.register,
    ) as AuthFormState;

    expect(toggled.errorMessage, isNull);
    await bloc.close();
  });

  test('validation error is ignored when not on the form', () async {
    final bloc = AuthBloc(_FakeAuthRepository());
    // Still AuthInitial — never pumped to the form.
    bloc.add(const AuthValidationError('whatever'));
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(bloc.state, isA<AuthInitial>());
    await bloc.close();
  });
}
