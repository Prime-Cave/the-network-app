import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';

/// The moderation queue and the feedback inbox, for moderators and admins
/// (spec F13.3, F14). Students get NotFoundFailure from every method.
///
/// Every method throws a `Failure` subtype on error.
abstract interface class ModerationRepository {
  /// Open reports in queue order, or closed ones newest first.
  Future<QueuePage> queue({bool closed = false, int page = 0});

  /// Opens a report; the first open starts the review clock.
  Future<ReportDetail> detail(String reportId);

  Future<ActionResult> act(
    String reportId,
    ModeratorAction action, {
    int? durationDays,
    String note = '',
  });

  Future<List<PriorityStats>> stats();

  Future<FeedbackInbox> feedback({
    FeedbackType? type,
    FeedbackStatus? status,
    int page = 0,
  });

  Future<AdminFeedback> updateFeedback(
    String id, {
    FeedbackStatus? status,
    List<String>? tags,
  });
}
