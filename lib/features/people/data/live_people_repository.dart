import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/people/domain/person.dart';
import 'package:the_network_app/features/people/domain/place.dart';
import 'package:the_network_app/features/people/domain/qr_code.dart';

/// [PeopleRepository] against the API (spec F6, F7, F9).
class LivePeopleRepository implements PeopleRepository {
  LivePeopleRepository(this._api);

  final AuthorizedApi _api;

  @override
  Future<IntroDay> today() async {
    final body = _map(await _api.get('/intros/today'));
    return IntroDay(
      date: body['date'] as String? ?? '',
      items: [
        for (final row in _list(body['items']))
          if (row is Map<String, Object?>) _intro(row),
      ],
    );
  }

  @override
  Future<void> skipIntro(String introId) async {
    await _api.post('/intros/${Uri.encodeComponent(introId)}/skip');
  }

  @override
  Future<void> sayHi(String introId) async {
    await _api.post('/intros/${Uri.encodeComponent(introId)}/say-hi');
  }

  @override
  Future<List<Person>> search(String query) async {
    final term = query.trim();
    if (term.replaceFirst(RegExp('^@+'), '').length < 2) return const [];
    final body = _map(await _api.get('/search/users', query: {'q': term}));
    return _people(body['items']);
  }

  @override
  Future<List<Place>> places(PlaceCategory category) async {
    final body = _map(
      await _api.get('/places', query: {'category': category.name}),
    );
    return [
      for (final row in _list(body['items']))
        if (row is Map<String, Object?>)
          Place(
            id: row['id']! as String,
            label: row['label'] as String? ?? '',
            note: row['note'] as String? ?? '',
            mine: row['mine'] == true,
          ),
    ];
  }

  @override
  Future<PeoplePage> placePeople(String placeId, {String? cursor}) async {
    final body = _map(
      await _api.get(
        '/places/${Uri.encodeComponent(placeId)}/people',
        query: {if (cursor != null) 'cursor': cursor},
      ),
    );
    return PeoplePage(
      items: _people(body['items']),
      nextCursor: body['nextCursor'] as String?,
    );
  }

  @override
  Future<void> joinPlace(String placeId) async {
    if (!placeId.startsWith('g:')) {
      throw const ValidationFailure("You can't join that.");
    }
    final groupId = placeId.substring(2);
    await _api.post('/groups/${Uri.encodeComponent(groupId)}/join');
  }

  @override
  Future<QrCode> myQrCode() async {
    final body = _map(await _api.get('/me/qr-token'));
    final token = body['token']! as String;
    return QrCode(
      token: token,
      payload: body['payload'] as String? ?? '$qrScheme$token',
      expiresAt: DateTime.parse(body['expiresAt']! as String),
    );
  }

  @override
  Future<ScannedPerson> resolveQr(String payload) async {
    final body = _map(await _api.post('/qr/resolve', {'token': payload}));
    final user = _map(body['user']);
    return ScannedPerson(
      person: personFromJson(user),
      club: user['club'] as String?,
      isMe: body['isMe'] == true,
      following: body['following'] == true,
    );
  }

  static Intro _intro(Map<String, Object?> row) {
    final user = _map(row['user']);
    final reason = _map(row['reason']);
    return Intro(
      id: row['id']! as String,
      rank: (row['rank'] as num?)?.toInt() ?? 1,
      person: personFromJson(user),
      reasonType:
          IntroReasonType.values.asNameMap()[reason['type']] ??
          IntroReasonType.interest,
      reason: reason['label'] as String? ?? '',
      sharedInterests: [
        for (final i in _list(row['sharedInterests']))
          if (i is Map<String, Object?>) i['label'] as String? ?? '',
      ],
      state: switch (row['state']) {
        'skipped' => IntroState.skipped,
        'said_hi' => IntroState.saidHi,
        _ => IntroState.shown,
      },
    );
  }

  static List<Person> _people(Object? items) => [
    for (final row in _list(items))
      if (row is Map<String, Object?>) personFromJson(row),
  ];

  static Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) return value;
    throw const UnexpectedFailure();
  }

  static List<Object?> _list(Object? value) =>
      value is List<Object?> ? value : const [];
}

/// A [Person] from the API's user summary (`programme` is the code).
Person personFromJson(Map<String, Object?> json) {
  final colour = (json['profileColor'] as num?)?.toInt();
  return Person(
    user: userSummaryFromJson(json),
    programme: json['programme'] as String? ?? '',
    bio: json['bio'] as String? ?? '',
    profileColor: colour != null && colour >= 1 && colour <= 12 ? colour : null,
  );
}
