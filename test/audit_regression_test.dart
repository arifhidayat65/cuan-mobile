import 'package:cuan_mobile/app.dart';
import 'package:cuan_mobile/features/shell/bloc/navigation_cubit.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter/widgets.dart';
import 'package:cuan_mobile/features/activity/bloc/activity_cubit.dart';

import 'dart:async';

import 'package:cuan_mobile/features/activity/bloc/add_transaction_cubit.dart';
import 'package:cuan_mobile/features/activity/data/activity_repository.dart';
import 'package:cuan_mobile/features/splitbill/bloc/split_bill_cubit.dart';
import 'package:cuan_mobile/features/assistant/bloc/assistant_cubit.dart';
import 'package:cuan_mobile/features/assistant/data/assistant_repository.dart';
import 'package:flutter_test/flutter_test.dart';

class Ledger extends ActivityRepository {
  final amounts = <double>[];
  @override
  Future<void> createTransaction({
    required String type,
    required double amount,
    required int categoryId,
    required String accountId,
    String? description,
    String? date,
  }) async {
    amounts.add(amount);
  }
}

class Chat extends AssistantRepository {
  final reply = Completer<Map<String, dynamic>>();
  @override
  Future<Map<String, dynamic>> chat(String message) => reply.future;
}

class History extends ActivityRepository {
  @override
  Future<List<Map<String, dynamic>>> transactions({int limit = 100}) async =>
      List.generate(
        limit > 101 ? 101 : limit,
        (i) => {'id': i, 'description': 'payment ${i + 1}'},
      );
}

void main() {
  testWidgets('logout discards chat and active tab before another login', (
    tester,
  ) async {
    final chat = Chat();
    late AssistantCubit assistant;
    late NavigationCubit navigation;
    Widget session(bool loggedIn) =>
        RepositoryProvider<AssistantRepository>.value(
          value: chat,
          child: SessionScope(
            signedIn: loggedIn,
            child: Builder(
              builder: (context) {
                if (loggedIn) {
                  assistant = context.read<AssistantCubit>();
                  navigation = context.read<NavigationCubit>();
                }
                return const SizedBox();
              },
            ),
          ),
        );
    await tester.pumpWidget(session(true));
    navigation.selectTab(2);
    final first = assistant;
    final pending = assistant.send('private A');
    await tester.pumpWidget(session(false));
    expect(first.isClosed, isTrue);
    await tester.pumpWidget(session(true));
    chat.reply.complete({'reply': 'private reply A'});
    await pending;
    expect(navigation.state, 0);
    expect(
      assistant.state.messages.any((m) => m.text.contains('private')),
      isFalse,
    );
    expect(assistant.state.busy, isFalse);
  });
  test('search includes the 101st transaction after loading more without duplicates', () async {
    final history = ActivityCubit(History());
    addTearDown(history.close);
    await history.load();
    history.setQuery('payment 101');
    expect(history.state.visible, isEmpty);
    await history.loadMore();
    expect(history.state.visible.single['id'], 100);
    expect(history.state.transactions.length, 101);
    expect(
      history.state.transactions.map((row) => row['id']).toSet().length,
      101,
    );
  });
  test('late reply after session disposal is ignored', () async {
    final chat = Chat();
    final assistant = AssistantCubit(chat);
    final pending = assistant.send('demo');
    await assistant.close();
    chat.reply.complete({'reply': 'old reply'});
    await pending;
    expect(assistant.state.messages.last.text, 'demo');
  });
  test('IDR grouping is consistent across both forms', () async {
    final ledger = Ledger();
    final entry = AddTransactionCubit(ledger);
    final split = SplitBillCubit()..setTotal('100.000');
    addTearDown(entry.close);
    addTearDown(split.close);
    await entry.submit(
      amountText: '100.000',
      categoryId: 1,
      accountId: 'demo',
      description: null,
      date: '2026-01-01',
    );
    expect(ledger.amounts.single, 100000);
    expect(split.state.total, ledger.amounts.single);
  });
  for (final input in ['12.34', 'NaN', 'Infinity']) {
    test('Reject ambiguous or non-finite IDR $input', () async {
      final ledger = Ledger();
      final entry = AddTransactionCubit(ledger);
      addTearDown(entry.close);
      await entry.submit(
        amountText: input,
        categoryId: 1,
        accountId: 'demo',
        description: null,
        date: '2026-01-01',
      );
      expect(ledger.amounts, isEmpty);
    });
  }
  test('Clear chat discards pending replies', () async {
    final chat = Chat();
    final assistant = AssistantCubit(chat);
    addTearDown(assistant.close);
    final pending = assistant.send('demo');
    assistant.clear();
    chat.reply.complete({'reply': 'old reply'});
    await pending;
    expect(assistant.state.messages, isEmpty);
  });
}
