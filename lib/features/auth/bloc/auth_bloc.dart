import '../../settings/presentation/personalization.dart';
import '../../activity/data/local_ledger.dart';

import 'dart:async';

import '../../settings/data/backup_service.dart';

import 'package:dio/dio.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/api/cuan_api.dart';
import '../data/auth_repository.dart';
import 'auth_event.dart';
import 'auth_state.dart';

/// Authentication flow: session check → login/register → logout.
///
/// Side effects: syncs the FCM device token after login, and unregisters it
/// (while still authed) before sign-out.
class AuthBloc extends Bloc<AuthEvent, AuthState> {
  AuthBloc(this._repo) : super(const AuthInitial()) {
    on<AuthAppStarted>(_onAppStarted);
    on<AuthLoginSubmitted>(_onLoginSubmitted);
    on<AuthRegisterSubmitted>(_onRegisterSubmitted);
    on<AuthModeToggled>(_onModeToggled);
    on<AuthValidationError>(_onValidationError);
    on<AuthLogoutRequested>(_onLogoutRequested);
    on<AuthSecondFactorSubmitted>(_onSecondFactorSubmitted);
    on<AuthSecondFactorCancelled>(_onSecondFactorCancelled);
    _expiration = _repo.expired.listen((_) {
      if (!isClosed && state is AuthAuthenticated)
        add(const AuthLogoutRequested());
    });
  }

  final AuthRepository _repo;
  late final StreamSubscription<void> _expiration;

  @override
  Future<void> close() async {
    await _expiration.cancel();
    return super.close();
  }

  Future<void> _rememberOwner() async {
    try {
      await LocalLedger.owner(online: true);
    } catch (_) {}
  }

  Future<void> _onAppStarted(
    AuthAppStarted event,
    Emitter<AuthState> emit,
  ) async {
    emit(const AuthLoading());
    final bool loggedIn;
    try {
      loggedIn = await _repo.isLoggedIn();
    } catch (_) {
      emit(
        const AuthFormState(
          errorMessage: 'Cannot read session. Sign in again.',
        ),
      );
      return;
    }
    if (loggedIn) {
      emit(const AuthAuthenticated());
      unawaited(notifications.startSession());
      unawaited(_rememberOwner());
    } else {
      emit(const AuthFormState());
    }
  }

  Future<void> _onLoginSubmitted(
    AuthLoginSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    final current = state;
    if (current is! AuthFormState || current.submitting) return;
    emit(current.copyWith(submitting: true, errorMessage: null));
    try {
      await dashboard.resetWidgetConsent();
      await LocalLedger.forget();
      await _repo.signIn(event.email, event.password);
      emit(const AuthAuthenticated());
      unawaited(notifications.startSession());
      unawaited(_rememberOwner());
    } on TwoFactorRequired {
      emit(const AuthSecondFactor());
    } catch (e) {
      // Distinguish network failures from wrong credentials so the next
      // debug session doesn't start from a misleading message.
      emit(
        AuthFormState(
          mode: AuthMode.login,
          errorMessage: _loginErrorMessage(e),
        ),
      );
    }
  }

  Future<void> _onSecondFactorSubmitted(
    AuthSecondFactorSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    final current = state;
    if (current is! AuthSecondFactor || current.submitting) return;
    final code = event.code.trim();
    if (event.backup
        ? code.isEmpty
        : !RegExp(r'^\d{6}(\d{2})?$').hasMatch(code)) {
      emit(const AuthSecondFactor(errorMessage: 'Check the code format.'));
      return;
    }
    emit(const AuthSecondFactor(submitting: true));
    try {
      await _repo.verifyLogin(code, backup: event.backup);
      emit(const AuthAuthenticated());
      unawaited(notifications.startSession());
      unawaited(_rememberOwner());
    } catch (error) {
      emit(
        AuthSecondFactor(
          errorMessage: authActionError(
            error,
            invalid: 'Code rejected. Check the code or sign in again.',
          ),
        ),
      );
    }
  }

  Future<void> _onSecondFactorCancelled(
    AuthSecondFactorCancelled event,
    Emitter<AuthState> emit,
  ) async {
    final current = state;
    if (current is! AuthSecondFactor || current.submitting) return;
    emit(const AuthSecondFactor(submitting: true));
    try {
      await _repo.cancelLoginChallenge();
      emit(const AuthFormState());
    } catch (_) {
      emit(
        const AuthSecondFactor(
          errorMessage: 'Cannot clear verification session. Try again.',
        ),
      );
    }
  }

  /// Map a sign-in failure to a message that says what actually went wrong.
  String _loginErrorMessage(Object e) {
    if (e is DioException) {
      switch (e.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.transformTimeout:
        case DioExceptionType.connectionError:
        case DioExceptionType.badCertificate:
        case DioExceptionType.unknown:
          return 'Cannot reach the server. Check your connection.';
        case DioExceptionType.badResponse:
          final code = e.response?.statusCode;
          if (code == 401 || code == 400) {
            return 'Sign-in failed. Check your email and password.';
          }
          return 'Server error ($code). Try again later.';
        case DioExceptionType.cancel:
          return 'Sign-in canceled. Try again.';
      }
    }
    return 'Sign-in failed. Try again.';
  }

  Future<void> _onRegisterSubmitted(
    AuthRegisterSubmitted event,
    Emitter<AuthState> emit,
  ) async {
    final current = state;
    if (current is! AuthFormState || current.submitting) return;
    emit(current.copyWith(submitting: true, errorMessage: null));
    try {
      await _repo.signUp(event.name, event.email, event.password);
      // Signup no longer auto-logs in (anti-enumeration).
      // Show login form with success message.
      emit(
        const AuthFormState(
          mode: AuthMode.login,
          errorMessage: 'Registration complete. Please sign in.',
        ),
      );
    } catch (_) {
      emit(
        const AuthFormState(
          mode: AuthMode.register,
          errorMessage: 'Registration failed. Try again.',
        ),
      );
    }
  }

  void _onModeToggled(AuthModeToggled event, Emitter<AuthState> emit) {
    final current = state;
    if (current is! AuthFormState || current.submitting) return;
    emit(
      current.copyWith(
        mode: current.mode == AuthMode.login
            ? AuthMode.register
            : AuthMode.login,
        errorMessage: null,
      ),
    );
  }

  /// Surfaces a client-side validation failure through the inline form
  /// error UI. No network call is made.
  void _onValidationError(AuthValidationError event, Emitter<AuthState> emit) {
    final current = state;
    if (current is! AuthFormState || current.submitting) return;
    emit(current.copyWith(errorMessage: event.message));
  }

  Future<void> _onLogoutRequested(
    AuthLogoutRequested event,
    Emitter<AuthState> emit,
  ) async {
    if (state is! AuthAuthenticated) return;
    emit(const AuthLoading());
    unawaited(dashboard.resetWidgetConsent().catchError((Object _) {}));
    unawaited(BackupService.cleanup());
    try {
      await _repo.beginLogout();
      try {
        await LocalLedger.forget();
      } catch (_) {}
      await notifications.onLogout().timeout(const Duration(seconds: 3));
    } catch (_) {
      // Push cleanup cannot block cookie revocation.
    }
    try {
      await _repo.signOut();
    } catch (_) {
      emit(
        const AuthFormState(
          errorMessage:
              'Could not clear the session. Close the app and try again.',
        ),
      );
      return;
    }
    emit(const AuthFormState());
  }
}
