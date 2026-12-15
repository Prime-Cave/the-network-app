import 'package:equatable/equatable.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// Where an event is in its life. Worked out from the clock, unless the
/// host cancelled it.
enum EventStatus {
  upcoming('Upcoming'),
  ongoing('Happening now'),
  completed('Ended'),
  cancelled('Cancelled');

  const EventStatus(this.label);

  final String label;

  /// Students can still say they are going.
  bool get isOpen => this == upcoming || this == ongoing;
}

/// A campus event any student can host.
class Event extends Equatable {
  const Event({
    required this.id,
    required this.title,
    required this.description,
    required this.location,
    required this.startTime,
    required this.host,
    required this.status,
    required this.createdAt,
    this.endTime,
    this.capacity,
    this.attendeeCount = 0,
    this.isGoing = false,
    this.isHostedByMe = false,
    this.commentCount = 0,
    this.attendeesPreview = const [],
  });

  final String id;
  final String title;
  final String description;
  final String location;
  final DateTime startTime;
  final DateTime? endTime;
  final UserSummary host;
  final EventStatus status;
  final DateTime createdAt;

  /// The most people who can go. Null means no limit.
  final int? capacity;
  final int attendeeCount;

  /// The signed-in user said they are going.
  final bool isGoing;
  final bool isHostedByMe;
  final int commentCount;

  /// A few of the people going, for a row of faces.
  final List<UserSummary> attendeesPreview;

  bool get isFull {
    final capacity = this.capacity;
    return capacity != null && attendeeCount >= capacity;
  }

  /// Seats left, or null when there is no limit.
  int? get spotsLeft {
    final capacity = this.capacity;
    if (capacity == null) {
      return null;
    }
    final left = capacity - attendeeCount;
    return left < 0 ? 0 : left;
  }

  /// The signed-in user can say they are going now.
  bool get canRsvp => status.isOpen && !isHostedByMe && !isGoing && !isFull;

  Event copyWith({
    bool? isGoing,
    int? attendeeCount,
    EventStatus? status,
    int? commentCount,
  }) {
    return Event(
      id: id,
      title: title,
      description: description,
      location: location,
      startTime: startTime,
      endTime: endTime,
      host: host,
      status: status ?? this.status,
      createdAt: createdAt,
      capacity: capacity,
      attendeeCount: attendeeCount ?? this.attendeeCount,
      isGoing: isGoing ?? this.isGoing,
      isHostedByMe: isHostedByMe,
      commentCount: commentCount ?? this.commentCount,
      attendeesPreview: attendeesPreview,
    );
  }

  @override
  List<Object?> get props => [
    id,
    title,
    description,
    location,
    startTime,
    endTime,
    host,
    status,
    createdAt,
    capacity,
    attendeeCount,
    isGoing,
    isHostedByMe,
    commentCount,
    attendeesPreview,
  ];
}

/// One comment on an event.
class EventComment extends Equatable {
  const EventComment({
    required this.id,
    required this.eventId,
    required this.author,
    required this.content,
    required this.createdAt,
    required this.isMine,
    this.isPending = false,
  });

  final String id;
  final String eventId;
  final UserSummary author;
  final String content;
  final DateTime createdAt;
  final bool isMine;

  /// Shown straight away while it is still on its way to the server.
  final bool isPending;

  @override
  List<Object?> get props => [
    id,
    eventId,
    author,
    content,
    createdAt,
    isMine,
    isPending,
  ];
}

/// The fields of the "Host an event" form, for reporting errors against.
enum EventField { title, description, location, start, end, capacity }

/// What a student has typed into the "Host an event" form.
class EventDraft extends Equatable {
  const EventDraft({
    this.title = '',
    this.description = '',
    this.location = '',
    this.startTime,
    this.endTime,
    this.capacity = '',
  });

  final String title;
  final String description;
  final String location;
  final DateTime? startTime;
  final DateTime? endTime;

  /// As typed. Empty means no limit.
  final String capacity;

  /// What is wrong with each field. Empty when the draft can be saved.
  Map<EventField, String> errors({required DateTime now}) {
    final errors = <EventField, String>{};
    final title = this.title.trim();
    if (title.isEmpty) {
      errors[EventField.title] = 'Give the event a title.';
    } else if (title.length > AppConfig.eventTitleMaxLength) {
      errors[EventField.title] =
          'Keep the title to ${AppConfig.eventTitleMaxLength} characters.';
    }
    final description = this.description.trim();
    if (description.isEmpty) {
      errors[EventField.description] = 'Say what will happen.';
    } else if (description.length > AppConfig.eventDescriptionMaxLength) {
      errors[EventField.description] =
          'Keep the description to '
          '${AppConfig.eventDescriptionMaxLength} characters.';
    }
    final location = this.location.trim();
    if (location.isEmpty) {
      errors[EventField.location] = 'Say where it is.';
    } else if (location.length > AppConfig.eventLocationMaxLength) {
      errors[EventField.location] =
          'Keep the place to ${AppConfig.eventLocationMaxLength} characters.';
    }
    final start = startTime;
    if (start == null) {
      errors[EventField.start] = 'Choose when it starts.';
    } else if (!start.isAfter(now)) {
      errors[EventField.start] = 'Choose a start time in the future.';
    }
    final end = endTime;
    if (end != null && start != null && !end.isAfter(start)) {
      errors[EventField.end] = 'The end must be after the start.';
    }
    final capacity = this.capacity.trim();
    if (capacity.isNotEmpty) {
      final parsed = int.tryParse(capacity);
      if (parsed == null || parsed < 1 || parsed > AppConfig.eventMaxCapacity) {
        errors[EventField.capacity] =
            'Enter a number from 1 to ${AppConfig.eventMaxCapacity}, or '
            'leave it empty for no limit.';
      }
    }
    return errors;
  }

  int? get capacityValue => int.tryParse(capacity.trim());

  EventDraft copyWith({
    String? title,
    String? description,
    String? location,
    DateTime? startTime,
    DateTime? Function()? endTime,
    String? capacity,
  }) {
    return EventDraft(
      title: title ?? this.title,
      description: description ?? this.description,
      location: location ?? this.location,
      startTime: startTime ?? this.startTime,
      endTime: endTime != null ? endTime() : this.endTime,
      capacity: capacity ?? this.capacity,
    );
  }

  @override
  List<Object?> get props => [
    title,
    description,
    location,
    startTime,
    endTime,
    capacity,
  ];
}

/// Checks a comment before it is posted. Null when it can be posted.
String? commentError(String content) {
  final trimmed = content.trim();
  if (trimmed.isEmpty) {
    return 'Write a comment first.';
  }
  if (trimmed.length > AppConfig.eventCommentMaxLength) {
    return 'Comments can be up to ${AppConfig.eventCommentMaxLength} '
        'characters.';
  }
  return null;
}
