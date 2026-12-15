import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/compass/domain/compass.dart';
import 'package:the_network_app/features/compass/domain/compass_repository.dart';

/// [CompassRepository] against the API (spec F12).
class LiveCompassRepository implements CompassRepository {
  LiveCompassRepository(this._api);

  final AuthorizedApi _api;

  @override
  Future<CompassTurn> ask(
    String text, {
    CompassRequestContext context = const CompassRequestContext(),
  }) async {
    final body = _map(
      await _api.post('/compass/messages', {
        'text': text.trim(),
        'context': context.toJson(),
      }),
    );
    final reply = _map(body['reply']);
    return CompassTurn.compass(
      id: reply['id'] as String? ?? '',
      capability: CompassCapability.fromApi(reply['capability'] as String?),
      blocks: compassBlocksFromJson(reply['messages']),
      createdAt: _date(reply['createdAt']),
    );
  }

  @override
  Future<List<String>> openers(String userId) async {
    final body = _map(
      await _api.get('/compass/openers/${Uri.encodeComponent(userId)}'),
    );
    return [
      for (final o in _list(body['openers']))
        if (o is String) o,
    ];
  }

  @override
  Future<List<CompassTurn>> history() async {
    final body = _map(await _api.get('/compass/history'));
    return [
      for (final row in _list(body['items']))
        if (row is Map<String, Object?>) ?compassTurnFromJson(row),
    ];
  }

  @override
  Future<void> clearHistory() async {
    await _api.delete('/compass/history');
  }
}

/// One stored turn from `GET /compass/history`.
CompassTurn? compassTurnFromJson(Map<String, Object?> json) {
  final id = json['id'] as String? ?? '';
  final content = _map(json['content']);
  final createdAt = _date(json['createdAt']);
  if (json['role'] == 'user') {
    final text = content['text'] as String?;
    if (text == null) return null;
    return CompassTurn.mine(id: id, text: text, createdAt: createdAt);
  }
  return CompassTurn.compass(
    id: id,
    capability: CompassCapability.fromApi(content['capability'] as String?),
    blocks: compassBlocksFromJson(content['messages']),
    createdAt: createdAt,
  );
}

/// The reply's blocks; unknown types are skipped so the app keeps working
/// when the server learns new ones.
List<CompassBlock> compassBlocksFromJson(Object? value) {
  final blocks = <CompassBlock>[];
  for (final raw in _list(value)) {
    if (raw is! Map<String, Object?>) continue;
    switch (raw['type']) {
      case 'text':
        final text = raw['text'] as String?;
        if (text != null && text.isNotEmpty) blocks.add(CompassText(text));
      case 'people':
        blocks.add(
          CompassPeople([
            for (final p in _list(raw['people']))
              if (p is Map<String, Object?> &&
                  p['user'] is Map<String, Object?>)
                CompassPerson(
                  user: userSummaryFromJson(p['user']! as Map<String, Object?>),
                  why: p['why'] as String? ?? '',
                ),
          ]),
        );
      case 'events':
        blocks.add(
          CompassEvents([
            for (final e in _list(raw['events']))
              if (e is Map<String, Object?>)
                CompassEvent(
                  id: e['id'] as String? ?? '',
                  title: e['title'] as String? ?? '',
                  startsAt: _date(e['startsAt']),
                  place: e['place'] as String? ?? '',
                  goingCount: (e['goingCount'] as num?)?.toInt() ?? 0,
                  going: e['going'] as bool? ?? false,
                  postId: e['postId'] as String?,
                ),
          ]),
        );
      case 'draft':
        final text = raw['text'] as String?;
        if (text != null) {
          blocks.add(CompassDraft(text, intentId: raw['intentId'] as String?));
        }
      case 'openers':
        blocks.add(
          CompassOpeners([
            for (final o in _list(raw['openers']))
              if (o is String) o,
          ]),
        );
      case 'support':
        blocks.add(
          CompassSupport([
            for (final c in _list(raw['contacts']))
              if (c is Map<String, Object?>)
                CompassContact(
                  label: c['label'] as String? ?? '',
                  value: c['value'] as String? ?? '',
                ),
          ]),
        );
    }
  }
  return blocks;
}

DateTime _date(Object? value) =>
    DateTime.tryParse(value as String? ?? '')?.toLocal() ?? DateTime.now();

Map<String, Object?> _map(Object? value) =>
    value is Map<String, Object?> ? value : const {};

List<Object?> _list(Object? value) => value is List ? value : const [];
