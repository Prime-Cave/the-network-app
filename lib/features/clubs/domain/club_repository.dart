import 'package:the_network_app/features/clubs/domain/club.dart';

/// Which clubs to list.
enum ClubScope {
  all('All'),

  /// Clubs the signed-in student belongs to or runs.
  mine('My clubs');

  const ClubScope(this.label);

  final String label;
}

/// Student clubs: joining, running them and their announcements.
///
/// Every method throws a `Failure` subtype on error.
abstract interface class ClubRepository {
  /// Emits a club, as the signed-in user sees it, whenever it is created or
  /// its members, requests or the user's place in it change.
  Stream<Club> get clubUpdates;

  /// Alphabetical. [query] matches the name or category, ignoring case.
  Future<List<Club>> getClubs({
    ClubScope scope = ClubScope.all,
    String query = '',
  });

  Future<Club> getClub(String clubId);

  /// Starts a club with the signed-in user as its admin.
  Future<Club> createClub(ClubDraft draft);

  /// Joins a public club, or asks to join a private one.
  Future<Club> join(String clubId);

  /// Leaves the club, or withdraws a request to join it. The last admin
  /// cannot leave.
  Future<Club> leave(String clubId);

  /// Newest first. Throws when the club is private and the user is not a
  /// member.
  Future<List<ClubAnnouncement>> getAnnouncements(String clubId);

  /// Admins only.
  Future<ClubAnnouncement> postAnnouncement(
    String clubId, {
    required String title,
    required String content,
  });

  /// Students waiting to join, oldest first. Admins only.
  Future<List<ClubJoinRequest>> getJoinRequests(String clubId);

  /// Admins only.
  Future<Club> approveRequest(String clubId, String userId);

  /// Admins only.
  Future<Club> declineRequest(String clubId, String userId);
}
