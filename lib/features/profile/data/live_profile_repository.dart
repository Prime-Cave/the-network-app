import 'dart:async';

import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/network/authorized_api.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/onboarding/domain/onboarding_catalog.dart';
import 'package:the_network_app/features/profile/domain/profile_completeness.dart';
import 'package:the_network_app/features/profile/domain/profile_inputs.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// [ProfileRepository] against the API (spec F2, F8, F13, F18).
class LiveProfileRepository implements ProfileRepository {
  LiveProfileRepository(this._api);

  final AuthorizedApi _api;
  final StreamController<UserProfile> _updates =
      StreamController<UserProfile>.broadcast();

  @override
  Stream<UserProfile> get profileUpdates => _updates.stream;

  @override
  Future<UserProfile> getProfile(String userId) async {
    return _profile(await _api.get('/users/${Uri.encodeComponent(userId)}'));
  }

  @override
  Future<bool> isUsernameAvailable(String username) async {
    final body = _map(
      await _api.get(
        '/me/username-available',
        query: {'username': username.trim().toLowerCase()},
      ),
    );
    return body['available'] == true;
  }

  @override
  Future<UserProfile> completeOnboarding(OnboardingData data) async {
    await _api.patch('/me', {
      'firstName': data.firstName.trim(),
      'lastName': data.lastName.trim(),
      'bio': data.bio.trim(),
    });
    final country = data.countryCode.trim().toUpperCase();
    await _api.post('/me/onboarding', {
      'programme': programmeCode(data.programme),
      'intakeMonth': data.intake,
      'year': data.year,
      if (country.isNotEmpty) 'countryCode': country,
      'interestIds': [
        for (final label in data.interests) OnboardingCatalog.interestId(label),
      ],
    });
    if (country.isNotEmpty) {
      // Joining the country group is optional (spec F2); a failure here
      // shouldn't undo onboarding.
      try {
        await _api.post('/groups/country', {'countryCode': country});
      } on ValidationFailure {
        // Already in a country group: leave it as it is.
      }
    }
    final venture = data.venture;
    if (venture != null && venture.name.trim().isNotEmpty) {
      final oneLiner = venture.description.trim();
      await _api.put('/me/venture', {
        'name': _clip(venture.name.trim(), ProfileVenture.nameMaxLength),
        'oneLiner': _clip(oneLiner, ProfileVenture.oneLinerMaxLength),
        'stage': VentureStage.building.name,
        if (Validators.normalizeLink(venture.website) case final url?)
          'url': url,
      });
    }
    return _me();
  }

  @override
  Future<UserProfile> updateProfile(ProfileUpdate update) async {
    final before = await _me(emit: false);
    final username = update.username.trim().toLowerCase();
    if (username != before.username) {
      await _api.patch('/me/username', {'username': username});
    }
    await _api.patch('/me', {
      'firstName': update.firstName.trim(),
      'lastName': update.lastName.trim(),
      'bio': update.bio.trim(),
      'links': update.links,
      'programme': programmeCode(update.programme),
      if (update.intake != null) 'intakeMonth': update.intake,
    });
    final country = update.countryCode?.trim().toUpperCase();
    if (country != null &&
        country.isNotEmpty &&
        country != before.countryCode) {
      // Choosing a new country in Edit profile is the confirmation the
      // server asks for before moving the student to that country's group.
      await _api.post('/groups/country', {
        'countryCode': country,
        'confirmLeave': true,
      });
      await _api.patch('/me', {'countryCode': country});
    }
    return _me();
  }

  @override
  Future<UserProfile> follow(String userId) async {
    await _api.post('/users/${Uri.encodeComponent(userId)}/follow');
    return _afterRelationshipChange(userId);
  }

  @override
  Future<UserProfile> unfollow(String userId) async {
    await _api.delete('/users/${Uri.encodeComponent(userId)}/follow');
    return _afterRelationshipChange(userId);
  }

  @override
  Future<UserProfile> setAvatar(String mediaId) async {
    await _api.put('/me/avatar', {'mediaId': mediaId});
    return _me();
  }

  @override
  Future<UserProfile> setProfileColor(int color) async {
    if (color < 1 || color > 12) {
      throw const ValidationFailure('Pick one of the 12 colours.');
    }
    await _api.patch('/me', {'profileColor': color});
    return _me();
  }

  @override
  Future<UserProfile> removeAvatar() async {
    await _api.delete('/me/avatar');
    return _me();
  }

  @override
  Future<UserProfile> setInterests(List<String> interests) async {
    if (interests.toSet().length < OnboardingCatalog.minInterests) {
      throw const ValidationFailure('Pick at least 3 interests.');
    }
    await _api.put('/me/interests', {
      'ids': [
        for (final label in interests) OnboardingCatalog.interestId(label),
      ],
    });
    return _me();
  }

  @override
  Future<ProfileCompleteness> getCompleteness() async {
    final body = _map(await _api.get('/me/profile-completeness'));
    final done = {for (final item in ChecklistItem.values) item: false};
    for (final row in _list(body['items'])) {
      if (row is Map) {
        final item = ChecklistItem.fromId(row['id']);
        if (item != null) {
          done[item] = row['done'] == true;
        }
      }
    }
    return ProfileCompleteness(done: done, hidden: body['hidden'] == true);
  }

  @override
  Future<UserProfile> saveVenture(ProfileVenture venture) async {
    final problem = venture.problem;
    if (problem != null) {
      throw ValidationFailure(problem);
    }
    final link = venture.url?.trim() ?? '';
    await _api.put('/me/venture', {
      'name': venture.name.trim(),
      'oneLiner': venture.oneLiner.trim(),
      'stage': venture.stage.name,
      'url': link.isEmpty ? null : link,
      'lookingFor': venture.lookingFor.trim(),
    });
    return _me();
  }

  @override
  Future<UserProfile> deleteVenture() async {
    await _api.delete('/me/venture');
    return _me();
  }

  @override
  Future<List<UserSummary>> previewByInterests(List<String> interests) async {
    if (interests.isEmpty) {
      return const [];
    }
    final ids = interests.map(OnboardingCatalog.interestId).join(',');
    final body = await _api.get('/people/preview', query: {'interests': ids});
    return _summaries(body);
  }

  @override
  Future<void> block(String userId) async {
    await _api.post('/blocks', {'userId': userId});
    // Blocking ends follows both ways, so your own counts change.
    await _me();
  }

  @override
  Future<void> unblock(String userId) async {
    await _api.delete('/blocks/${Uri.encodeComponent(userId)}');
  }

  @override
  Future<List<UserSummary>> blockedAccounts() async {
    return _summaries(await _api.get('/blocks'));
  }

  Future<UserProfile> _afterRelationshipChange(String userId) async {
    final them = await getProfile(userId);
    _updates.add(them);
    await _me();
    return them;
  }

  /// The signed-in student's profile, told to listeners unless [emit] is
  /// false.
  Future<UserProfile> _me({bool emit = true}) async {
    final me = _profile(await _api.get('/me'));
    if (emit) {
      _updates.add(me);
    }
    return me;
  }

  static UserProfile _profile(Object? body) => userProfileFromJson(_map(body));

  static List<UserSummary> _summaries(Object? body) {
    return [
      for (final row in _list(body))
        if (row is Map<String, Object?>) userSummaryFromJson(row),
    ];
  }

  static String _clip(String text, int max) {
    return text.length <= max ? text : text.substring(0, max);
  }

  static Map<String, Object?> _map(Object? value) {
    if (value is Map<String, Object?>) {
      return value;
    }
    throw const UnexpectedFailure();
  }

  static List<Object?> _list(Object? value) => value is List ? value : const [];
}
