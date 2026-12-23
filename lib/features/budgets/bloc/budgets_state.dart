import 'package:equatable/equatable.dart';

enum BudgetsStatus { initial, loading, loaded, error }

/// Budgets screen state — monthly rings + category list for the add sheet.
final class BudgetsState extends Equatable {
  const BudgetsState({
    this.status = BudgetsStatus.initial,
    this.budgets = const [],
    this.categories = const [],
    this.loadingCategories = false,
    this.categoryError = false,
    this.saving = false,
    this.selectedCategoryId,
    this.errorMessage = '',
    this.sessionExpired = false,
  });

  final BudgetsStatus status;
  final List<Map<String, dynamic>> budgets;
  final List<Map<String, dynamic>> categories;
  final bool loadingCategories;
  final bool categoryError;
  final bool saving;
  final int? selectedCategoryId;

  /// Set when [status] is error: user-facing message + whether the session died.
  final String errorMessage;
  final bool sessionExpired;

  BudgetsState copyWith({
    BudgetsStatus? status,
    List<Map<String, dynamic>>? budgets,
    List<Map<String, dynamic>>? categories,
    bool? loadingCategories,
    bool? categoryError,
    bool clearSelection = false,
    bool? saving,
    int? selectedCategoryId,
    String? errorMessage,
    bool? sessionExpired,
  }) {
    return BudgetsState(
      status: status ?? this.status,
      budgets: budgets ?? this.budgets,
      categories: categories ?? this.categories,
      loadingCategories: loadingCategories ?? this.loadingCategories,
      categoryError: categoryError ?? this.categoryError,
      saving: saving ?? this.saving,
      selectedCategoryId: clearSelection
          ? null
          : selectedCategoryId ?? this.selectedCategoryId,
      errorMessage: errorMessage ?? this.errorMessage,
      sessionExpired: sessionExpired ?? this.sessionExpired,
    );
  }

  @override
  List<Object?> get props => [
    status,
    budgets,
    categories,
    loadingCategories,
    categoryError,
    saving,
    selectedCategoryId,
    errorMessage,
    sessionExpired,
  ];
}
