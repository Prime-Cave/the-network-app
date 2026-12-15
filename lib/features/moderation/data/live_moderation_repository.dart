import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/feedback/data/live_feedback_repository.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/moderation/domain/moderation_repository.dart';

/// [ModerationRepository] against the admin API (spec F13.3, F14).
class LiveModerationRepository implements ModerationRepository {
  LiveModerationRepository(this._api);

  final AuthorizedApi _api;

  String _id(String id) => Uri.encodeComponent(id);

  @override
  Future<QueuePage> queue({bool closed = false, int page = 0}) async {
    final body = _map(
      await _api.get(
        '/admin/reports',
        query: {'status': closed ? 'closed' : 'open', 'page': '$page'},
      ),
    );
    return QueuePage(
      items: [
        for (final row in _list(body['items']))
          if (row is Map<String, Object?>) queuedReportFromJson(row),
      ],
      nextPage: (body['nextPage'] as num?)?.toInt(),
    );
  }

  @override
  Future<ReportDetail> detail(String reportId) async {
    final body = _map(await _api.get('/admin/reports/${_id(reportId)}'));
    return ReportDetail(
      report: queuedReportFromJson(body),
      related: [
        for (final row in _list(body['related']))
          if (row is Map<String, Object?>) queuedReportFromJson(row),
      ],
      ownerActiveStrikes: (body['ownerActiveStrikes'] as num?)?.toInt() ?? 0,
      ownerHistory: [
        for (final row in _list(body['ownerHistory']))
          if (row is Map<String, Object?>)
            PastAction(
              action: ModeratorAction.fromApi(row['action'] as String?),
              createdAt: _date(row['createdAt']),
              durationDays: (row['durationDays'] as num?)?.toInt(),
              note: row['note'] as String? ?? '',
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
    final body = _map(
      await _api.post('/admin/reports/${_id(reportId)}/actions', {
        'action': action.apiName,
        'durationDays': ?durationDays,
        if (note.trim().isNotEmpty) 'note': note.trim(),
      }),
    );
    return ActionResult(
      resolved: (body['resolved'] as num?)?.toInt() ?? 1,
      consequence: body['consequence'] as String? ?? 'none',
    );
  }

  @override
  Future<List<PriorityStats>> stats() async {
    final body = _map(await _api.get('/admin/reports/stats'));
    return [
      for (final row in _list(body['byPriority']))
        if (row is Map<String, Object?>)
          PriorityStats(
            priority: _int(row['priority']),
            targetMinutes: _int(row['targetMinutes']),
            received: _int(row['received']),
            reviewed: _int(row['reviewed']),
            withinTarget: _int(row['withinTarget']),
            open: _int(row['open']),
            medianMinutes: (_map(row['firstReviewMinutes'])['median'] as num?)
                ?.toInt(),
            p90Minutes: (_map(row['firstReviewMinutes'])['p90'] as num?)
                ?.toInt(),
            oldestOpenMinutes: (row['oldestOpenMinutes'] as num?)?.toInt(),
          ),
    ];
  }

  @override
  Future<FeedbackInbox> feedback({
    FeedbackType? type,
    FeedbackStatus? status,
    int page = 0,
  }) async {
    final body = _map(
      await _api.get(
        '/admin/feedback',
        query: {
          'type': ?type?.apiName,
          'status': ?status?.apiName,
          'page': '$page',
        },
      ),
    );
    final byType = _map(_map(body['counts'])['byType']);
    return FeedbackInbox(
      items: [
        for (final row in _list(body['items']))
          if (row is Map<String, Object?>) adminFeedbackFromJson(row),
      ],
      countsByType: {
        for (final entry in byType.entries)
          FeedbackType.fromApi(entry.key): _int(entry.value),
      },
      nextPage: (body['nextPage'] as num?)?.toInt(),
    );
  }

  @override
  Future<AdminFeedback> updateFeedback(
    String id, {
    FeedbackStatus? status,
    List<String>? tags,
  }) async {
    final body = _map(
      await _api.patch('/admin/feedback/${_id(id)}', {
        'status': ?status?.apiName,
        'tags': ?tags,
      }),
    );
    return adminFeedbackFromJson(body);
  }
}

QueuedReport queuedReportFromJson(Map<String, Object?> json) {
  final target = _map(json['target']);
  final owner = json['owner'];
  return QueuedReport(
    id: json['id'] as String? ?? '',
    targetType: json['targetType'] as String? ?? 'post',
    targetId: json['targetId'] as String? ?? '',
    reason: QueueReason.fromApi(json['reason'] as String?),
    priority: _int(json['priority']),
    state: ReportState.fromApi(json['status'] as String?),
    createdAt: _date(json['createdAt']),
    aimedAt: json['aimedAt'] as String?,
    details: json['details'] as String?,
    targetReportCount: (json['targetReportCount'] as num?)?.toInt() ?? 1,
    preview: (target['text'] ?? target['name']) as String?,
    owner: owner is Map<String, Object?> ? userSummaryFromJson(owner) : null,
    ownerStatus: owner is Map<String, Object?>
        ? owner['status'] as String?
        : null,
  );
}

AdminFeedback adminFeedbackFromJson(Map<String, Object?> json) {
  final from = json['user'];
  return AdminFeedback(
    item: feedbackItemFromJson(json),
    context: {
      for (final entry in _map(json['context']).entries)
        if (entry.value is String) entry.key: entry.value! as String,
    },
    assignee: json['assignee'] as String?,
    tags: [
      for (final t in _list(json['tags']))
        if (t is String) t,
    ],
    from: from is Map<String, Object?>
        ? userSummaryFromJson({
            ...from,
            'name': from['name'] ?? from['username'],
          })
        : null,
    hasScreenshot: json['screenshotMediaId'] != null,
  );
}

DateTime _date(Object? value) =>
    DateTime.tryParse(value as String? ?? '')?.toLocal() ?? DateTime.now();

int _int(Object? value) => (value as num?)?.toInt() ?? 0;

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const {};

List<Object?> _list(Object? value) => value is List ? value : const [];
