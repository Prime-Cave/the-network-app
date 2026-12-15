import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/events/domain/event.dart';
import 'package:the_network_app/features/events/domain/event_repository.dart';

enum EventsStatus { loading, loaded, failure }

class EventsState extends Equatable {
  const EventsState({
    this.status = EventsStatus.loading,
    this.events = const [],
    this.scope = EventScope.upcoming,
    this.failure,
    this.refreshFailure,
  });

  final EventsStatus status;
  final List<Event> events;
  final EventScope scope;

  /// Why the list could not be loaded at all.
  final Failure? failure;

  /// Why the latest refresh failed while a list was already showing.
  final Failure? refreshFailure;

  EventsState copyWith({
    EventsStatus? status,
    List<Event>? events,
    EventScope? scope,
    Failure? Function()? failure,
    Failure? Function()? refreshFailure,
  }) {
    return EventsState(
      status: status ?? this.status,
      events: events ?? this.events,
      scope: scope ?? this.scope,
      failure: failure != null ? failure() : this.failure,
      refreshFailure: refreshFailure != null
          ? refreshFailure()
          : this.refreshFailure,
    );
  }

  @override
  List<Object?> get props => [status, events, scope, failure, refreshFailure];
}

/// The Events section: upcoming events, the ones the student is going to or
/// hosting, and past ones. Stays current as events are created, cancelled
/// and filled.
class EventsCubit extends Cubit<EventsState> {
  EventsCubit(this._repository) : super(const EventsState()) {
    _updates = _repository.eventUpdates.listen(_onEventChanged);
  }

  final EventRepository _repository;
  late final StreamSubscription<Event> _updates;

  /// Incremented on every request so an answer for an older scope is
  /// ignored.
  int _generation = 0;

  /// Loads the list. While a list is showing, a failure keeps it and
  /// reports [EventsState.refreshFailure].
  Future<void> load() async {
    final generation = ++_generation;
    final scope = state.scope;
    if (state.status != EventsStatus.loaded) {
      emit(
        state.copyWith(
          status: EventsStatus.loading,
          failure: () => null,
          refreshFailure: () => null,
        ),
      );
    }
    try {
      final events = await _repository.getEvents(scope: scope);
      if (isClosed || generation != _generation) {
        return;
      }
      emit(
        state.copyWith(
          status: EventsStatus.loaded,
          events: events,
          failure: () => null,
          refreshFailure: () => null,
        ),
      );
    } catch (error) {
      if (isClosed || generation != _generation) {
        return;
      }
      if (state.status == EventsStatus.loaded) {
        emit(state.copyWith(refreshFailure: () => asFailure(error)));
      } else {
        emit(
          state.copyWith(
            status: EventsStatus.failure,
            failure: () => asFailure(error),
          ),
        );
      }
    }
  }

  Future<void> scopeChanged(EventScope scope) {
    if (scope == state.scope) {
      return Future.value();
    }
    emit(
      state.copyWith(
        scope: scope,
        status: EventsStatus.loading,
        events: const [],
      ),
    );
    return load();
  }

  void _onEventChanged(Event event) {
    if (state.status != EventsStatus.loaded) {
      return;
    }
    final belongs = _belongs(event);
    final others = [
      for (final shown in state.events)
        if (shown.id != event.id) shown,
    ];
    final wasShown = others.length != state.events.length;
    if (!wasShown && !belongs) {
      return;
    }
    final events = [...others, if (belongs) event];
    if (state.scope == EventScope.past) {
      events.sort((a, b) => b.startTime.compareTo(a.startTime));
    } else {
      events.sort((a, b) => a.startTime.compareTo(b.startTime));
    }
    emit(state.copyWith(events: events));
  }

  /// Whether [event] goes in the current list. Mirrors the repository.
  bool _belongs(Event event) {
    final open = event.status.isOpen;
    return switch (state.scope) {
      EventScope.upcoming => open,
      EventScope.going => open && event.isGoing,
      EventScope.hosting => open && event.isHostedByMe,
      EventScope.past => !open,
    };
  }

  @override
  Future<void> close() {
    unawaited(_updates.cancel());
    return super.close();
  }
}
