import '../../../core/utils/rupiah.dart';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../data/activity_repository.dart';
import 'add_transaction_state.dart';

/// Income-like category names — matched by name since the backend has no
/// category `type` field (same regex as the web budget dialog).
final _incomeLike = RegExp(
  r'gaji|salary|bonus|pendapatan|income|pemasukan|investasi|hadiah',
  caseSensitive: false,
);

/// Filter categories by transaction type: expense shows non-income
/// categories, income shows only income-like ones.
List<Map<String, dynamic>> categoriesForType(
  List<Map<String, dynamic>> categories,
  String type,
) {
  return categories.where((c) {
    final name = '${c['name'] ?? c['label'] ?? ''}';
    final isIncomeLike = _incomeLike.hasMatch(name);
    return type == 'income' ? isIncomeLike : !isIncomeLike;
  }).toList();
}

/// Manual add-transaction form logic (Task 13 — QA audit MEDIUM finding).
class AddTransactionCubit extends Cubit<AddTransactionState> {
  AddTransactionCubit(this._repo) : super(const AddTransactionState());

  final ActivityRepository _repo;

  Future<void> load() async {
    if (isClosed) return;
    emit(state.copyWith(status: AddTransactionStatus.loading));
    try {
      final cats = await _repo.categories();
      if (isClosed) return;
      final accs = await _repo.accounts();
      if (!isClosed)
        emit(
          state.copyWith(
            status: AddTransactionStatus.ready,
            categories: cats,
            accounts: accs,
            errorMessage: null,
          ),
        );
    } catch (_) {
      if (!isClosed)
        emit(
          state.copyWith(
            status: AddTransactionStatus.failure,
            errorMessage:
                'Could not load data. Check your connection and try again.',
          ),
        );
    }
  }

  void setType(String type) {
    if (type != 'expense' && type != 'income') return;
    if (!isClosed) emit(state.copyWith(type: type));
  }

  void clearError() => emit(state.copyWith(errorMessage: null));

  /// Validates and submits. Returns true on success.
  Future<bool> submit({
    required String amountText,
    required int? categoryId,
    required String? accountId,
    required String? description,
    required String date,
  }) async {
    final amount = parseRupiah(amountText)?.toDouble();
    if (amount == null) {
      if (!isClosed)
        emit(
          state.copyWith(
            status: AddTransactionStatus.failure,
            errorMessage: 'Enter an amount greater than zero.',
          ),
        );
      return false;
    }
    if (categoryId == null) {
      if (!isClosed)
        emit(
          state.copyWith(
            status: AddTransactionStatus.failure,
            errorMessage: 'Select a category first.',
          ),
        );
      return false;
    }
    if (accountId == null || accountId.isEmpty) {
      if (!isClosed)
        emit(
          state.copyWith(
            status: AddTransactionStatus.failure,
            errorMessage: 'Select an account first.',
          ),
        );
      return false;
    }
    if (!isClosed)
      emit(
        state.copyWith(status: AddTransactionStatus.saving, errorMessage: null),
      );
    try {
      await _repo.createTransaction(
        type: state.type,
        amount: amount,
        categoryId: categoryId,
        accountId: accountId,
        description: description?.trim().isEmpty == true ? null : description,
        date: date,
      );
      if (!isClosed) emit(state.copyWith(status: AddTransactionStatus.success));
      return true;
    } catch (_) {
      if (!isClosed)
        emit(
          state.copyWith(
            status: AddTransactionStatus.failure,
            errorMessage:
                'Could not save. Check your connection and try again.',
          ),
        );
      return false;
    }
  }
}
