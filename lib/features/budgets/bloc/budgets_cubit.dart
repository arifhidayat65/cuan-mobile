import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/format.dart';
import '../../../core/utils/load_error.dart';
import '../data/budgets_repository.dart';
import 'budgets_state.dart';

/// Monthly budget rings + add-budget sheet data.
class BudgetsCubit extends Cubit<BudgetsState> {
  BudgetsCubit(this._repo) : super(const BudgetsState());

  final BudgetsRepository _repo;

  Future<void> load() async {
    if (isClosed) return;
    emit(state.copyWith(status: BudgetsStatus.loading));
    try {
      final budgets = await _repo.budgets(monthKey(DateTime.now()));
      if (!isClosed)
        emit(state.copyWith(status: BudgetsStatus.loaded, budgets: budgets));
    } catch (e) {
      final err = classifyLoadError(e);
      if (!isClosed)
        emit(
          state.copyWith(
            status: BudgetsStatus.error,
            errorMessage: err.message,
            sessionExpired: err.sessionExpired,
          ),
        );
    }
  }

  Future<void> loadCategories() async {
    if (isClosed || state.loadingCategories) return;
    emit(
      state.copyWith(
        loadingCategories: true,
        categoryError: false,
        clearSelection: true,
        categories: const [],
      ),
    );
    try {
      final cats = await _repo.categories();
      if (!isClosed)
        emit(state.copyWith(loadingCategories: false, categories: cats));
    } catch (_) {
      if (!isClosed)
        emit(state.copyWith(loadingCategories: false, categoryError: true));
    }
  }

  void selectCategory(int? id) => emit(state.copyWith(selectedCategoryId: id));

  /// Returns true when the budget was saved.
  Future<bool> createBudget({
    required int categoryId,
    required double limit,
  }) async {
    if (!isClosed) emit(state.copyWith(saving: true));
    try {
      await _repo.createBudget(
        categoryId: categoryId,
        limit: limit,
        month: monthKey(DateTime.now()),
      );
      if (!isClosed) emit(state.copyWith(saving: false));
      await load();
      return true;
    } catch (_) {
      if (!isClosed) emit(state.copyWith(saving: false));
      return false;
    }
  }
}
