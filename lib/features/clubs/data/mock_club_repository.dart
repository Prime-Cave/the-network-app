import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_club_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/clubs/domain/club.dart';
import 'package:the_network_app/features/clubs/domain/club_repository.dart';

/// In-memory [ClubRepository].
class MockClubRepository implements ClubRepository {
  MockClubRepository(this._backend);

  final MockBackend _backend;

  MockClubStore get _store => _backend.clubs;

  @override
  Stream<Club> get clubUpdates {
    return _store.changes.expand((clubId) {
      final viewerId = _backend.currentUserId;
      final record = _store.find(clubId);
      if (viewerId == null || record == null) {
        return const <Club>[];
      }
      return [_store.clubFor(record, viewerId: viewerId)];
    });
  }

  @override
  Future<List<Club>> getClubs({
    ClubScope scope = ClubScope.all,
    String query = '',
  }) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final needle = query.trim().toLowerCase();
    final matches = <Club>[];
    for (final record in _store.clubs) {
      if (scope == ClubScope.mine &&
          !_store.membershipOf(record, me.id).isMember) {
        continue;
      }
      if (needle.isNotEmpty &&
          !record.name.toLowerCase().contains(needle) &&
          !record.category.toLowerCase().contains(needle)) {
        continue;
      }
      matches.add(_store.clubFor(record, viewerId: me.id));
    }
    matches.sort(
      (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
    );
    return matches;
  }

  @override
  Future<Club> getClub(String clubId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    return _store.clubFor(_store.require(clubId), viewerId: me.id);
  }

  @override
  Future<Club> createClub(ClubDraft draft) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final errors = draft.errors();
    if (errors.isNotEmpty) {
      throw ValidationFailure(errors.values.first);
    }
    if (_store.isNameTaken(draft.name)) {
      throw const ValidationFailure(
        'There is already a club with that name. Try another.',
      );
    }
    final record = _store.add(me.id, draft);
    return _store.clubFor(record, viewerId: me.id);
  }

  @override
  Future<Club> join(String clubId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _store.require(clubId);
    if (_store.membershipOf(record, me.id) == ClubMembership.none) {
      if (record.privacy == ClubPrivacy.public) {
        _store.addMember(record, me.id);
      } else {
        _store.addRequest(record, me.id);
      }
    }
    return _store.clubFor(record, viewerId: me.id);
  }

  @override
  Future<Club> leave(String clubId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _store.require(clubId);
    switch (_store.membershipOf(record, me.id)) {
      case ClubMembership.none:
        break;
      case ClubMembership.requested:
        _store.removeRequest(record, me.id);
      case ClubMembership.admin when record.adminCount == 1:
        throw const ValidationFailure(
          "You're the club's only admin, so you can't leave it yet.",
        );
      case ClubMembership.member:
      case ClubMembership.admin:
        _store.removeMember(record, me.id);
    }
    return _store.clubFor(record, viewerId: me.id);
  }

  @override
  Future<List<ClubAnnouncement>> getAnnouncements(String clubId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _store.require(clubId);
    if (!_store.clubFor(record, viewerId: me.id).canSeeAnnouncements) {
      throw const ValidationFailure(
        'Announcements in this club are for members only.',
      );
    }
    return [
      for (final announcement in _store.announcements)
        if (announcement.clubId == clubId) _store.announcementFor(announcement),
    ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<ClubAnnouncement> postAnnouncement(
    String clubId, {
    required String title,
    required String content,
  }) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _requireAdmin(clubId, me.id);
    final error = announcementError(title: title, content: content);
    if (error != null) {
      throw ValidationFailure(error);
    }
    final announcement = _store.addAnnouncement(
      clubId: record.id,
      authorId: me.id,
      title: title.trim(),
      content: content.trim(),
    );
    return _store.announcementFor(announcement);
  }

  @override
  Future<List<ClubJoinRequest>> getJoinRequests(String clubId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _requireAdmin(clubId, me.id);
    return [
      for (final MapEntry(key: userId, value: requestedAt)
          in record.requests.entries)
        if (_backend.users[userId] case final user?)
          ClubJoinRequest(user: user.toSummary(), requestedAt: requestedAt),
    ];
  }

  @override
  Future<Club> approveRequest(String clubId, String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _requireAdmin(clubId, me.id);
    if (!record.requests.containsKey(userId)) {
      throw const NotFoundFailure('That request is no longer open.');
    }
    _store.addMember(record, userId);
    return _store.clubFor(record, viewerId: me.id);
  }

  @override
  Future<Club> declineRequest(String clubId, String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final record = _requireAdmin(clubId, me.id);
    if (!record.requests.containsKey(userId)) {
      throw const NotFoundFailure('That request is no longer open.');
    }
    _store.removeRequest(record, userId);
    return _store.clubFor(record, viewerId: me.id);
  }

  ClubRecord _requireAdmin(String clubId, String userId) {
    final record = _store.require(clubId);
    if (_store.membershipOf(record, userId) != ClubMembership.admin) {
      throw const ValidationFailure('Only club admins can do that.');
    }
    return record;
  }
}
