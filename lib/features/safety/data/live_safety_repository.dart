import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';

/// [SafetyRepository] against the API (spec F4, F13.1).
class LiveSafetyRepository implements SafetyRepository {
  LiveSafetyRepository(this._api);

  final AuthorizedApi _api;
  Future<WordList>? _wordList;

  @override
  Future<WordList> getWordList() {
    // One download a session; a failure is retried next time.
    return _wordList ??= _fetchWordList().catchError((Object error) {
      _wordList = null;
      throw error;
    });
  }

  Future<WordList> _fetchWordList() async {
    final body = _map(await _api.get('/moderation/wordlist'));
    return WordList(
      version: body['version'] as String? ?? '',
      words: {
        for (final w in _list(body['words']))
          if (w is String) w,
      },
      phrases: [
        for (final p in _list(body['phrases']))
          if (p is String) p,
      ],
    );
  }

  @override
  Future<ReportReceipt> report(ReportRequest request) async {
    final details = request.details?.trim();
    final body = _map(
      await _api.post('/reports', {
        'targetType': request.target.apiName,
        'targetId': request.targetId,
        'reason': request.reason.apiName,
        if (request.reason == ReportReason.bullying && request.aimedAt != null)
          'aimedAt': request.aimedAt!.apiName,
        if (details != null && details.isNotEmpty) 'details': details,
        if (request.block) 'block': true,
        if (request.hideAuthor) 'hideAuthor': true,
      }),
    );
    return ReportReceipt(
      reportId: body['reportId'] as String? ?? '',
      reviewWithinHours:
          (body['reviewWithinHours'] as num?)?.toInt() ??
          reviewHoursFor(request.reason),
      blocked: body['blocked'] as bool? ?? false,
      hidden: body['hidden'] as bool? ?? false,
    );
  }

  @override
  Future<void> logNudge(NudgeOutcome outcome, NudgeSource source) async {
    try {
      await _api.post('/moderation/nudges', {
        'outcome': outcome.apiName,
        'source': source.name,
      });
    } catch (_) {
      // A lost statistic is not worth an error on screen.
    }
  }
}

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const {};

List<Object?> _list(Object? value) => value is List ? value : const [];
