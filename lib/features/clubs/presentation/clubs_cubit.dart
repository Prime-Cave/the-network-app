import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';

enum ClubsStatus { loading, loaded, failure }

class ClubsState extends Equatable {
  const ClubsState({
    this.status = ClubsStatus.loading,
    this.clubs = const [],
    this.scope = ClubScope.all,
    this.query = '',
    this.failure,
    this.refreshFailure,
  });

  final ClubsStatus status;
  final List<Club> clubs;
  final ClubScope scope;

  /// The search text, as typed.
  final String query;

  /// Why the list could not be loaded at all.
  final Failure? failure;

  /// Why the latest refresh failed while a list was already showing.
  final Failure? refreshFailure;

  bool get isSearching => query.trim().isNotEmpty;

  ClubsState copyWith({
    ClubsStatus? status,
    List<Club>? clubs,
    ClubScope? scope,
    String? query,
    Failure? Function()? failure,
    Failure? Function()? refreshFailure,
  }) {
    return ClubsState(
      status: status ?? this.status,
      clubs: clubs ?? this.clubs,
      scope: scope ?? this.scope,
      query: query ?? this.query,
      failure: failure != null ? failure() : this.failure,
      refreshFailure: refreshFailure != null
          ? refreshFailure()
          : this.refreshFailure,
    );
  }

  @override
  List<Object?> get props => [
    status,
    clubs,
    scope,
    query,
    failure,
    refreshFailure,
  ];
}

/// The Clubs section: every club, or only the student's own, narrowed by
/// search text. Stays current as clubs are started, joined and left.
class ClubsCubit extends Cubit<ClubsState> {
  ClubsCubit(this._repository, {Duration debounce = AppConfig.inputDebounce})
    : _debounce = debounce,
      super(const ClubsState()) {
    _updates = _repository.clubUpdates.listen(_onClubChanged);
  }

  final ClubRepository _repository;
  final Duration _debounce;
  late final StreamSubscription<Club> _updates;
  Timer? _debounceTimer;

  /// Incremented on every request so an answer to an older question is
  /// ignored.
  int _generation = 0;

  /// Loads the list. While a list is showing, a failure keeps it and
  /// reports [ClubsState.refreshFailure].
  Future<void> load() async {
    _debounceTimer?.cancel();
    final generation = ++_generation;
    final scope = state.scope;
    final query = state.query;
    if (state.status != ClubsStatus.loaded) {
      emit(
        state.copyWith(
          status: ClubsStatus.loading,
          failure: () => null,
          refreshFailure: () => null,
        ),
      );
    }
    try {
      final clubs = await _repository.getClubs(scope: scope, query: query);
      if (isClosed || generation != _generation) {
        return;
      }
      emit(
        state.copyWith(
          status: ClubsStatus.loaded,
          clubs: clubs,
          failure: () => null,
          refreshFailure: () => null,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _generation) {
        return;
      }
      if (state.status == ClubsStatus.loaded) {
        emit(state.copyWith(refreshFailure: () => asFailure(error)));
      } else {
        emit(
          state.copyWith(
            status: ClubsStatus.failure,
            failure: () => asFailure(error),
          ),
        );
      }
    }
  }

  Future<void> scopeChanged(ClubScope scope) {
    if (scope == state.scope) {
      return Future.value();
    }
    emit(
      state.copyWith(
        scope: scope,
        status: ClubsStatus.loading,
        clubs: const [],
      ),
    );
    return load();
  }

  /// Searches after a short pause in typing.
  void queryChanged(String query) {
    if (query == state.query) {
      return;
    }
    _debounceTimer?.cancel();
    _generation++;
    emit(
      state.copyWith(
        query: query,
        status: ClubsStatus.loading,
        clubs: const [],
      ),
    );
    _debounceTimer = Timer(_debounce, () => unawaited(load()));
  }

  void _onClubChanged(Club club) {
    if (state.status != ClubsStatus.loaded) {
      return;
    }
    final shown = state.clubs.any((item) => item.id == club.id);
    final belongs = _matches(club);
    if (shown) {
      emit(
        state.copyWith(
          clubs: [
            for (final item in state.clubs)
              if (item.id != club.id) item else if (belongs) club,
          ],
        ),
      );
    } else if (belongs) {
      final clubs = [...state.clubs, club]
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      emit(state.copyWith(clubs: clubs));
    }
  }

  bool _matches(Club club) {
    if (state.scope == ClubScope.mine && !club.membership.isMember) {
      return false;
    }
    final needle = state.query.trim().toLowerCase();
    return needle.isEmpty ||
        club.name.toLowerCase().contains(needle) ||
        club.category.toLowerCase().contains(needle);
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    unawaited(_updates.cancel());
    return super.close();
  }
}
