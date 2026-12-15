import 'package:equatable/equatable.dart';

/// The kinds of notification (spec F15). The first ten can be turned off one
/// by one in Settings; account notices and moderator alerts can't.
enum NotificationType {
  newFollower('new_follower', 'New followers'),
  introAccepted('intro_accepted', 'Replies to your hi'),
  messageRequest('message_request', 'Message requests'),
  message('message', 'Messages'),
  mention('mention', 'Mentions in groups'),
  like('like', 'Likes on your posts'),
  comment('comment', 'Comments on your posts'),
  postResult('post_result', 'Post review results'),
  reportResolved('report_resolved', 'Report updates'),
  feedbackStatus('feedback_status', 'Feedback updates'),
  eventReminder('event_reminder', 'Event reminders'),
  moderationNotice('moderation_notice', 'Account notices'),
  moderationAlert('moderation_alert', 'Moderation alerts'),
  unknown('unknown', 'Other');

  const NotificationType(this.api, this.settingLabel);

  /// The name the server uses.
  final String api;

  /// The switch's label in Settings.
  final String settingLabel;

  /// Whether a student can turn this type off.
  bool get canTurnOff => index <= eventReminder.index;

  /// The types listed in Settings, in order.
  static List<NotificationType> get switchable =>
      values.where((t) => t.canTurnOff).toList();

  static NotificationType fromApi(Object? value) => values.firstWhere(
    (t) => t.api == value && t != unknown,
    orElse: () => unknown,
  );
}

/// One row in the notifications list. [payload] is what the server sent;
/// the getters read the fields each type uses.
class AppNotification extends Equatable {
  const AppNotification({
    required this.id,
    required this.type,
    required this.createdAt,
    this.payload = const {},
    this.isRead = false,
  });

  final String id;
  final NotificationType type;
  final DateTime createdAt;
  final Map<String, Object?> payload;
  final bool isRead;

  String? _string(String key) {
    final value = payload[key];
    return value is String && value.isNotEmpty ? value : null;
  }

  /// The person who did it, for follows, replies, requests and mentions.
  String? get actorId => _string('userId');
  String? get actorName => _string('firstName');
  String? get conversationId => _string('conversationId');
  String? get postId => _string('postId');
  String? get eventId => _string('eventId');
  String? get groupName => _string('groupName');

  /// A server-written sentence (feedback, report and account notices).
  String? get message => _string('message');
  String? get title => _string('title');
  String? get place => _string('place');
  String? get result => _string('result');
  String? get kind => _string('kind');

  DateTime? get startsAt {
    final raw = _string('startsAt');
    return raw == null ? null : DateTime.tryParse(raw)?.toLocal();
  }

  /// Likes from other people on the post (batched, spec F15).
  int get likeCount {
    final value = payload['count'];
    return value is int ? value : (value is num ? value.toInt() : 1);
  }

  /// First names of the most recent likers, newest first.
  List<String> get likerNames {
    final likers = payload['likers'];
    if (likers is! List) return const [];
    return [
      for (final liker in likers)
        if (liker is Map && liker['firstName'] is String)
          liker['firstName'] as String,
    ];
  }

  /// First names of the most recent commenters, newest first.
  List<String> get commenterNames {
    final people = payload['commenters'];
    if (people is! List) return const [];
    return [
      for (final person in people)
        if (person is Map && person['firstName'] is String)
          person['firstName'] as String,
    ];
  }

  AppNotification copyWith({bool? isRead}) {
    return AppNotification(
      id: id,
      type: type,
      createdAt: createdAt,
      payload: payload,
      isRead: isRead ?? this.isRead,
    );
  }

  @override
  List<Object?> get props => [id, type, createdAt, payload, isRead];
}

/// One page of notifications. [nextCursor] is null on the last page.
class NotificationPage extends Equatable {
  const NotificationPage({required this.items, this.nextCursor});

  final List<AppNotification> items;
  final String? nextCursor;

  @override
  List<Object?> get props => [items, nextCursor];
}

/// Per-type switches and quiet hours (spec F15, F16).
class NotificationPrefs extends Equatable {
  const NotificationPrefs({
    this.off = const {},
    this.quietHoursOn = true,
    this.quietStart = '22:00',
    this.quietEnd = '07:00',
  });

  /// The types turned off. Everything else is on.
  final Set<NotificationType> off;

  /// Pushes arrive silently between [quietStart] and [quietEnd], Kigali.
  final bool quietHoursOn;
  final String quietStart;
  final String quietEnd;

  bool isOn(NotificationType type) => !off.contains(type);

  NotificationPrefs withType(NotificationType type, {required bool on}) {
    final next = {...off};
    on ? next.remove(type) : next.add(type);
    return NotificationPrefs(
      off: next,
      quietHoursOn: quietHoursOn,
      quietStart: quietStart,
      quietEnd: quietEnd,
    );
  }

  NotificationPrefs withQuietHours({required bool on}) => NotificationPrefs(
    off: off,
    quietHoursOn: on,
    quietStart: quietStart,
    quietEnd: quietEnd,
  );

  /// The shape `PATCH /me` takes as `notificationPrefs`.
  Map<String, Object?> toJson() => {
    'types': {
      for (final type in NotificationType.switchable) type.api: isOn(type),
    },
    'quietHours': {'on': quietHoursOn, 'start': quietStart, 'end': quietEnd},
  };

  static NotificationPrefs fromJson(Object? json) {
    if (json is! Map) return const NotificationPrefs();
    final types = json['types'] is Map ? json['types']! as Map : const {};
    final quiet = json['quietHours'] is Map
        ? json['quietHours']! as Map
        : const {};
    return NotificationPrefs(
      off: {
        for (final type in NotificationType.switchable)
          if (types[type.api] == false) type,
      },
      quietHoursOn: quiet['on'] as bool? ?? true,
      quietStart: quiet['start'] as String? ?? '22:00',
      quietEnd: quiet['end'] as String? ?? '07:00',
    );
  }

  @override
  List<Object?> get props => [off, quietHoursOn, quietStart, quietEnd];
}
