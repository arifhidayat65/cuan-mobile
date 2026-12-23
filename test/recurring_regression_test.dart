import 'package:cuan_mobile/core/api/cuan_api.dart';
import 'package:dio/dio.dart';
import 'package:cuan_mobile/features/recurring/bloc/recurring_cubit.dart';
import 'package:cuan_mobile/features/recurring/data/recurring_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'dart:async';

class _Recurring extends RecurringRepository {
  final pending = Completer<int>();
  int calls = 0;
  @override
  Future<int> generate() {
    calls++;
    return pending.future;
  }

  @override
  Future<List<Map<String, dynamic>>> list() async => [];
}

void main() {
  test('only transient reads can be retried', () {
    bool allowed(String method, int status) {
      final req = RequestOptions(path: '/api/debts', method: method);
      return retryableRead(
        DioException.badResponse(
          statusCode: status,
          requestOptions: req,
          response: Response(requestOptions: req, statusCode: status),
        ),
      );
    }

    expect(allowed('GET', 503), isTrue);
    for (final code in [400, 401, 403, 404, 429]) {
      expect(allowed('GET', code), isFalse);
    }
    for (final method in ['POST', 'PATCH', 'DELETE']) {
      expect(allowed(method, 503), isFalse);
    }
  });
  test('generation errors are different from zero due transactions', () async {
    final repo = _Recurring();
    final cubit = RecurringCubit(repo);
    final result = cubit.generateNow();
    repo.pending.completeError(Exception('offline'));
    expect(await result, isNull);
    await cubit.close();
  });
  test('repeat taps use the same request', () async {
    final repo = _Recurring();
    final cubit = RecurringCubit(repo);
    final results = Future.wait([cubit.generateNow(), cubit.generateNow()]);
    repo.pending.complete(0);
    expect(await results, [0, 0]);
    expect(repo.calls, 1);
    await cubit.close();
  });
}
