import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// Finds other students and remembers who the user looked up recently.
///
/// Every method throws a `Failure` subtype on error.
abstract interface class SearchRepository {
  /// Matches on name or username. Never includes the signed-in user.
  Future<List<UserSummary>> searchUsers(String query);

  /// Most recent first.
  Future<List<UserSummary>> getRecentSearches();

  Future<void> addRecentSearch(String userId);

  Future<void> removeRecentSearch(String userId);

  Future<void> clearRecentSearches();
}
