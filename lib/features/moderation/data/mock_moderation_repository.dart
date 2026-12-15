import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_safety_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/feedback/data/mock_feedback_repository.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/moderation/domain/moderation_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

/// In-memory [ModerationRepository], following the server's rules: queue
/// order, the strike policy, and Report feedback for moderators only.
class MockModerationRepository implements ModerationRepository {
  MockModerationRepository(this._backend);

  final MockBackend _backend;

  static const int _pageSize = 50;

  MockSafetyStore get _store => _backend.safety;

  UserProfile _requireModerator() {
    final me = _backend.requireCurrentUser();
    if (!me.isModerator) throw const NotFoundFailure();
    return me;
  }

  @override
  Future<QueuePage> queue({bool closed = false, int page = 0}) async {
    await _backend.simulateCall();
    _requireModerator();
    final rows = _store.reports.where((r) => r.state.isOpen != closed).toList();
    final counts = <String, int>{};
    for (final r in rows) {
      final key = '${r.targetType}:${r.targetId}';
      counts[key] = (counts[key] ?? 0) + 1;
    }
    int count(MockReport r) => counts['${r.targetType}:${r.targetId}'] ?? 1;
    if (closed) {
      rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    } else {
      rows.sort((a, b) {
        final byPriority = a.priority.compareTo(b.priority);
        if (byPriority != 0) return byPriority;
        final byCount = count(b).compareTo(count(a));
        if (byCount != 0) return byCount;
        return a.createdAt.compareTo(b.createdAt);
      });
    }
    final start = page * _pageSize;
    final slice = rows.skip(start).take(_pageSize);
    return QueuePage(
      items: [for (final r in slice) _view(r, closed ? 1 : count(r))],
      nextPage: rows.length > start + _pageSize ? page + 1 : null,
    );
  }

  QueuedReport _view(MockReport r, int count) {
    String? preview;
    if (r.targetType == 'post') {
      preview = _backend.posts
          .where((p) => p.id == r.targetId)
          .firstOrNull
          ?.text;
    } else if (r.targetType == 'comment') {
      preview = _backend.comments
          .where((c) => c.id == r.targetId)
          .firstOrNull
          ?.text;
    } else if (r.targetType == 'message') {
      preview = _backend.chat.messages
          .where((m) => m.id == r.targetId)
          .firstOrNull
          ?.text;
    }
    final owner = r.ownerId == null ? null : _backend.users[r.ownerId];
    return QueuedReport(
      id: r.id,
      targetType: r.targetType,
      targetId: r.targetId,
      reason: r.reason,
      priority: r.priority,
      state: r.state,
      createdAt: r.createdAt,
      aimedAt: r.aimedAt,
      details: r.details,
      targetReportCount: count,
      preview: preview,
      owner: owner?.toSummary(),
      ownerStatus: owner == null ? null : 'active',
    );
  }

  MockReport _require(String id) {
    final report = _store.reports.where((r) => r.id == id).firstOrNull;
    if (report == null) throw const NotFoundFailure();
    return report;
  }

  @override
  Future<ReportDetail> detail(String reportId) async {
    await _backend.simulateCall();
    final me = _requireModerator();
    final report = _require(reportId);
    if (report.ownerId == me.id) {
      throw const ValidationFailure(
        'Someone else needs to review reports about you.',
      );
    }
    if (report.state == ReportState.open) {
      report
        ..state = ReportState.inReview
        ..reviewedAt = _backend.clock();
    }
    final related = _store.reports.where(
      (r) =>
          r.id != report.id &&
          r.targetType == report.targetType &&
          r.targetId == report.targetId,
    );
    final now = _backend.clock();
    return ReportDetail(
      report: _view(report, related.where((r) => r.state.isOpen).length + 1),
      related: [for (final r in related) _view(r, 1)],
      ownerActiveStrikes: report.ownerId == null
          ? 0
          : (_store.strikes[report.ownerId] ?? const [])
                .where((at) => now.difference(at).inDays < 90)
                .length,
      ownerHistory: [
        for (final a in _store.actions.reversed)
          if (a.targetUserId != null && a.targetUserId == report.ownerId)
            PastAction(
              action: a.action,
              createdAt: a.createdAt,
              durationDays: a.durationDays,
              note: a.note,
            ),
      ],
    );
  }

  @override
  Future<ActionResult> act(
    String reportId,
    ModeratorAction action, {
    int? durationDays,
    String note = '',
  }) async {
    await _backend.simulateCall();
    final me = _requireModerator();
    final report = _require(reportId);
    if (!report.state.isOpen) {
      throw const ValidationFailure('That report was already handled.');
    }
    if (report.ownerId == me.id) {
      throw const ValidationFailure(
        'Someone else needs to review reports about you.',
      );
    }
    if (!actionsFor(_view(report, 1)).contains(action)) {
      throw const ValidationFailure("That action doesn't fit this report.");
    }
    if (action.needsDuration && (durationDays == null || durationDays < 1)) {
      throw const ValidationFailure('Choose how many days.');
    }
    final now = _backend.clock();
    final all = _store.reports.where(
      (r) =>
          r.state.isOpen &&
          r.targetType == report.targetType &&
          r.targetId == report.targetId,
    );
    void log(ModeratorAction a, {int? days}) => _store.actions.add(
      MockActionRecord(
        reportId: report.id,
        moderatorId: me.id,
        targetUserId: report.ownerId,
        action: a,
        durationDays: days,
        note: note,
        createdAt: now,
      ),
    );

    var consequence = 'none';
    switch (action) {
      case ModeratorAction.approve:
        _backend.requirePost(report.targetId).status = PostStatus.published;
        log(action);
      case ModeratorAction.removeContent:
        if (report.targetType == 'post') {
          _backend.posts.removeWhere((p) => p.id == report.targetId);
        } else if (report.targetType == 'comment') {
          for (final c in _backend.comments) {
            if (c.id == report.targetId) c.removed = true;
          }
        }
        log(action);
        final strikeReason = all.any((r) => r.reason == QueueReason.threats)
            ? QueueReason.threats
            : all.any((r) => r.reason == QueueReason.bullying)
            ? QueueReason.bullying
            : null;
        final owner = report.ownerId;
        if (owner != null && strikeReason != null) {
          final strikes = _store.strikes.putIfAbsent(owner, () => []);
          final before = strikes
              .where((at) => now.difference(at).inDays < 90)
              .length;
          strikes.add(now);
          consequence = strikeReason == QueueReason.threats || before >= 2
              ? 'suspend'
              : before == 1
              ? 'restrict'
              : 'warn';
        } else if (owner != null && report.reason != QueueReason.heldPost) {
          consequence = 'warn';
        }
      case ModeratorAction.warn:
        consequence = 'warn';
      case ModeratorAction.restrict:
        consequence = 'restrict';
      case ModeratorAction.suspend:
        consequence = 'suspend';
      case ModeratorAction.escalate:
      case ModeratorAction.dismiss:
        log(action);
    }
    switch (consequence) {
      case 'warn':
        log(ModeratorAction.warn);
      case 'restrict':
        log(ModeratorAction.restrict, days: durationDays ?? 7);
      case 'suspend':
        log(ModeratorAction.suspend, days: durationDays ?? 30);
        log(ModeratorAction.escalate);
    }
    final resolved = all.toList();
    for (final r in resolved) {
      r
        ..state = action == ModeratorAction.dismiss
            ? ReportState.dismissed
            : ReportState.actioned
        ..reviewedAt ??= now;
    }
    return ActionResult(resolved: resolved.length, consequence: consequence);
  }

  @override
  Future<List<PriorityStats>> stats() async {
    await _backend.simulateCall();
    _requireModerator();
    final now = _backend.clock();
    return [
      for (final priority in [0, 1, 2])
        () {
          final rows = _store.reports.where((r) => r.priority == priority);
          final reviewed = rows.where((r) => r.reviewedAt != null).toList();
          final minutes = [
            for (final r in reviewed)
              r.reviewedAt!.difference(r.createdAt).inMinutes,
          ]..sort();
          final open = rows.where((r) => r.state.isOpen).toList();
          final target = priority == 0 ? 24 * 60 : 48 * 60;
          return PriorityStats(
            priority: priority,
            targetMinutes: target,
            received: rows.length,
            reviewed: reviewed.length,
            withinTarget: minutes.where((m) => m <= target).length,
            open: open.length,
            medianMinutes: minutes.isEmpty
                ? null
                : minutes[(minutes.length - 1) ~/ 2],
            p90Minutes: minutes.isEmpty
                ? null
                : minutes[((minutes.length * 0.9).ceil() - 1).clamp(
                    0,
                    minutes.length - 1,
                  )],
            oldestOpenMinutes: open.isEmpty
                ? null
                : open
                      .map((r) => now.difference(r.createdAt).inMinutes)
                      .reduce((a, b) => a > b ? a : b),
          );
        }(),
    ];
  }

  /// Report feedback is for moderators (Student Support); admins, the
  /// product team, see only how many there are.
  bool _canSee(UserProfile me, FeedbackType type) =>
      type != FeedbackType.report || me.role == UserRole.moderator;

  @override
  Future<FeedbackInbox> feedback({
    FeedbackType? type,
    FeedbackStatus? status,
    int page = 0,
  }) async {
    await _backend.simulateCall();
    final me = _requireModerator();
    final all = _store.feedback;
    final rows =
        all
            .where(
              (f) =>
                  _canSee(me, f.type) &&
                  (type == null || f.type == type) &&
                  (status == null || f.status == status),
            )
            .toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final counts = <FeedbackType, int>{};
    for (final f in all) {
      counts[f.type] = (counts[f.type] ?? 0) + 1;
    }
    final start = page * _pageSize;
    return FeedbackInbox(
      items: [for (final f in rows.skip(start).take(_pageSize)) _admin(f)],
      countsByType: counts,
      nextPage: rows.length > start + _pageSize ? page + 1 : null,
    );
  }

  AdminFeedback _admin(MockFeedbackRecord f) => AdminFeedback(
    item: MockFeedbackRepository.itemOf(f),
    context: f.context,
    tags: f.tags,
    from: _backend.users[f.userId]?.toSummary(),
    hasScreenshot: f.hasScreenshot,
  );

  @override
  Future<AdminFeedback> updateFeedback(
    String id, {
    FeedbackStatus? status,
    List<String>? tags,
  }) async {
    await _backend.simulateCall();
    final me = _requireModerator();
    final record = _store.feedback.where((f) => f.id == id).firstOrNull;
    if (record == null || !_canSee(me, record.type)) {
      throw const NotFoundFailure();
    }
    if (status != null) record.status = status;
    if (tags != null) record.tags = [...tags];
    return _admin(record);
  }
}
