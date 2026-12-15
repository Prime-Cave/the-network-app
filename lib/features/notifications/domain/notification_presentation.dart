import 'package:equatable/equatable.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';

/// The date sections the notifications list is split into.
enum NotificationBucket {
  today('Today'),
  yesterday('Yesterday'),
  lastSevenDays('Last 7 days'),
  earlier('Earlier');

  const NotificationBucket(this.label);

  final String label;
}

class NotificationSection extends Equatable {
  const NotificationSection({required this.bucket, required this.items});

  final NotificationBucket bucket;
  final List<AppNotification> items;

  @override
  List<Object?> get props => [bucket, items];
}

/// Which section a notification created at [createdAt] belongs in, judged by
/// calendar day rather than elapsed hours.
NotificationBucket bucketFor(DateTime createdAt, {required DateTime now}) {
  // Comparing UTC midnights of the local calendar dates keeps the day count
  // exact across daylight-saving changes.
  final today = DateTime.utc(now.year, now.month, now.day);
  final day = DateTime.utc(createdAt.year, createdAt.month, createdAt.day);
  final daysAgo = today.difference(day).inDays;

  if (daysAgo <= 0) {
    return NotificationBucket.today;
  }
  if (daysAgo == 1) {
    return NotificationBucket.yesterday;
  }
  if (daysAgo <= 7) {
    return NotificationBucket.lastSevenDays;
  }
  return NotificationBucket.earlier;
}

/// Groups [items] into date sections, newest first. Sections with no items are
/// left out.
List<NotificationSection> groupNotifications(
  List<AppNotification> items, {
  required DateTime now,
}) {
  final sorted = [...items]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  final byBucket = <NotificationBucket, List<AppNotification>>{};
  for (final item in sorted) {
    final bucket = bucketFor(item.createdAt, now: now);
    byBucket.putIfAbsent(bucket, () => []).add(item);
  }

  return [
    for (final bucket in NotificationBucket.values)
      if (byBucket[bucket] case final bucketItems?)
        NotificationSection(bucket: bucket, items: bucketItems),
  ];
}

/// The sentence shown for a notification, without the timestamp.
String notificationMessage(AppNotification n) {
  final who = n.actorName ?? 'Someone';
  switch (n.type) {
    case NotificationType.newFollower:
      return '$who followed you.';
    case NotificationType.introAccepted:
      return '$who replied to your hi.';
    case NotificationType.messageRequest:
      return '$who wants to say hi.';
    case NotificationType.message:
      final group = n.groupName;
      return group == null
          ? '$who sent you a message.'
          : '$who sent a message in $group.';
    case NotificationType.mention:
      return '$who mentioned you in ${n.groupName ?? 'a group'}.';
    case NotificationType.like:
      return likeMessage(n.likerNames, n.likeCount);
    case NotificationType.comment:
      return commentMessage(n.commenterNames, n.likeCount);
    case NotificationType.postResult:
      return n.result == 'approved'
          ? 'Your post was approved and is now live.'
          : 'Your post was removed because it broke the community rules.';
    case NotificationType.eventReminder:
      final at = n.startsAt;
      final time = at == null
          ? 'soon'
          : 'at ${at.hour.toString().padLeft(2, '0')}:'
                '${at.minute.toString().padLeft(2, '0')}';
      final place = n.place == null ? '' : ', ${n.place}';
      return '${n.title ?? "An event you're going to"} starts $time$place.';
    case NotificationType.moderationAlert:
      return n.kind == 'sla'
          ? 'A priority report has waited over 4 hours.'
          : 'An urgent item needs a moderator.';
    case NotificationType.reportResolved:
    case NotificationType.feedbackStatus:
    case NotificationType.moderationNotice:
    case NotificationType.unknown:
      return n.message ?? 'You have an update.';
  }
}

/// "Kenny and 4 others liked your post" (spec F15).
String likeMessage(List<String> names, int count) {
  final first = names.isEmpty ? 'Someone' : names.first;
  final others = count - 1;
  if (others <= 0) return '$first liked your post.';
  return '$first and $others ${others == 1 ? 'other' : 'others'} '
      'liked your post.';
}

/// "Zara and 2 others commented on your post". Never the comment's text.
String commentMessage(List<String> names, int count) {
  final first = names.isEmpty ? 'Someone' : names.first;
  final others = count - 1;
  if (others <= 0) return '$first commented on your post.';
  return '$first and $others ${others == 1 ? 'other' : 'others'} '
      'commented on your post.';
}

/// Where tapping a notification goes, or null when it only informs.
String? notificationTarget(AppNotification n, {required bool isModerator}) {
  switch (n.type) {
    case NotificationType.newFollower:
      final id = n.actorId;
      return id == null ? null : Routes.user(id);
    case NotificationType.introAccepted:
    case NotificationType.message:
    case NotificationType.mention:
      final id = n.conversationId;
      return id == null ? null : Routes.conversation(id);
    case NotificationType.messageRequest:
      return Routes.messageRequests;
    case NotificationType.like:
    case NotificationType.comment:
    case NotificationType.postResult:
      return Routes.me;
    case NotificationType.moderationAlert:
      return isModerator ? Routes.moderation : null;
    case NotificationType.eventReminder:
    case NotificationType.reportResolved:
    case NotificationType.feedbackStatus:
    case NotificationType.moderationNotice:
    case NotificationType.unknown:
      return null;
  }
}
