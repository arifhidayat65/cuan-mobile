import 'package:dio/dio.dart';

/// A classified load failure: a user-facing Indonesian message plus whether
/// the failure means the session is dead (→ redirect to login).
class LoadError {
  const LoadError({required this.message, this.sessionExpired = false});

  final String message;
  final bool sessionExpired;
}

/// Map a thrown error to a [LoadError] with a message the user can act on.
LoadError classifyLoadError(Object e) {
  if (e is DioException) {
    final code = e.response?.statusCode;
    if (code == 403) {
      return const LoadError(
        message: 'Access denied. You are still signed in.',
      );
    }
    if (code == 401) {
      return const LoadError(
        message: 'Session expired. Sign in again.',
        sessionExpired: true,
      );
    }
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.connectionError:
      case DioExceptionType.badCertificate:
      case DioExceptionType.unknown:
        return const LoadError(
          message: 'Cannot reach the server. Check your internet connection and try again.',
        );
      case DioExceptionType.badResponse:
        return LoadError(message: 'Server error ($code). Try again later.');
      case DioExceptionType.cancel:
        return const LoadError(message: 'Request canceled. Try again.');
    }
  }
  return const LoadError(message: 'Something went wrong. Try again.');
}
