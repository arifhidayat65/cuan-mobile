import '../../../core/api/cuan_api.dart';

/// Auth data layer — thin wrapper around [CuanApi] auth endpoints.
class AuthRepository {
  Stream<void> get expired => api.expired;
  Future<bool> isLoggedIn() => api.isLoggedIn;

  Future<void> signIn(String email, String password) =>
      api.signIn(email, password);

  Future<void> signUp(String name, String email, String password) =>
      api.signUp(name, email, password);

  Future<void> beginLogout() => api.beginLogout();
  Future<void> signOut() => api.signOut();

  Future<void> verifyLogin(String code, {required bool backup}) =>
      api.verifyTotp(code, login: true, backup: backup);

  Future<void> cancelLoginChallenge() => api.cancelTotpLogin();

  /// Current session user (`name`, `email`), or null when logged out.
  Future<Map<String, String>?> sessionUser() async {
    try {
      final user = (await api.currentAuthSession())['user'] as Map;
      return {
        'name': user['name']?.toString() ?? '',
        'email': user['email']?.toString() ?? '',
      };
    } catch (_) {
      return null;
    }
  }
}
