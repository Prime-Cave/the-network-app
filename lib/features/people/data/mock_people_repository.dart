import 'package:intl/intl.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_people_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/people/domain/intro.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/people/domain/person.dart';
import 'package:the_network_app/features/people/domain/place.dart';
import 'package:the_network_app/features/people/domain/qr_code.dart';
import 'package:the_network_app/features/profile/domain/country.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

/// In-memory [PeopleRepository], following the server's rules.
class MockPeopleRepository implements PeopleRepository {
  MockPeopleRepository(this._backend);

  final MockBackend _backend;

  MockPeopleStore get _store => _backend.people;

  static const int pageSize = 30;

  Person _person(UserProfile user) => Person(
    user: user.toSummary(),
    programme: user.programme.isEmpty ? '' : programmeCode(user.programme),
    bio: user.bio,
    profileColor: user.profileColor == 0 ? null : user.profileColor,
  );

  /// Visible to [viewerId]: onboarded, and no block either way.
  bool _visible(String viewerId, UserProfile user) =>
      user.id != viewerId &&
      user.onboardingComplete &&
      !_backend.isBlockedEitherWay(viewerId, user.id);

  @override
  Future<IntroDay> today() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final records = _store.today(me.id);
    final items = <Intro>[];
    for (final r in records) {
      final other = _backend.users[r.candidateId];
      // Blocked or hidden since the morning: drop out (spec F6).
      if (other == null ||
          _backend.isBlockedEitherWay(me.id, other.id) ||
          !_store.discoverable(other)) {
        continue;
      }
      items.add(
        Intro(
          id: r.id,
          rank: r.rank,
          person: _person(other),
          reasonType: r.reasonType,
          reason: r.reason,
          sharedInterests: r.sharedInterests,
          state: r.state,
        ),
      );
    }
    return IntroDay(date: _store.kigaliDate(_backend.clock()), items: items);
  }

  IntroRecord _own(String introId) {
    final me = _backend.requireCurrentUser();
    for (final r in _store.intros) {
      if (r.id == introId && r.userId == me.id) return r;
    }
    throw const NotFoundFailure();
  }

  @override
  Future<void> skipIntro(String introId) async {
    await _backend.simulateCall();
    final record = _own(introId);
    if (record.state == IntroState.shown) {
      record
        ..state = IntroState.skipped
        ..actedAt = _backend.clock();
    }
  }

  @override
  Future<void> sayHi(String introId) async {
    await _backend.simulateCall();
    final record = _own(introId);
    if (record.state == IntroState.skipped) {
      throw const ValidationFailure('You skipped this intro today.');
    }
    if (_backend.isBlockedEitherWay(record.userId, record.candidateId)) {
      throw const NotFoundFailure();
    }
    record
      ..state = IntroState.saidHi
      ..actedAt ??= _backend.clock();
  }

  @override
  Future<List<Person>> search(String query) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final term = query.trim().replaceFirst(RegExp('^@+'), '').toLowerCase();
    if (term.length < 2) return const [];
    bool starts(String s) =>
        s.toLowerCase().split(RegExp(r'\s+')).any((w) => w.startsWith(term)) ||
        s.toLowerCase().startsWith(term);
    final matches =
        _backend.users.values
            .where(
              (u) =>
                  _visible(me.id, u) &&
                  (u.username.startsWith(term) || starts(u.displayName)),
            )
            .toList()
          ..sort((a, b) => a.username.compareTo(b.username));
    return matches.take(20).map(_person).toList();
  }

  @override
  Future<List<Place>> places(PlaceCategory category) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final List<Place> places;
    switch (category) {
      case PlaceCategory.intake:
        final mine = MockPeopleStore.intakeLabel(me);
        final labels = {
          for (final u in _backend.users.values)
            if (MockPeopleStore.intakeLabel(u) case final l?) l,
        };
        places = [
          for (final l in labels)
            Place(
              id: 'intake:$l',
              label: '$l intake',
              note: _groupNote(_inIntake(l).length),
              mine: l == mine,
            ),
        ];
      case PlaceCategory.club:
        places = [
          for (final club in _backend.clubs.clubs)
            if (club.privacy == ClubPrivacy.public)
              Place(
                id: 'club:${club.id}',
                label: club.name,
                note: _groupNote(club.members.length),
                mine: club.members.containsKey(me.id),
              ),
        ];
      case PlaceCategory.country:
        final codes = {
          for (final u in _backend.users.values)
            if (u.countryCode != null) u.countryCode!,
        };
        places = [
          for (final code in codes)
            Place(
              id: 'country:$code',
              label: 'From ${Countries.byCode(code)?.name ?? code}',
              note: _groupNote(
                _backend.users.values
                    .where((u) => u.countryCode == code)
                    .length,
              ),
              mine: me.countryCode == code,
            ),
        ];
      case PlaceCategory.event:
        final weekday = DateFormat('EEE');
        places = [
          for (final event in _backend.events.events)
            if (event.attendeeIds.contains(me.id) &&
                _eventOpen(event.startTime))
              Place(
                id: 'event:${event.id}',
                label: '${event.title} · ${weekday.format(event.startTime)}',
                note: 'Only people who went can see this list, for 14 days.',
                mine: true,
              ),
        ];
    }
    places.sort((a, b) {
      if (a.mine != b.mine) return a.mine ? -1 : 1;
      return a.label.compareTo(b.label);
    });
    return places;
  }

  bool _eventOpen(DateTime startsAt) {
    final now = _backend.clock();
    return !startsAt.isAfter(now) &&
        now.difference(startsAt).inDays < MockPeopleStore.eventWindowDays;
  }

  static String _groupNote(int count) =>
      '$count ${count == 1 ? 'member' : 'members'}. '
      'Only people who show up in Find are listed.';

  Iterable<UserProfile> _inIntake(String label) => _backend.users.values.where(
    (u) => MockPeopleStore.intakeLabel(u) == label,
  );

  @override
  Future<PeoplePage> placePeople(String placeId, {String? cursor}) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final split = placeId.indexOf(':');
    if (split < 0) throw const NotFoundFailure();
    final kind = placeId.substring(0, split);
    final ref = placeId.substring(split + 1);
    Iterable<UserProfile> members;
    var needsDiscovery = true;
    switch (kind) {
      case 'intake':
        members = _inIntake(ref);
      case 'country':
        members = _backend.users.values.where((u) => u.countryCode == ref);
      case 'club':
        final club = _backend.clubs.clubs
            .where((c) => c.id == ref && c.privacy == ClubPrivacy.public)
            .firstOrNull;
        if (club == null) throw const NotFoundFailure();
        members = club.members.keys.map((id) => _backend.users[id]).nonNulls;
      case 'event':
        final event = _backend.events.events
            .where((e) => e.id == ref)
            .firstOrNull;
        if (event == null) throw const NotFoundFailure();
        if (!event.attendeeIds.contains(me.id) ||
            !_eventOpen(event.startTime)) {
          throw const ValidationFailure(
            'Only people who went can see who was there.',
            code: 'not_attendee',
          );
        }
        needsDiscovery = false;
        members = event.attendeeIds.map((id) => _backend.users[id]).nonNulls;
      default:
        throw const NotFoundFailure();
    }
    final all =
        members
            .where(
              (u) =>
                  _visible(me.id, u) &&
                  (!needsDiscovery || _store.discoverable(u)),
            )
            .toList()
          ..sort((a, b) => a.id.compareTo(b.id));
    final start = cursor == null
        ? 0
        : all.indexWhere((u) => u.id.compareTo(cursor) > 0);
    if (start < 0) return const PeoplePage(items: []);
    final page = all.skip(start).take(pageSize).toList();
    final more = start + pageSize < all.length;
    return PeoplePage(
      items: page.map(_person).toList(),
      nextCursor: more ? page.last.id : null,
    );
  }

  @override
  Future<void> joinPlace(String placeId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final clubId = placeId.startsWith('club:') ? placeId.substring(5) : null;
    final record = clubId == null ? null : _backend.clubs.find(clubId);
    if (record == null || record.privacy != ClubPrivacy.public) {
      throw const ValidationFailure("You can't join that.");
    }
    if (!record.members.containsKey(me.id)) {
      _backend.clubs.addMember(record, me.id);
    }
  }

  @override
  Future<QrCode> myQrCode() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final token = _store.newQrToken(me.id);
    return QrCode(
      token: token,
      payload: '$qrScheme$token',
      expiresAt: _store.qrTokens[token]!.expiresAt,
    );
  }

  @override
  Future<ScannedPerson> resolveQr(String payload) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final raw = payload.trim();
    final token = raw.startsWith(qrScheme)
        ? raw.substring(qrScheme.length)
        : raw;
    final entry = _store.qrTokens[token];
    if (entry == null || !entry.expiresAt.isAfter(_backend.clock())) {
      throw const NotFoundFailure(qrExpiredMessage);
    }
    if (_backend.isBlockedEitherWay(me.id, entry.userId)) {
      throw const ValidationFailure(
        "You can't add this person.",
        code: 'blocked',
      );
    }
    final user = _backend.users[entry.userId];
    if (user == null) throw const NotFoundFailure(qrExpiredMessage);
    final club = _backend.clubs.clubs
        .where((c) => c.members.containsKey(user.id))
        .firstOrNull;
    return ScannedPerson(
      person: _person(user),
      club: club?.name,
      isMe: user.id == me.id,
      following: _backend.following[me.id]?.contains(user.id) ?? false,
    );
  }
}
