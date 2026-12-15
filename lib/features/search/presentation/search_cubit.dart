import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';
import 'package:the_network_app/features/search/domain/search_repository.dart';

enum SearchStatus {
  /// The query is empty, so recent searches are shown.
  idle,
  searching,
  results,
  failure,
}

class SearchState extends Equatable {
  const SearchState({
    this.query = '',
    this.status = SearchStatus.idle,
    this.results = const [],
    this.recents = const [],
    this.failure,
    this.recentsFailure,
  });

  final String query;
  final SearchStatus status;
  final List<UserSummary> results;
  final List<UserSummary> recents;

  /// Why the search failed.
  final Failure? failure;

  /// A failed change to the recent-searches list. Shown once as a snackbar.
  final Failure? recentsFailure;

  SearchState copyWith({
    String? query,
    SearchStatus? status,
    List<UserSummary>? results,
    List<UserSummary>? recents,
    Failure? Function()? failure,
    Failure? Function()? recentsFailure,
  }) {
    return SearchState(
      query: query ?? this.query,
      status: status ?? this.status,
      results: results ?? this.results,
      recents: recents ?? this.recents,
      failure: failure != null ? failure() : this.failure,
      recentsFailure: recentsFailure != null
          ? recentsFailure()
          : this.recentsFailure,
    );
  }

  @override
  List<Object?> get props => [
    query,
    status,
    results,
    recents,
    failure,
    recentsFailure,
  ];
}

/// Searches for students and manages the recent-searches list.
class SearchCubit extends Cubit<SearchState> {
  SearchCubit(this._repository, {Duration debounce = AppConfig.inputDebounce})
    : _debounce = debounce,
      super(const SearchState());

  final SearchRepository _repository;
  final Duration _debounce;

  Timer? _debounceTimer;

  /// Incremented on every keystroke so a slow response for an old query can
  /// be recognised and ignored.
  int _searchToken = 0;

  Future<void> loadRecents() async {
    try {
      final recents = await _repository.getRecentSearches();
      if (isClosed) {
        return;
      }
      emit(state.copyWith(recents: recents));
    } catch (_) {
      // Recent searches are a convenience. If they cannot be loaded the
      // screen simply starts with an empty list.
    }
  }

  void queryChanged(String input) {
    final query = input.trim();
    if (query == state.query && state.status != SearchStatus.failure) {
      return;
    }
    _debounceTimer?.cancel();
    _searchToken += 1;

    if (query.isEmpty) {
      emit(
        state.copyWith(
          query: '',
          status: SearchStatus.idle,
          results: const [],
          failure: () => null,
        ),
      );
      return;
    }

    emit(
      state.copyWith(
        query: query,
        status: SearchStatus.searching,
        failure: () => null,
      ),
    );
    final token = _searchToken;
    _debounceTimer = Timer(_debounce, () {
      unawaited(_search(query, token));
    });
  }

  /// Repeats the current search after it failed.
  void retry() {
    final query = state.query;
    if (query.isEmpty) {
      return;
    }
    _searchToken += 1;
    emit(state.copyWith(status: SearchStatus.searching, failure: () => null));
    unawaited(_search(query, _searchToken));
  }

  Future<void> _search(String query, int token) async {
    bool isStale() => isClosed || token != _searchToken;

    try {
      final results = await _repository.searchUsers(query);
      if (isStale()) {
        return;
      }
      emit(state.copyWith(status: SearchStatus.results, results: results));
    } catch (error) {
      if (isStale()) {
        return;
      }
      emit(
        state.copyWith(
          status: SearchStatus.failure,
          results: const [],
          failure: () => asFailure(error),
        ),
      );
    }
  }

  /// Remembers that the user opened [user] from the results.
  Future<void> userOpened(UserSummary user) {
    final recents = [
      user,
      ...state.recents.where((recent) => recent.id != user.id),
    ].take(AppConfig.maxRecentSearches).toList();
    return _changeRecents(recents, () => _repository.addRecentSearch(user.id));
  }

  Future<void> removeRecent(String userId) {
    final recents = state.recents
        .where((recent) => recent.id != userId)
        .toList();
    return _changeRecents(
      recents,
      () => _repository.removeRecentSearch(userId),
    );
  }

  Future<void> clearRecents() {
    return _changeRecents(const [], _repository.clearRecentSearches);
  }

  /// Shows [recents] immediately, then restores the previous list if the
  /// request fails.
  Future<void> _changeRecents(
    List<UserSummary> recents,
    Future<void> Function() request,
  ) async {
    final before = state.recents;
    emit(state.copyWith(recents: recents, recentsFailure: () => null));
    try {
      await request();
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(recents: before, recentsFailure: () => asFailure(error)),
      );
    }
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    return super.close();
  }
}
