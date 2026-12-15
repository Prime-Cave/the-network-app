import 'package:equatable/equatable.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// Why a report exists, as moderators see it: the student's reasons plus
/// posts held by the pre-post check.
enum QueueReason {
  bullying('bullying', 'Bullying or harassment'),
  hate('hate', 'Hate speech'),
  threats('threats', 'Threats or violence'),
  sexual('sexual', 'Nudity or sexual content'),
  selfHarm('self_harm', 'Self-harm or suicide'),
  spam('spam', 'Scam or spam'),
  other('other', 'Something else'),
  heldPost('held_post', 'Held by the pre-post check');

  const QueueReason(this.apiName, this.label);

  final String apiName;
  final String label;

  static QueueReason fromApi(String? name) =>
      values.where((r) => r.apiName == name).firstOrNull ?? other;
}

enum ReportState {
  open('open', 'Open'),
  inReview('in_review', 'In review'),
  actioned('actioned', 'Actioned'),
  dismissed('dismissed', 'Dismissed');

  const ReportState(this.apiName, this.label);

  final String apiName;
  final String label;

  bool get isOpen => this == open || this == inReview;

  static ReportState fromApi(String? name) =>
      values.where((s) => s.apiName == name).firstOrNull ?? open;
}

/// What a moderator can do (spec F13.3).
enum ModeratorAction {
  approve('approve', 'Approve and publish'),
  removeContent('remove_content', 'Remove content'),
  warn('warn', 'Warn'),
  restrict('restrict', 'Restrict'),
  suspend('suspend', 'Suspend'),
  escalate('escalate', 'Escalate to Student Support'),
  dismiss('dismiss', 'Dismiss');

  const ModeratorAction(this.apiName, this.label);

  final String apiName;
  final String label;

  bool get needsDuration => this == restrict || this == suspend;

  static ModeratorAction fromApi(String? name) =>
      values.where((a) => a.apiName == name).firstOrNull ?? dismiss;
}

/// The actions that make sense for [report].
List<ModeratorAction> actionsFor(QueuedReport report) {
  if (report.reason == QueueReason.heldPost) {
    return const [ModeratorAction.approve, ModeratorAction.removeContent];
  }
  final removable = const {
    'post',
    'comment',
    'message',
    'compass_output',
  }.contains(report.targetType);
  final hasOwner = report.owner != null;
  return [
    if (removable) ModeratorAction.removeContent,
    if (hasOwner) ...[
      ModeratorAction.warn,
      ModeratorAction.restrict,
      ModeratorAction.suspend,
    ],
    ModeratorAction.escalate,
    ModeratorAction.dismiss,
  ];
}

/// One row in the moderation queue.
class QueuedReport extends Equatable {
  const QueuedReport({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.priority,
    required this.state,
    required this.createdAt,
    this.aimedAt,
    this.details,
    this.targetReportCount = 1,
    this.preview,
    this.owner,
    this.ownerStatus,
  });

  final String id;

  /// post, user, message, group or compass_output.
  final String targetType;
  final String targetId;
  final QueueReason reason;

  /// 0 is checked first.
  final int priority;
  final ReportState state;
  final DateTime createdAt;
  final String? aimedAt;
  final String? details;

  /// Open reports on the same thing.
  final int targetReportCount;

  /// The reported words, or a group's name; null for an account.
  final String? preview;
  final UserSummary? owner;

  /// active, restricted or suspended.
  final String? ownerStatus;

  @override
  List<Object?> get props => [
    id,
    targetType,
    targetId,
    reason,
    priority,
    state,
    createdAt,
    aimedAt,
    details,
    targetReportCount,
    preview,
    owner,
    ownerStatus,
  ];
}

class PastAction extends Equatable {
  const PastAction({
    required this.action,
    required this.createdAt,
    this.durationDays,
    this.note = '',
  });

  final ModeratorAction action;
  final DateTime createdAt;
  final int? durationDays;
  final String note;

  @override
  List<Object?> get props => [action, createdAt, durationDays, note];
}

/// A report opened for review.
class ReportDetail extends Equatable {
  const ReportDetail({
    required this.report,
    this.related = const [],
    this.ownerActiveStrikes = 0,
    this.ownerHistory = const [],
  });

  final QueuedReport report;

  /// Other reports on the same thing.
  final List<QueuedReport> related;
  final int ownerActiveStrikes;
  final List<PastAction> ownerHistory;

  @override
  List<Object?> get props => [
    report,
    related,
    ownerActiveStrikes,
    ownerHistory,
  ];
}

class QueuePage extends Equatable {
  const QueuePage({required this.items, this.nextPage});

  final List<QueuedReport> items;
  final int? nextPage;

  @override
  List<Object?> get props => [items, nextPage];
}

/// What acting on a report did.
class ActionResult extends Equatable {
  const ActionResult({required this.resolved, required this.consequence});

  /// How many open reports it closed.
  final int resolved;

  /// none, warn, restrict or suspend: what the strike policy added.
  final String consequence;

  @override
  List<Object?> get props => [resolved, consequence];
}

/// Time to first review for one priority (spec F13.3 dashboard).
class PriorityStats extends Equatable {
  const PriorityStats({
    required this.priority,
    required this.targetMinutes,
    required this.received,
    required this.reviewed,
    required this.withinTarget,
    required this.open,
    this.medianMinutes,
    this.p90Minutes,
    this.oldestOpenMinutes,
  });

  final int priority;
  final int targetMinutes;
  final int received;
  final int reviewed;
  final int withinTarget;
  final int open;
  final int? medianMinutes;
  final int? p90Minutes;
  final int? oldestOpenMinutes;

  @override
  List<Object?> get props => [
    priority,
    targetMinutes,
    received,
    reviewed,
    withinTarget,
    open,
    medianMinutes,
    p90Minutes,
    oldestOpenMinutes,
  ];
}

/// A feedback item in the team's inbox.
class AdminFeedback extends Equatable {
  const AdminFeedback({
    required this.item,
    this.context = const {},
    this.assignee,
    this.tags = const [],
    this.from,
    this.hasScreenshot = false,
  });

  final FeedbackItem item;
  final Map<String, String> context;
  final String? assignee;
  final List<String> tags;
  final UserSummary? from;
  final bool hasScreenshot;

  @override
  List<Object?> get props => [
    item,
    context,
    assignee,
    tags,
    from,
    hasScreenshot,
  ];
}

class FeedbackInbox extends Equatable {
  const FeedbackInbox({
    required this.items,
    this.countsByType = const {},
    this.nextPage,
  });

  final List<AdminFeedback> items;

  /// Every type, Report included, even when its items are hidden.
  final Map<FeedbackType, int> countsByType;
  final int? nextPage;

  @override
  List<Object?> get props => [items, countsByType, nextPage];
}

/// "12 min", "3 h", "2 d".
String formatMinutes(int? minutes) {
  if (minutes == null) return '–';
  if (minutes < 60) return '$minutes min';
  if (minutes < 48 * 60) return '${(minutes / 60).round()} h';
  return '${(minutes / 1440).round()} d';
}
