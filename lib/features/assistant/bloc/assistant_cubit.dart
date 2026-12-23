import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/assistant_repository.dart';
import 'assistant_state.dart';

/// AI chat — appends user/assistant messages, tracks in-flight replies.
class AssistantCubit extends Cubit<AssistantState> {
  AssistantCubit(this._repo)
    : super(
        const AssistantState(
          messages: [
            ChatMessage(
              false,
              'Hi, I\'m Cuan. Tell me about your income or expenses '
              'and I\'ll record them.\n\n'
              'Example: "Lunch \$12.50 from my checking account"',
            ),
          ],
        ),
      );

  final AssistantRepository _repo;
  int _generation = 0;

  Future<void> send(String text) async {
    final generation = _generation;
    final trimmed = text.trim();
    if (trimmed.isEmpty || state.busy) return;
    emit(
      state.copyWith(
        messages: [...state.messages, ChatMessage(true, trimmed)],
        busy: true,
      ),
    );
    try {
      final data = await _repo.chat(trimmed);
      if (isClosed || generation != _generation) return;
      final reply = (data['reply'] as String?) ?? 'OK.';
      final txs = data['transactions'] is List
          ? List<Map<String, dynamic>>.from(data['transactions'] as List)
          : null;
      emit(
        state.copyWith(
          messages: [...state.messages, ChatMessage(false, reply, txs)],
          busy: false,
        ),
      );
    } catch (_) {
      if (isClosed || generation != _generation) return;
      emit(
        state.copyWith(
          messages: [
            ...state.messages,
            const ChatMessage(
              false,
              'I\'m unavailable right now. Please try again in a moment.',
            ),
          ],
          busy: false,
        ),
      );
    }
  }

  void clear() {
    _generation++;
    emit(AssistantState(listening: state.listening));
  }

  /// Voice input state — driven by the page's speech callbacks.
  void setListening(bool listening) =>
      emit(state.copyWith(listening: listening));

  void setRecognized(String text) => emit(state.copyWith(recognized: text));
}
