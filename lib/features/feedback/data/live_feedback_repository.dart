import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/feedback/domain/feedback_repository.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';

/// [FeedbackRepository] against the API (spec F14).
class LiveFeedbackRepository implements FeedbackRepository {
  LiveFeedbackRepository(this._api, this._media);

  final AuthorizedApi _api;
  final MediaRepository _media;

  @override
  Future<FeedbackItem> send(NewFeedback feedback) async {
    final shot = feedback.screenshot;
    // Private: only the team can open it, through short-lived links.
    final screenshotId = shot == null
        ? null
        : await _media.uploadPhoto(shot, scope: MediaScope.private);
    final context = feedback.context?.toJson();
    final body = await _api.post('/feedback', {
      'type': feedback.type.apiName,
      'text': feedback.text.trim(),
      if (context != null && context.isNotEmpty) 'context': context,
      'screenshotMediaId': ?screenshotId,
    });
    return feedbackItemFromJson(_map(body));
  }

  @override
  Future<List<FeedbackItem>> mine() async {
    final body = _map(await _api.get('/me/feedback'));
    return [
      for (final row in _list(body['items']))
        if (row is Map<String, Object?>) feedbackItemFromJson(row),
    ];
  }
}

FeedbackItem feedbackItemFromJson(Map<String, Object?> json) => FeedbackItem(
  id: json['id'] as String? ?? '',
  type: FeedbackType.fromApi(json['type'] as String?),
  text: json['text'] as String? ?? '',
  status: FeedbackStatus.fromApi(json['status'] as String?),
  createdAt:
      DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
      DateTime.now(),
);

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const {};

List<Object?> _list(Object? value) => value is List ? value : const [];
