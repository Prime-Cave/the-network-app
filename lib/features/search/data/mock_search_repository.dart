import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';
import 'package:the_network_app/features/search/domain/search_repository.dart';

/// In-memory [SearchRepository].
class MockSearchRepository implements SearchRepository {
  MockSearchRepository(this._backend);

  final MockBackend _backend;

  @override
  Future<List<UserSummary>> searchUsers(String query) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();

    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) {
      return const [];
    }

    final matches = _backend.users.values.where((user) {
      final isSearchable = user.onboardingComplete && user.id != me.id;
      return isSearchable &&
          (user.username.contains(needle) ||
              user.displayName.toLowerCase().contains(needle));
    }).toList()..sort((a, b) => a.username.compareTo(b.username));

    return matches.map((user) => user.toSummary()).toList();
  }

  @override
  Future<List<UserSummary>> getRecentSearches() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    return [
      for (final userId in _recents(me.id))
        if (_backend.users[userId] case final user?) user.toSummary(),
    ];
  }

  @override
  Future<void> addRecentSearch(String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final recents = _recents(me.id)
      ..remove(userId)
      ..insert(0, userId);
    if (recents.length > AppConfig.maxRecentSearches) {
      recents.removeRange(AppConfig.maxRecentSearches, recents.length);
    }
  }

  @override
  Future<void> removeRecentSearch(String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _recents(me.id).remove(userId);
  }

  @override
  Future<void> clearRecentSearches() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _recents(me.id).clear();
  }

  List<String> _recents(String userId) {
    return _backend.recentSearches.putIfAbsent(userId, () => <String>[]);
  }
}
