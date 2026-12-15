import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_safety_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';

/// In-memory [SafetyRepository], following the server's rules.
class MockSafetyRepository implements SafetyRepository {
  MockSafetyRepository(this._backend);

  final MockBackend _backend;

  MockSafetyStore get _store => _backend.safety;

  @override
  Future<WordList> getWordList() async {
    await _backend.simulateCall();
    return MockSafetyStore.wordList;
  }

  @override
  Future<ReportReceipt> report(ReportRequest request) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser().id;
    final details = request.details?.trim();
    if (request.reason == ReportReason.other &&
        (details == null || details.length < reportDetailsMin)) {
      throw const ValidationFailure('Tell us a few words about it.');
    }
    final ownerId = _ownerOf(me, request.target, request.targetId);
    final existing = _store.reports
        .where(
          (r) =>
              r.reporterId == me &&
              r.targetType == request.target.apiName &&
              r.targetId == request.targetId &&
              r.state.isOpen,
        )
        .firstOrNull;
    final report =
        existing ??
        MockReport(
          id: _store.nextReportId(),
          reporterId: me,
          targetType: request.target.apiName,
          targetId: request.targetId,
          ownerId: ownerId,
          reason: QueueReason.fromApi(request.reason.apiName),
          aimedAt: request.reason == ReportReason.bullying
              ? request.aimedAt?.apiName
              : null,
          details: details,
          createdAt: _backend.clock(),
        );
    if (existing == null) _store.reports.add(report);

    if (request.target == ReportTarget.post) {
      _backend.requirePost(request.targetId).hiddenBy.add(me);
    }
    var blocked = false;
    var hidden = false;
    if (ownerId != null && ownerId != me) {
      if (request.block) {
        final list = _backend.blocked.putIfAbsent(me, () => []);
        if (!list.contains(ownerId)) list.add(ownerId);
        _backend.following[me]?.remove(ownerId);
        _backend.following[ownerId]?.remove(me);
        blocked = true;
      } else if (request.hideAuthor) {
        _store.muted.putIfAbsent(me, () => {}).add(ownerId);
        hidden = true;
      }
    }
    return ReportReceipt(
      reportId: report.id,
      reviewWithinHours: report.priority == 0 ? 24 : 48,
      blocked: blocked,
      hidden: hidden || blocked,
    );
  }

  String? _ownerOf(String me, ReportTarget target, String id) {
    switch (target) {
      case ReportTarget.post:
        final post = _backend.requirePost(id);
        if (post.authorId == me) {
          throw const ValidationFailure("You can't report your own post.");
        }
        if (_backend.isBlockedEitherWay(me, post.authorId)) {
          throw const NotFoundFailure();
        }
        return post.authorId;
      case ReportTarget.comment:
        final comment = _backend.comments
            .where((c) => c.id == id && !c.removed)
            .firstOrNull;
        if (comment == null) throw const NotFoundFailure();
        if (comment.authorId == me) {
          throw const ValidationFailure("You can't report your own comment.");
        }
        if (_backend.isBlockedEitherWay(me, comment.authorId)) {
          throw const NotFoundFailure();
        }
        return comment.authorId;
      case ReportTarget.user:
        if (id == me) {
          throw const ValidationFailure("You can't report yourself.");
        }
        _backend.requireUser(id);
        if (_backend.isBlockedEitherWay(me, id)) throw const NotFoundFailure();
        return id;
      case ReportTarget.message:
        for (final conversation in _backend.chat.listFor(me)) {
          for (final message in _backend.chat.messagesIn(conversation.id)) {
            if (message.id != id) continue;
            if (message.senderId == me) {
              throw const ValidationFailure(
                "You can't report your own message.",
              );
            }
            return message.senderId;
          }
        }
        throw const NotFoundFailure();
      case ReportTarget.group:
        // The mock keeps no group owners: a group report has no one to
        // block.
        return null;
      case ReportTarget.compassOutput:
        return null;
    }
  }

  @override
  Future<void> logNudge(NudgeOutcome outcome, NudgeSource source) async {
    _store.nudges.add((outcome, source));
  }
}
