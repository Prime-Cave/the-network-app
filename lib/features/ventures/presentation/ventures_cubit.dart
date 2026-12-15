import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/ventures/domain/venture.dart';
import 'package:the_network_app/features/ventures/domain/venture_repository.dart';

enum VenturesStatus { loading, loaded, failure }

class VenturesState extends Equatable {
  const VenturesState({
    this.status = VenturesStatus.loading,
    this.ventures = const [],
    this.type,
    this.query = '',
    this.failure,
    this.refreshFailure,
  });

  final VenturesStatus status;
  final List<Venture> ventures;

  /// Only ventures of this kind are listed. Null lists every kind.
  final VentureType? type;

  /// The search text, as typed.
  final String query;

  /// Why the list could not be loaded at all.
  final Failure? failure;

  /// Why the latest refresh failed while a list was already showing. The
  /// list stays on screen and the screen shows this once.
  final Failure? refreshFailure;

  bool get isFiltered => type != null || query.trim().isNotEmpty;

  VenturesState copyWith({
    VenturesStatus? status,
    List<Venture>? ventures,
    VentureType? Function()? type,
    String? query,
    Failure? Function()? failure,
    Failure? Function()? refreshFailure,
  }) {
    return VenturesState(
      status: status ?? this.status,
      ventures: ventures ?? this.ventures,
      type: type != null ? type() : this.type,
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
    ventures,
    type,
    query,
    failure,
    refreshFailure,
  ];
}

/// The Ventures directory: every student venture, NGO and business, newest
/// first, narrowed by kind and by search text.
class VenturesCubit extends Cubit<VenturesState> {
  VenturesCubit(this._repository, {Duration debounce = AppConfig.inputDebounce})
    : _debounce = debounce,
      super(const VenturesState()) {
    _updates = _repository.ventureUpdates.listen(_onVentureCreated);
  }

  final VentureRepository _repository;
  final Duration _debounce;
  late final StreamSubscription<Venture> _updates;
  Timer? _debounceTimer;

  /// Incremented on every request so an answer to an older question (a
  /// previous filter or search) is ignored.
  int _generation = 0;

  /// Loads the list for the current filter and search. While a list is
  /// showing, a failure keeps it and reports [VenturesState.refreshFailure].
  Future<void> load() async {
    _debounceTimer?.cancel();
    final generation = ++_generation;
    final type = state.type;
    final query = state.query;
    if (state.status != VenturesStatus.loaded) {
      emit(
        state.copyWith(
          status: VenturesStatus.loading,
          failure: () => null,
          refreshFailure: () => null,
        ),
      );
    }
    try {
      final ventures = await _repository.getVentures(type: type, query: query);
      if (isClosed || generation != _generation) {
        return;
      }
      emit(
        state.copyWith(
          status: VenturesStatus.loaded,
          ventures: ventures,
          failure: () => null,
          refreshFailure: () => null,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _generation) {
        return;
      }
      if (state.status == VenturesStatus.loaded) {
        emit(state.copyWith(refreshFailure: () => asFailure(error)));
      } else {
        emit(
          state.copyWith(
            status: VenturesStatus.failure,
            failure: () => asFailure(error),
          ),
        );
      }
    }
  }

  /// Shows only ventures of [type], or every kind when null.
  Future<void> typeChanged(VentureType? type) {
    if (type == state.type) {
      return Future.value();
    }
    // A different question: the old answers no longer apply.
    emit(
      state.copyWith(
        type: () => type,
        status: VenturesStatus.loading,
        ventures: const [],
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
        status: VenturesStatus.loading,
        ventures: const [],
      ),
    );
    _debounceTimer = Timer(_debounce, () => unawaited(load()));
  }

  void _onVentureCreated(Venture venture) {
    if (state.status != VenturesStatus.loaded ||
        !_matches(venture) ||
        state.ventures.any((shown) => shown.id == venture.id)) {
      return;
    }
    emit(state.copyWith(ventures: [venture, ...state.ventures]));
  }

  bool _matches(Venture venture) {
    final type = state.type;
    if (type != null && venture.type != type) {
      return false;
    }
    final needle = state.query.trim().toLowerCase();
    if (needle.isEmpty) {
      return true;
    }
    return [
      venture.name,
      venture.category,
      venture.owner.username,
      venture.owner.displayName,
    ].any((field) => field.toLowerCase().contains(needle));
  }

  @override
  Future<void> close() {
    _debounceTimer?.cancel();
    unawaited(_updates.cancel());
    return super.close();
  }
}
