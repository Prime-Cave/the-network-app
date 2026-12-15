import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_event_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/events/domain/event.dart';
import 'package:the_network_app/features/events/domain/event_repository.dart';

/// In-memory [EventRepository].
class MockEventRepository implements EventRepository {
  MockEventRepository(this._backend);

  final MockBackend _backend;

  MockEventStore get _store => _backend.events;

  @override
  Stream<Event> get eventUpdates {
    return _store.changes.expand((eventId) {
      final viewerId = _backend.currentUserId;
      if (viewerId == null) {
        return const <Event>[];
      }
      try {
        return [_store.eventFor(_store.require(eventId), viewerId: viewerId)];
      } on Failure {
        return const <Event>[];
      }
    });
  }

  @override
  Future<List<Event>> getEvents({
    EventScope scope = EventScope.upcoming,
  }) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final matches = <Event>[];
    for (final record in _store.events) {
      final status = _store.statusOf(record);
      final include = switch (scope) {
        EventScope.upcoming => status.isOpen,
        EventScope.going => status.isOpen && record.attendeeIds.contains(me.id),
        EventScope.hosting => status.isOpen && record.hostId == me.id,
        EventScope.past => !status.isOpen,
      };
      if (include) {
        matches.add(_store.eventFor(record, viewerId: me.id));
      }
    }
    if (scope == EventScope.past) {
      matches.sort((a, b) => b.startTime.compareTo(a.startTime));
    } else {
      matches.sort((a, b) => a.startTime.compareTo(b.startTime));
    }
    return matches;
  }

  @override
  Future<Event> getEvent(String eventId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    return _store.eventFor(_store.require(eventId), viewerId: me.id);
  }

  @override
  Future<Event> createEvent(EventDraft draft) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final errors = draft.errors(now: _backend.clock());
    if (errors.isNotEmpty) {
      throw ValidationFailure(errors.values.first);
    }
    final record = _store.add(me.id, draft);
    return _store.eventFor(record, viewerId: me.id);
  }

  @override
  Future<Event> rsvp(String eventId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _store.require(eventId);
    if (record.attendeeIds.contains(me.id)) {
      return _store.eventFor(record, viewerId: me.id);
    }
    if (record.hostId == me.id) {
      throw const ValidationFailure("You're hosting this event.");
    }
    switch (_store.statusOf(record)) {
      case EventStatus.cancelled:
        throw const ValidationFailure('This event was cancelled.');
      case EventStatus.completed:
        throw const ValidationFailure('This event has ended.');
      case EventStatus.upcoming:
      case EventStatus.ongoing:
        break;
    }
    if (record.isFull) {
      throw const ValidationFailure('Sorry, this event is full.');
    }
    record.attendeeIds.add(me.id);
    _store.notifyChanged(record);
    return _store.eventFor(record, viewerId: me.id);
  }

  @override
  Future<Event> cancelRsvp(String eventId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _store.require(eventId);
    if (record.attendeeIds.remove(me.id)) {
      _store.notifyChanged(record);
    }
    return _store.eventFor(record, viewerId: me.id);
  }

  @override
  Future<Event> cancelEvent(String eventId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _store.require(eventId);
    if (record.hostId != me.id) {
      throw const ValidationFailure('Only the host can cancel this event.');
    }
    if (_store.statusOf(record) == EventStatus.completed) {
      throw const ValidationFailure('This event has already ended.');
    }
    if (!record.cancelled) {
      record.cancelled = true;
      _store.notifyChanged(record);
    }
    return _store.eventFor(record, viewerId: me.id);
  }

  @override
  Future<List<EventComment>> getComments(String eventId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _store.require(eventId);
    return [
      for (final comment in _store.commentsOn(eventId))
        _store.commentFor(comment, viewerId: me.id),
    ];
  }

  @override
  Future<EventComment> addComment(String eventId, String content) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _store.require(eventId);
    final error = commentError(content);
    if (error != null) {
      throw ValidationFailure(error);
    }
    final comment = _store.addComment(
      eventId: eventId,
      authorId: me.id,
      content: content.trim(),
    );
    return _store.commentFor(comment, viewerId: me.id);
  }
}
