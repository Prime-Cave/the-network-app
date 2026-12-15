import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';

/// A report kept by the mock, shaped like the server's row.
class MockReport {
  MockReport({
    required this.id,
    required this.targetType,
    required this.targetId,
    required this.reason,
    required this.createdAt,
    this.reporterId,
    this.ownerId,
    this.aimedAt,
    this.details,
  }) : priority = _priority(reason);

  final String id;
  final String? reporterId;
  final String targetType;
  final String targetId;
  final String? ownerId;
  final QueueReason reason;
  final String? aimedAt;
  final String? details;
  final int priority;
  final DateTime createdAt;
  ReportState state = ReportState.open;
  DateTime? reviewedAt;

  static int _priority(QueueReason reason) => switch (reason) {
    QueueReason.bullying ||
    QueueReason.threats ||
    QueueReason.selfHarm ||
    QueueReason.heldPost => 0,
    QueueReason.hate || QueueReason.sexual => 1,
    _ => 2,
  };
}

class MockActionRecord {
  MockActionRecord({
    required this.reportId,
    required this.moderatorId,
    required this.action,
    required this.createdAt,
    this.targetUserId,
    this.durationDays,
    this.note = '',
  });

  final String reportId;
  final String moderatorId;
  final String? targetUserId;
  final ModeratorAction action;
  final int? durationDays;
  final String note;
  final DateTime createdAt;
}

class MockFeedbackRecord {
  MockFeedbackRecord({
    required this.id,
    required this.userId,
    required this.type,
    required this.text,
    required this.createdAt,
    this.context = const {},
    this.hasScreenshot = false,
  });

  final String id;
  final String userId;
  final FeedbackType type;
  final String text;
  final Map<String, String> context;
  final bool hasScreenshot;
  final DateTime createdAt;
  FeedbackStatus status = FeedbackStatus.sent;
  List<String> tags = const [];
}

/// Reports, moderation, feedback and nudges for the mock backend (spec F4,
/// F13, F14).
class MockSafetyStore {
  MockSafetyStore(this._backend);

  final MockBackend _backend;

  /// A short stand-in for the server's list, already normalised.
  static const WordList wordList = WordList(
    version: 'mock-1',
    words: {'stupid', 'idiot', 'loser', 'moron', 'mjinga', 'debile'},
    phrases: [
      'kil yourself',
      'nobody likes you',
      'you are trash',
      'youre trash',
      'you are ugly',
      'youre ugly',
    ],
  );

  final List<MockReport> reports = [];
  final List<MockActionRecord> actions = [];

  /// Unexpired strikes, by user.
  final Map<String, List<DateTime>> strikes = {};
  final List<MockFeedbackRecord> feedback = [];
  final List<(NudgeOutcome, NudgeSource)> nudges = [];

  /// Whose posts each student hid without blocking ("Hide their posts").
  final Map<String, Set<String>> muted = {};

  int _reports = 0;
  int _feedback = 0;

  bool isMuted(String me, String authorId) =>
      muted[me]?.contains(authorId) ?? false;

  String nextReportId() => 'r_${++_reports}';

  String nextFeedbackId() => 'f_${++_feedback}';

  /// A couple of open reports so the queue has something to show.
  void seed() {
    final now = _backend.clock();
    reports
      ..add(
        MockReport(
          id: nextReportId(),
          reporterId: 'u_maria',
          targetType: 'post',
          targetId: 'p_5',
          ownerId: 'u_kennys',
          reason: QueueReason.spam,
          createdAt: now.subtract(const Duration(days: 2)),
        ),
      )
      ..add(
        MockReport(
          id: nextReportId(),
          reporterId: 'u_amara',
          targetType: 'user',
          targetId: 'u_shola',
          ownerId: 'u_shola',
          reason: QueueReason.bullying,
          aimedAt: 'someone_i_know',
          createdAt: now.subtract(const Duration(hours: 3)),
        ),
      );
  }
}
