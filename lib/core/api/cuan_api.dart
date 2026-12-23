import 'dart:async';
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'auth_state_cache.dart';
import 'rate_limit_interceptor.dart';
import 'secure_cookie_storage.dart';
import 'session_interceptor.dart';

bool retryableRead(DioException error) {
  if (error.requestOptions.method.toUpperCase() != 'GET') return false;
  return error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      {502, 503, 504}.contains(error.response?.statusCode);
}

class TwoFactorRequired implements Exception {
  const TwoFactorRequired();
}

enum UserDeletion { deleted, emailVerificationRequired }

String authActionError(Object error, {required String invalid}) {
  if (error is FormatException) return 'Unexpected server response.';
  if (error is DioException) {
    final status = error.response?.statusCode;
    final body = error.response?.data;
    final code = body is Map ? body['code'] : null;
    if (status == 404 ||
        status == 405 ||
        status == 501 ||
        code == 'TOTP_NOT_CONFIGURED') {
      return 'This feature is not available on the server yet.';
    }
    if (status == 429) return 'Too many attempts. Try again later.';
    if (status == 400 || status == 401 || status == 403) return invalid;
    if (status == null) return 'Connection lost. Try again.';
  }
  return 'Request failed. Try again later.';
}

/// API client for the Cuan backend.
/// Uses persistent cookies (Better Auth session) via dio_cookie_manager.
class CuanApi {
  static const baseUrl = 'https://cuan-core.akudong85.workers.dev';

  late final Dio dio;
  bool _ready = false;
  final _expired = StreamController<void>.broadcast(sync: true);
  Stream<void> get expired => _expired.stream;
  PersistCookieJar? _jar;
  int _generation = 0;
  int get sessionGeneration => _generation;
  CancelToken _requests = CancelToken();
  bool _ending = false;

  void _rotate() {
    _requests.cancel('Session changed');
    _requests = CancelToken();
    dio.options.extra['generation'] = ++_generation;
  }

  bool _stale(RequestOptions options) =>
      options.extra['generation'] != _generation;

  /// Local login-state cache: avoids a network hit on every app start.
  /// Authoritative state still lives server-side; a 401 on any
  /// authenticated call invalidates the cache (see
  /// [SessionInvalidatedInterceptor]).
  final AuthStateCache _authState = AuthStateCache();

  Future<void> init() async {
    if (_ready) return;
    final dir = await getApplicationDocumentsDirectory();
    final secureStorage = SecureCookieStorage();
    // One-time migration from the legacy plaintext cookie files.
    // Best-effort: on failure the user simply re-logs in.
    try {
      await migrateLegacyCookies(
        legacyDirPath: '${dir.path}/cookies',
        target: secureStorage,
      );
    } catch (_) {}
    var jar = PersistCookieJar(storage: secureStorage);
    _jar = jar;
    if (await _authState.read() == false) {
      try {
        await jar.deleteAll();
      } catch (_) {
        await secureStorage.clearSession();
        jar = PersistCookieJar(storage: secureStorage);
        _jar = jar;
      }
    }
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        extra: {'generation': _generation},
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Content-Type': 'application/json',
          'x-timezone': 'America/New_York',
        },
      ),
    );
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          if (_stale(options) ||
              (_ending &&
                  options.path != '/auth/api/sign-out' &&
                  !(options.path == '/api/fcm-tokens' &&
                      options.method == 'DELETE'))) {
            return handler.reject(
              DioException(
                requestOptions: options,
                type: DioExceptionType.cancel,
              ),
            );
          }
          options.cancelToken ??= _requests;
          handler.next(options);
        },
        onResponse: (response, handler) {
          if (_stale(response.requestOptions)) {
            return handler.reject(
              DioException(
                requestOptions: response.requestOptions,
                type: DioExceptionType.cancel,
              ),
            );
          }
          handler.next(response);
        },
        onError: (error, handler) {
          if (_stale(error.requestOptions)) return handler.reject(error);
          handler.next(error);
        },
      ),
    );
    dio.interceptors.add(RateLimitInterceptor());
    dio.interceptors.add(CookieManager(jar));
    dio.interceptors.add(
      SessionInvalidatedInterceptor(
        shouldInvalidate: (request) =>
            !_ending &&
            !_stale(request) &&
            request.extra['ignoreAuthFailure'] != true &&
            !request.path.startsWith('/auth/api/sign-'),
        onSessionInvalidated: () async {
          _expired.add(null);
          await _authState.clear();
        },
      ),
    );
    _ready = true;
  }

  /// Cached login check: trusts the local cache and skips the network.
  /// With no cache, verify only if a session cookie might exist and cache
  /// the result. A stale `true` self-heals: the first authenticated call
  /// that returns 401 clears the cache (see [SessionInvalidatedInterceptor]).
  Future<bool> get isLoggedIn async {
    final cached = await _authState.read();
    if (cached != null) return cached;
    try {
      final jar = _jar;
      if (jar != null) {
        final cookies = await jar.loadForRequest(
          Uri.parse('$baseUrl/api/financial-accounts'),
        );
        if (cookies.isEmpty) return false;
      }
      final res = await dio.get('/api/financial-accounts');
      final ok = res.statusCode == 200;
      await _authState.write(ok);
      return ok;
    } on DioException catch (error) {
      if (error.response?.statusCode == 401) await _authState.clear();
      return false;
    }
  }

  Future<void> signIn(String email, String password) async {
    await _jar?.deleteAll();
    await _authState.write(false);
    final result = await _authPost('/sign-in/email', {
      'email': email,
      'password': password,
    });
    if (result is Map && result['twoFactorRedirect'] == true) {
      throw const TwoFactorRequired();
    }
    if (!_isAuthResult(result)) {
      // A gateway may omit the token from a cookie-based sign-in response.
      // Require the server to confirm that cookie before caching the login.
      await currentAuthSession();
    }
    _rotate();
    await _authState.write(true);
  }

  Future<dynamic> _authPost(String path, Map<String, dynamic> payload) async {
    final response = await dio.post(
      '/auth/api$path',
      data: payload,
      options: Options(
        headers: {'Origin': baseUrl},
        extra: {'ignoreAuthFailure': true},
      ),
    );
    return _authPayload(response.data);
  }

  dynamic _authPayload(dynamic body) =>
      body is Map && body.containsKey('data') ? body['data'] : body;

  void _requireStatus(dynamic result) {
    if (result is! Map || result['status'] != true) {
      throw const FormatException('Unexpected authentication response');
    }
  }

  bool _isAuthResult(dynamic result) =>
      result is Map &&
      result['user'] is Map &&
      result['token'] is String &&
      (result['token'] as String).isNotEmpty;

  Future<Map<String, dynamic>> currentAuthSession() async {
    final response = await dio.get('/auth/api/get-session');
    final result = _authPayload(response.data);
    if (result is! Map ||
        result['user'] is! Map ||
        (result['user'] as Map)['id'] is! String ||
        ((result['user'] as Map)['id'] as String).isEmpty) {
      throw const FormatException('Missing authentication session');
    }
    return Map<String, dynamic>.from(result);
  }

  Future<List<Map<String, dynamic>>> listAuthSessions() async {
    final response = await dio.get('/auth/api/list-sessions');
    final result = _authPayload(response.data);
    if (result is! List) {
      throw const FormatException('Unexpected session list');
    }
    return List<Map<String, dynamic>>.from(result);
  }

  Future<void> revokeAuthSession(String token) async =>
      _requireStatus(await _authPost('/revoke-session', {'token': token}));

  Future<void> revokeAllAuthSessions() async =>
      _requireStatus(await _authPost('/revoke-sessions', {}));

  Future<void> requestPasswordReset(String email) async => _requireStatus(
    await _authPost('/request-password-reset', {'email': email}),
  );

  Future<void> resetPassword(String token, String newPassword) async =>
      _requireStatus(
        await _authPost('/reset-password', {
          'token': token,
          'newPassword': newPassword,
        }),
      );

  Future<UserDeletion> deleteUser(String password, {String? token}) async {
    final result = await _authPost('/delete-user', {
      'password': password,
      if (token != null) 'token': token,
    });
    if (result is Map && result['success'] == true) {
      switch (result['message']) {
        case 'User deleted':
          return UserDeletion.deleted;
        case 'Verification email sent':
          return UserDeletion.emailVerificationRequired;
      }
    }
    throw const FormatException('Unexpected account deletion response');
  }

  Future<({String secret, List<String> backupCodes})> enableTotp(
    String password,
  ) async {
    final result = await _authPost('/two-factor/enable', {
      'password': password,
    });
    if (result is Map &&
        result['totpURI'] is String &&
        result['backupCodes'] is List) {
      final uri = Uri.tryParse(result['totpURI'] as String);
      final secret = uri?.queryParameters['secret'];
      if (uri?.scheme == 'otpauth' &&
          uri?.host == 'totp' &&
          secret != null &&
          secret.isNotEmpty) {
        return (
          secret: secret,
          backupCodes: List<String>.from(result['backupCodes'] as List),
        );
      }
    }
    throw const FormatException('Unexpected authenticator setup response');
  }

  Future<void> disableTotp(String password) async => _requireStatus(
    await _authPost('/two-factor/disable', {'password': password}),
  );

  Future<void> verifyTotp(
    String code, {
    bool login = false,
    bool backup = false,
  }) async {
    final result = await _authPost(
      backup ? '/two-factor/verify-backup-code' : '/two-factor/verify-totp',
      {'code': code, 'trustDevice': false},
    );
    if (!_isAuthResult(result)) {
      throw const FormatException('Unexpected authentication response');
    }
    if (login) {
      _rotate();
      await _authState.write(true);
    }
  }

  Future<void> cancelTotpLogin() async {
    await _jar?.deleteAll();
    await _authState.write(false);
  }

  Future<void> signUp(String name, String email, String password) async {
    await dio.post(
      '/auth/api/sign-up/email',
      data: {'name': name, 'email': email, 'password': password},
      options: Options(headers: {'Origin': baseUrl}),
    );
    // Sign-up does not create a session (user must log in afterwards),
    // so explicitly record logged-out rather than leaving stale state.
    await _authState.write(false);
  }

  // Invalidate in-flight work immediately, before best-effort FCM cleanup.
  Future<void> beginLogout() async {
    if (!_ready || _ending) return;
    _ending = true;
    _rotate();
    await _authState.clear();
  }

  Future<void> signOut() async {
    try {
      await beginLogout();
      await _authState.clear();
      try {
        await dio
            .post('/auth/api/sign-out')
            .timeout(const Duration(seconds: 5));
      } catch (_) {
        // Local revocation must also work without a network.
      }
    } finally {
      _rotate();
      try {
        await _jar?.deleteAll();
      } catch (_) {
        await SecureCookieStorage().clearSession();
        rethrow;
      } finally {
        _ending = false;
      }
    }
  }

  /// Register this device for push notifications (FCM).
  Future<void> registerFcmToken(String token) async {
    await dio.post(
      '/api/fcm-tokens',
      data: {'token': token, 'platform': Platform.isIOS ? 'ios' : 'android'},
    );
  }

  /// Remove this device's push token (call before sign-out while authed).
  Future<void> unregisterFcmToken(String token) async {
    try {
      await dio.delete('/api/fcm-tokens', data: {'token': token});
    } catch (e) {
      // Best-effort cleanup: log in debug so failures are visible to devs,
      // but don't block the sign-out flow.
      debugPrint('CuanApi.unregisterFcmToken failed: $e');
    }
  }

  // Retry one transient read only. A session change must never replay a request
  // under a different account. Writes always require an explicit user action.
  Future<Response<dynamic>> _read(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    final generation = _generation;
    Future<Response<dynamic>> send() =>
        dio.get(path, queryParameters: queryParameters);
    try {
      return await send();
    } on DioException catch (error) {
      if (!retryableRead(error) || generation != _generation || _ending)
        rethrow;
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (generation != _generation || _ending) rethrow;
      return send();
    }
  }

  Future<List<Map<String, dynamic>>> accounts() async {
    final res = await _read('/api/financial-accounts');
    return List<Map<String, dynamic>>.from(res.data['data'] as List);
  }

  /// Create a financial account.
  /// [type] must be one of: bank, e-wallet, cash, other.
  Future<Map<String, dynamic>> createAccount({
    required String name,
    required String type,
    double? initialBalance,
  }) async {
    final res = await dio.post(
      '/api/financial-accounts',
      data: {
        'name': name,
        'type': type,
        if (initialBalance != null) 'initialBalance': initialBalance,
      },
    );
    return Map<String, dynamic>.from(res.data['data'] as Map);
  }

  /// Delete a financial account.
  Future<void> deleteAccount(String id) async {
    await dio.delete('/api/financial-accounts/$id');
  }

  Future<List<Map<String, dynamic>>> transactions({int limit = 50}) async {
    final res = await _read(
      '/api/transactions',
      queryParameters: {'limit': limit},
    );
    final data = res.data['data'];
    if (data is List) return List<Map<String, dynamic>>.from(data);
    if (data is Map && data['items'] is List) {
      return List<Map<String, dynamic>>.from(data['items'] as List);
    }
    return [];
  }

  /// Monthly stats (income/expense/net) for a date range — real data.
  Future<Map<String, double>> transactionStats({
    required String from,
    required String to,
  }) async {
    try {
      final res = await _read(
        '/api/transactions/stats',
        queryParameters: {'from': from, 'to': to},
      );
      final summary = res.data?['data']?['summary'] as Map?;
      if (summary == null) return {};
      return {
        'income': ((summary['totalIncome'] as num?)?.toDouble() ?? 0),
        'expense': ((summary['totalExpense'] as num?)?.toDouble() ?? 0),
        'net': ((summary['netSavings'] as num?)?.toDouble() ?? 0),
      };
    } catch (_) {
      return {};
    }
  }

  Future<List<Map<String, dynamic>>> budgets(String month) async {
    final res = await _read('/api/budgets', queryParameters: {'month': month});
    return List<Map<String, dynamic>>.from(res.data['data'] as List);
  }

  Future<List<Map<String, dynamic>>> categories() async {
    final res = await _read('/api/categories');
    return List<Map<String, dynamic>>.from(res.data['data'] as List);
  }

  Future<Map<String, dynamic>> chat(String message) async {
    final res = await dio.post(
      '/api/chat/',
      data: {
        'message': message,
        'locale': 'en',
        'history': [],
        'timezone': 'America/New_York',
      },
    );
    return Map<String, dynamic>.from(res.data['data'] as Map);
  }

  Future<void> createTransaction({
    required String type,
    required double amount,
    required int categoryId,
    required String accountId,
    String? description,
    String? date,
  }) async {
    await dio.post(
      '/api/transactions',
      data: {
        'type': type,
        'amount': amount,
        'categoryId': categoryId,
        'accountId': accountId,
        'description': description ?? '',
        // Backend accepts an explicit date (YYYY-MM-DD); defaults to today.
        'date': date ?? DateTime.now().toIso8601String().split('T').first,
      },
    );
  }

  Future<void> createBudget({
    required int categoryId,
    required double limit,
    required String month,
  }) async {
    // Backend expects amount as decimal string (ADR-004, no float arithmetic).
    final amount = limit % 1 == 0 ? limit.toInt().toString() : limit.toString();
    await dio.post(
      '/api/budgets',
      data: {'categoryId': categoryId, 'amount': amount, 'month': month},
    );
  }

  /// Change password via better-auth.
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await dio.post(
      '/auth/api/change-password',
      data: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
  }

  // --- Recurring transactions ---

  Future<List<Map<String, dynamic>>> recurring() async {
    final res = await _read('/api/recurring');
    final data = res.data['data'] as List;
    return data.cast<Map<String, dynamic>>();
  }

  Future<void> createRecurring(Map<String, dynamic> payload) async {
    await dio.post('/api/recurring', data: payload);
  }

  Future<void> updateRecurring(String id, Map<String, dynamic> payload) async {
    await dio.patch('/api/recurring/$id', data: payload);
  }

  Future<void> deleteRecurring(String id) async {
    await dio.delete('/api/recurring/$id');
  }

  Future<int> generateRecurring() async {
    final res = await dio.post('/api/recurring/generate');
    return (res.data['data']['generated'] as num?)?.toInt() ?? 0;
  }

  // --- Insights ---

  Future<Map<String, dynamic>> healthScore(String month) async {
    final res = await _read(
      '/api/insights/health-score',
      queryParameters: {'month': month},
    );
    return (res.data['data'] as Map).cast<String, dynamic>();
  }

  // --- Savings goals ---

  Future<List<Map<String, dynamic>>> savingsGoals() async {
    final res = await _read('/api/savings-goals');
    return (res.data['data'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> createSavingsGoal(Map<String, dynamic> payload) async {
    await dio.post('/api/savings-goals', data: payload);
  }

  Future<void> addFunds(String id, String amount) async {
    await dio.post(
      '/api/savings-goals/$id/add-funds',
      data: {'amount': amount},
    );
  }

  Future<void> deleteSavingsGoal(String id) async {
    await dio.delete('/api/savings-goals/$id');
  }

  // --- Debts ---

  Future<List<Map<String, dynamic>>> debts({String? type}) async {
    final res = await _read(
      '/api/debts',
      queryParameters: {if (type != null) 'type': type},
    );
    return (res.data['data'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> createDebt(Map<String, dynamic> payload) async {
    await dio.post('/api/debts', data: payload);
  }

  Future<void> payDebt(String id, String amount) async {
    await dio.post('/api/debts/$id/pay', data: {'amount': amount});
  }

  Future<void> deleteDebt(String id) async {
    await dio.delete('/api/debts/$id');
  }

  // --- Backup ---

  Future<Map<String, dynamic>> backupExport() async {
    final res = await _read('/api/backup/export');
    return (res.data as Map).cast<String, dynamic>();
  }
}

final api = CuanApi();
