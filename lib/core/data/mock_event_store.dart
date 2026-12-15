import 'dart:async';

import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/events/domain/event.dart';

/// A stored event.
class EventRecord {
  EventRecord({
    required this.id,
    required this.hostId,
    required this.title,
    required this.description,
    required this.location,
    required this.startTime,
    required this.createdAt,
    this.endTime,
    this.capacity,
    this.cancelled = false,
    Set<String>? attendeeIds,
  }) : attendeeIds = attendeeIds ?? <String>{};

  final String id;
  final String hostId;
  final String title;
  final String description;
  final String location;
  final DateTime startTime;
  final DateTime? endTime;
  final DateTime createdAt;
  final int? capacity;
  bool cancelled;

  /// Who said they are going, in the order they said it.
  final Set<String> attendeeIds;

  bool get isFull {
    final capacity = this.capacity;
    return capacity != null && attendeeIds.length >= capacity;
  }
}

/// A stored comment on an event.
class EventCommentRecord {
  EventCommentRecord({
    required this.id,
    required this.eventId,
    required this.authorId,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String eventId;
  final String authorId;
  final String content;
  final DateTime createdAt;
}

/// The events part of the in-memory backend: events, who is going and the
/// comments on each.
class MockEventStore {
  MockEventStore(this._backend);

  final MockBackend _backend;

  final List<EventRecord> events = [];
  final List<EventCommentRecord> comments = [];

  int _createdEvents = 0;
  int _createdComments = 0;

  final StreamController<String> _changes =
      StreamController<String>.broadcast();

  /// The id of every event that was created or changed.
  Stream<String> get changes => _changes.stream;

  EventRecord require(String eventId) {
    for (final record in events) {
      if (record.id == eventId) {
        return record;
      }
    }
    throw const NotFoundFailure('That event no longer exists.');
  }

  /// When the event is over. Without an end time, it is taken to last
  /// [AppConfig.eventDefaultLength].
  DateTime endOf(EventRecord record) {
    return record.endTime ?? record.startTime.add(AppConfig.eventDefaultLength);
  }

  EventStatus statusOf(EventRecord record) {
    if (record.cancelled) {
      return EventStatus.cancelled;
    }
    final now = _backend.clock();
    if (now.isBefore(record.startTime)) {
      return EventStatus.upcoming;
    }
    if (now.isBefore(endOf(record))) {
      return EventStatus.ongoing;
    }
    return EventStatus.completed;
  }

  int commentCount(String eventId) =>
      comments.where((comment) => comment.eventId == eventId).length;

  /// The event in [record] as [viewerId] sees it.
  Event eventFor(EventRecord record, {required String viewerId}) {
    return Event(
      id: record.id,
      title: record.title,
      description: record.description,
      location: record.location,
      startTime: record.startTime,
      endTime: record.endTime,
      host: _backend.requireUser(record.hostId).toSummary(),
      status: statusOf(record),
      createdAt: record.createdAt,
      capacity: record.capacity,
      attendeeCount: record.attendeeIds.length,
      isGoing: record.attendeeIds.contains(viewerId),
      isHostedByMe: record.hostId == viewerId,
      commentCount: commentCount(record.id),
      attendeesPreview: [
        for (final userId in record.attendeeIds.take(3))
          if (_backend.users[userId] case final user?) user.toSummary(),
      ],
    );
  }

  EventComment commentFor(
    EventCommentRecord record, {
    required String viewerId,
  }) {
    return EventComment(
      id: record.id,
      eventId: record.eventId,
      author: _backend.requireUser(record.authorId).toSummary(),
      content: record.content,
      createdAt: record.createdAt,
      isMine: record.authorId == viewerId,
    );
  }

  List<EventCommentRecord> commentsOn(String eventId) {
    return [
      for (final comment in comments)
        if (comment.eventId == eventId) comment,
    ]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  /// Stores an event from an already validated [draft], hosted by [hostId].
  EventRecord add(String hostId, EventDraft draft) {
    _createdEvents += 1;
    final record = EventRecord(
      id: 'e_new_$_createdEvents',
      hostId: hostId,
      title: draft.title.trim(),
      description: draft.description.trim(),
      location: draft.location.trim(),
      startTime: draft.startTime!,
      endTime: draft.endTime,
      capacity: draft.capacityValue,
      createdAt: _backend.clock(),
    );
    events.add(record);
    notifyChanged(record);
    return record;
  }

  EventCommentRecord addComment({
    required String eventId,
    required String authorId,
    required String content,
  }) {
    _createdComments += 1;
    final record = EventCommentRecord(
      id: 'ec_new_$_createdComments',
      eventId: eventId,
      authorId: authorId,
      content: content,
      createdAt: _backend.clock(),
    );
    comments.add(record);
    _changes.add(eventId);
    return record;
  }

  void notifyChanged(EventRecord record) {
    _changes.add(record.id);
  }

  Future<void> dispose() async {
    await _changes.close();
  }

  // ---------------------------------------------------------------------------
  // Seed data
  // ---------------------------------------------------------------------------

  void seed() {
    final now = _backend.clock();
    const me = MockBackend.demoUserId;

    /// [days] from today at [hour]:[minute].
    DateTime at(int days, int hour, [int minute = 0]) {
      final day = DateTime(now.year, now.month, now.day + days);
      return DateTime(day.year, day.month, day.day, hour, minute);
    }

    events.addAll([
      EventRecord(
        id: 'e_study',
        hostId: 'u_kenny',
        title: 'Algorithms study session',
        description:
            'Working through past exam papers together. Bring questions.',
        location: 'Library, group room 2',
        startTime: now.subtract(const Duration(minutes: 30)),
        endTime: now.add(const Duration(hours: 1, minutes: 30)),
        createdAt: now.subtract(const Duration(days: 2)),
        attendeeIds: {'u_shola'},
      ),
      EventRecord(
        id: 'e_jollof',
        hostId: 'u_shola',
        title: 'Jollof night',
        description:
            'Nigerian students are cooking for everyone. Small hall, '
            'small pots, so seats are limited.',
        location: 'Student hub kitchen',
        startTime: at(1, 19),
        endTime: at(1, 22),
        capacity: 2,
        createdAt: now.subtract(const Duration(days: 4)),
        attendeeIds: {'u_kenny', 'u_maria'},
      ),
      EventRecord(
        id: 'e_workshop',
        hostId: 'u_maria',
        title: 'Girls Who Lead workshop',
        description:
            'A hands-on session on public speaking and running a '
            'community project, with three alumni speakers.',
        location: 'Innovation lab',
        startTime: at(2, 10),
        endTime: at(2, 13),
        capacity: 3,
        createdAt: now.subtract(const Duration(days: 6)),
        attendeeIds: {me, 'u_kennys', 'u_shola'},
      ),
      EventRecord(
        id: 'e_hackathon',
        hostId: 'u_kenny',
        title: 'Spring hackathon kickoff',
        description:
            'Form teams, hear the themes and start building. Food and '
            'drinks provided. Hosted with the Coding Club.',
        location: 'Main auditorium',
        startTime: at(3, 9),
        endTime: at(3, 17),
        capacity: 40,
        createdAt: now.subtract(const Duration(days: 5)),
        attendeeIds: {'u_shola', 'u_maria'},
      ),
      EventRecord(
        id: 'e_careers',
        hostId: 'u_kennys',
        title: 'Career fair prep',
        description: 'CV reviews and mock interviews before the career fair.',
        location: 'Room 104',
        startTime: at(4, 14),
        createdAt: now.subtract(const Duration(days: 3)),
        cancelled: true,
        attendeeIds: {me},
      ),
      EventRecord(
        id: 'e_buildlog',
        hostId: me,
        title: 'BuildLog demo day',
        description:
            'A live demo of BuildLog and what the team learned shipping '
            'it. Feedback very welcome.',
        location: 'Design studio',
        startTime: at(5, 16),
        createdAt: now.subtract(const Duration(days: 1)),
        attendeeIds: {'u_kenny'},
      ),
      EventRecord(
        id: 'e_mixer',
        hostId: 'u_shola',
        title: 'Welcome mixer',
        description: 'Meet the new intake. Games, music and snacks.',
        location: 'Courtyard',
        startTime: at(-10, 17),
        endTime: at(-10, 20),
        createdAt: now.subtract(const Duration(days: 20)),
        attendeeIds: {me, 'u_kenny', 'u_maria', 'u_kennys'},
      ),
    ]);

    void comment(
      String eventId,
      String authorId,
      String content,
      Duration ago,
    ) {
      comments.add(
        EventCommentRecord(
          id: 'ec_${comments.length + 1}',
          eventId: eventId,
          authorId: authorId,
          content: content,
          createdAt: now.subtract(ago),
        ),
      );
    }

    comment(
      'e_hackathon',
      'u_shola',
      'Looking for a designer for my team. Anyone?',
      const Duration(days: 1, hours: 4),
    );
    comment(
      'e_hackathon',
      'u_maria',
      'Is there a theme around education? Asking for Girls Who Lead.',
      const Duration(hours: 20),
    );
    comment(
      'e_workshop',
      'u_kennys',
      'Can we bring a friend from another campus?',
      const Duration(hours: 9),
    );
    comment(
      'e_careers',
      'u_kennys',
      'Sorry everyone, the room fell through. Will repost soon.',
      const Duration(hours: 3),
    );
  }
}
