import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/utils/load_error.dart';
import '../data/activity_repository.dart';
import 'activity_state.dart';

/// Transaction ledger with filter chips + search.
class ActivityCubit extends Cubit<ActivityState> {
  ActivityCubit(this._repo) : super(const ActivityState());

  final ActivityRepository _repo;

  int _limit = 100;
  int _request = 0;

  Future<void> load() => _fetch(_limit);

  // This API accepts a limit, but does not promise cursor/offset support.
  // Replace the snapshot rather than appending overlapping pages.
  Future<void> loadMore() async {
    if (state.status != ActivityStatus.loaded ||
        !state.canLoadMore ||
        _limit >= 2000)
      return;
    await _fetch(_limit + 100);
  }

  Future<void> _fetch(int limit) async {
    if (isClosed) return;
    final request = ++_request;
    emit(
      state.copyWith(
        status: ActivityStatus.loading,
        sessionExpired: false,
        errorMessage: '',
      ),
    );
    try {
      final txs = await _repo.transactions(limit: limit);
      if (isClosed || request != _request) return;
      _limit = limit;
      emit(
        state.copyWith(
          status: ActivityStatus.loaded,
          transactions: txs,
          canLoadMore: limit < 2000 && txs.length >= limit,
        ),
      );
    } catch (e) {
      if (isClosed || request != _request) return;
      final err = classifyLoadError(e);
      if (limit > _limit && !err.sessionExpired) {
        emit(
          state.copyWith(
            status: ActivityStatus.loaded,
            errorMessage: err.message,
          ),
        );
        return;
      }
      emit(
        state.copyWith(
          status: ActivityStatus.error,
          errorMessage: err.message,
          sessionExpired: err.sessionExpired,
        ),
      );
    }
  }

  void setFilter(String filter) => emit(state.copyWith(filter: filter));

  void setQuery(String query) => emit(state.copyWith(query: query));
}
