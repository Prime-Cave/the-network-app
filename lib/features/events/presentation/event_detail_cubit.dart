import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/events/domain/event.dart';
import 'package:the_network_app/features/events/domain/event_repository.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

enum EventDetailStatus { loading, loaded, failure }

class EventDetailState extends Equatable {
  const EventDetailState({
    this.status = EventDetailStatus.loading,
    this.event,
    this.comments = const [],
    this.failure,
    this.actionFailure,
    this.isCancelling = false,
  });

  final EventDetailStatus status;
  final Event? event;

  /// Oldest first.
  final List<EventComment> comments;

  /// Why the page could not load, or why a refresh failed.
  final Failure? failure;

  /// Why the latest action (going, commenting, cancelling) failed. Shown
  /// once.
  final Failure? actionFailure;

  /// The host's cancellation is on its way.
  final bool isCancelling;

  EventDetailState copyWith({
    EventDetailStatus? status,
    Event? event,
    List<EventComment>? comments,
    Failure? Function()? failure,
    Failure? Function()? actionFailure,
    bool? isCancelling,
  }) {
    return EventDetailState(
      status: status ?? this.status,
      event: event ?? this.event,
      comments: comments ?? this.comments,
      failure: failure != null ? failure() : this.failure,
      actionFailure: actionFailure != null
          ? actionFailure()
          : this.actionFailure,
      isCancelling: isCancelling ?? this.isCancelling,
    );
  }

  @override
  List<Object?> get props => [
    status,
    event,
    comments,
    failure,
    actionFailure,
    isCancelling,
  ];
}

/// One event's page: going or not, the host's cancel, and the comments.
class EventDetailCubit extends Cubit<EventDetailState> {
  EventDetailCubit({
    required EventRepository repository,
    required this.eventId,
    required UserSummary me,
    DateTime Function()? clock,
  }) : _repository = repository,
       _me = me,
       _clock = clock ?? DateTime.now,
       super(const EventDetailState()) {
    _updates = _repository.eventUpdates
        .where((event) => event.id == eventId)
        .listen(_onEventChanged);
  }

  final EventRepository _repository;
  final String eventId;
  final UserSummary _me;
  final DateTime Function() _clock;
  late final StreamSubscription<Event> _updates;
  int _pendingComments = 0;

  /// Loads the event and its comments. A failed refresh keeps the page that
  /// is showing.
  Future<void> load() async {
    final shown = state.event;
    if (shown == null) {
      emit(const EventDetailState());
    }
    try {
      final event = await _repository.getEvent(eventId);
      final comments = await _repository.getComments(eventId);
      if (isClosed) {
        return;
      }
      emit(
        EventDetailState(
          status: EventDetailStatus.loaded,
          event: event,
          comments: comments,
        ),
      );
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          status: shown == null
              ? EventDetailStatus.failure
              : EventDetailStatus.loaded,
          failure: () => asFailure(error),
        ),
      );
    }
  }

  /// Says the student is going, or takes their place back, straight away on
  /// screen. Undone if the server says no.
  Future<void> toggleGoing() async {
    final event = state.event;
    if (event == null || event.isHostedByMe) {
      return;
    }
    final going = !event.isGoing;
    if (going && !event.canRsvp) {
      return;
    }
    emit(
      state.copyWith(
        event: event.copyWith(
          isGoing: going,
          attendeeCount: event.attendeeCount + (going ? 1 : -1),
        ),
        actionFailure: () => null,
      ),
    );
    try {
      final updated = going
          ? await _repository.rsvp(eventId)
          : await _repository.cancelRsvp(eventId);
      if (!isClosed) {
        emit(state.copyWith(event: updated));
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(event: event, actionFailure: () => asFailure(error)),
        );
      }
    }
  }

  /// The host calls the event off for everyone.
  Future<void> cancelEvent() async {
    final event = state.event;
    if (event == null || !event.isHostedByMe || state.isCancelling) {
      return;
    }
    emit(state.copyWith(isCancelling: true, actionFailure: () => null));
    try {
      final updated = await _repository.cancelEvent(eventId);
      if (!isClosed) {
        emit(state.copyWith(event: updated, isCancelling: false));
      }
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            isCancelling: false,
            actionFailure: () => asFailure(error),
          ),
        );
      }
    }
  }

  /// Adds a comment straight away and sends it. Returns whether it was
  /// posted; when it was not, the comment is taken off, the reason is in
  /// [EventDetailState.actionFailure], and the box keeps what was written.
  Future<bool> addComment(String content) async {
    final event = state.event;
    if (event == null) {
      return false;
    }
    final problem = commentError(content);
    if (problem != null) {
      emit(state.copyWith(actionFailure: () => ValidationFailure(problem)));
      return false;
    }
    _pendingComments += 1;
    final pending = EventComment(
      id: 'pending_$_pendingComments',
      eventId: eventId,
      author: _me,
      content: content.trim(),
      createdAt: _clock(),
      isMine: true,
      isPending: true,
    );
    emit(
      state.copyWith(
        comments: [...state.comments, pending],
        actionFailure: () => null,
      ),
    );
    try {
      final saved = await _repository.addComment(eventId, content);
      if (isClosed) {
        return true;
      }
      // The event's comment count arrives through [_onEventChanged].
      emit(
        state.copyWith(
          comments: [
            for (final comment in state.comments)
              if (comment.id == pending.id) saved else comment,
          ],
        ),
      );
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(
          state.copyWith(
            comments: [
              for (final comment in state.comments)
                if (comment.id != pending.id) comment,
            ],
            actionFailure: () => asFailure(error),
          ),
        );
      }
      return false;
    }
  }

  void _onEventChanged(Event event) {
    if (state.status == EventDetailStatus.loaded) {
      emit(state.copyWith(event: event));
    }
  }

  @override
  Future<void> close() {
    unawaited(_updates.cancel());
    return super.close();
  }
}
