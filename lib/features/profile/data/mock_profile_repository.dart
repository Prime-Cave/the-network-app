import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/core/utils/validators.dart';
import 'package:the_network_app/features/onboarding/domain/onboarding_catalog.dart';
import 'package:the_network_app/features/profile/domain/country.dart';
import 'package:the_network_app/features/profile/domain/intake.dart';
import 'package:the_network_app/features/profile/domain/profile_completeness.dart';
import 'package:the_network_app/features/profile/domain/profile_inputs.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/domain/university.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// In-memory [ProfileRepository].
class MockProfileRepository implements ProfileRepository {
  MockProfileRepository(this._backend);

  final MockBackend _backend;

  @override
  Stream<UserProfile> get profileUpdates => _backend.profileUpdates;

  @override
  Future<UserProfile> getProfile(String userId) async {
    await _backend.simulateCall();
    final viewer = _backend.currentUserId;
    if (viewer != null && _backend.isBlockedEitherWay(viewer, userId)) {
      throw const NotFoundFailure('That profile no longer exists.');
    }
    final profile = _backend.profileFor(userId);
    if (viewer == null || viewer == userId) {
      return profile;
    }
    return profile.copyWith(
      followsMe: _backend.isFollowing(userId, viewer),
      sharedContext: _sharedContext(_backend.requireUser(viewer), profile),
    );
  }

  /// The same reasons the server gives (spec F6), from what the mock knows.
  List<String> _sharedContext(UserProfile me, UserProfile them) {
    final reasons = <String>[];
    final intake = Intake.tryParse(me.intake);
    if (intake != null && me.intake == them.intake) {
      reasons.add("You're both in the ${intake.label} intake");
    }
    final shared = [
      for (final interest in me.interests)
        if (them.interests.contains(interest)) interest,
    ];
    if (shared.isNotEmpty) {
      reasons.add('You both like ${shared.take(2).join(' and ')}');
    }
    return reasons;
  }

  @override
  Future<bool> isUsernameAvailable(String username) async {
    await _backend.simulateCall();
    return !_backend.isUsernameTaken(
      username.trim().toLowerCase(),
      exceptUserId: _backend.currentUserId,
    );
  }

  @override
  Future<UserProfile> completeOnboarding(OnboardingData data) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();

    _throwIfInvalid(
      Validators.requiredName(data.firstName, fieldName: 'first name'),
    );
    _throwIfInvalid(
      Validators.requiredName(data.lastName, fieldName: 'last name'),
    );
    _throwIfInvalid(Validators.bio(data.bio));
    if (data.interests.toSet().length < OnboardingCatalog.minInterests) {
      throw const ValidationFailure('Pick at least 3 interests.');
    }
    _requireProgramme(data.universityId, data.programme);
    _requireIntake(data.universityId, data.intake);
    _requireCountry(data.countryCode);
    final venture = data.venture;
    if (venture != null) {
      final errors = venture.errors(now: _backend.clock());
      if (errors.isNotEmpty) {
        throw ValidationFailure(errors.values.first);
      }
    }

    // Everything is checked before anything is stored, so a rejected
    // submission leaves no half-made venture behind.
    if (venture != null) {
      _backend.addVenture(me.id, venture);
    }
    _backend.saveUser(
      me.copyWith(
        firstName: data.firstName.trim(),
        lastName: data.lastName.trim(),
        universityId: data.universityId,
        programme: data.programme,
        intake: data.intake,
        countryCode: data.countryCode.toUpperCase(),
        bio: data.bio.trim(),
        interests: List.unmodifiable(data.interests),
        skills: List.unmodifiable(data.skills),
        onboardingComplete: true,
      ),
    );
    return _backend.profileFor(me.id);
  }

  @override
  Future<UserProfile> updateProfile(ProfileUpdate update) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();

    _throwIfInvalid(
      Validators.requiredName(update.firstName, fieldName: 'first name'),
    );
    _throwIfInvalid(
      Validators.requiredName(update.lastName, fieldName: 'last name'),
    );
    _throwIfInvalid(Validators.bio(update.bio));
    _requireProgramme(update.universityId, update.programme);
    final intake = update.intake;
    if (intake != null) {
      _requireIntake(update.universityId, intake);
    }
    final countryCode = update.countryCode;
    if (countryCode != null) {
      _requireCountry(countryCode);
    }

    final username = update.username.trim().toLowerCase();
    final isUsernameChanging = username != me.username;
    if (isUsernameChanging) {
      _throwIfInvalid(Validators.username(username));
      if (_backend.isUsernameTaken(username, exceptUserId: me.id)) {
        throw const ValidationFailure('That username is already taken.');
      }
    }

    _backend.saveUser(
      me.copyWith(
        username: username,
        // Null leaves the existing history untouched.
        usernameChangeCount: isUsernameChanging
            ? me.usernameChangeCount + 1
            : null,
        lastUsernameChangeAt: isUsernameChanging ? _backend.clock() : null,
        firstName: update.firstName.trim(),
        lastName: update.lastName.trim(),
        universityId: update.universityId,
        programme: update.programme,
        bio: update.bio.trim(),
        links: List.unmodifiable(update.links),
        intake: intake,
        countryCode: countryCode?.toUpperCase(),
      ),
    );
    return _backend.profileFor(me.id);
  }

  @override
  Future<UserProfile> follow(String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final target = _backend.requireUser(userId);
    if (me.id == userId) {
      throw const ValidationFailure("You can't follow yourself.");
    }

    if (_backend.isBlockedEitherWay(me.id, userId)) {
      throw const NotFoundFailure('That profile no longer exists.');
    }
    final added = _backend.following
        .putIfAbsent(me.id, () => <String>{})
        .add(userId);
    if (added) {
      _backend.saveUser(
        target.copyWith(followersCount: target.followersCount + 1),
      );
      _backend.saveUser(me.copyWith(followingCount: me.followingCount + 1));
    }
    return _backend.profileFor(userId);
  }

  @override
  Future<UserProfile> unfollow(String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final target = _backend.requireUser(userId);

    final removed = _backend.following[me.id]?.remove(userId) ?? false;
    if (removed) {
      _backend.saveUser(
        target.copyWith(followersCount: _floor(target.followersCount - 1)),
      );
      _backend.saveUser(
        me.copyWith(followingCount: _floor(me.followingCount - 1)),
      );
    }
    return _backend.profileFor(userId);
  }

  @override
  Future<UserProfile> setAvatar(String mediaId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _backend.saveUser(
      me.copyWith(photoUrl: 'https://picsum.photos/seed/$mediaId/400'),
    );
    return _backend.profileFor(me.id);
  }

  @override
  Future<UserProfile> setProfileColor(int color) async {
    await _backend.simulateCall();
    if (color < 1 || color > 12) {
      throw const ValidationFailure('Pick one of the 12 colours.');
    }
    final me = _backend.requireCurrentUser();
    _backend.saveUser(me.copyWith(profileColor: color));
    return _backend.profileFor(me.id);
  }

  @override
  Future<UserProfile> removeAvatar() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    // copyWith can't clear a field, so rebuild without the photo.
    _backend.users[me.id] = UserProfile(
      id: me.id,
      email: me.email,
      universityId: me.universityId,
      joinedAt: me.joinedAt,
      username: me.username,
      firstName: me.firstName,
      lastName: me.lastName,
      bio: me.bio,
      programme: me.programme,
      location: me.location,
      intake: me.intake,
      countryCode: me.countryCode,
      links: me.links,
      interests: me.interests,
      skills: me.skills,
      followersCount: me.followersCount,
      followingCount: me.followingCount,
      usernameChangeCount: me.usernameChangeCount,
      lastUsernameChangeAt: me.lastUsernameChangeAt,
      onboardingComplete: me.onboardingComplete,
      profileColor: me.profileColor,
      year: me.year,
      venture: me.venture,
    );
    _backend.saveUser(_backend.users[me.id]!);
    return _backend.profileFor(me.id);
  }

  @override
  Future<UserProfile> setInterests(List<String> interests) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final unique = interests.toSet().toList();
    if (unique.length < OnboardingCatalog.minInterests) {
      throw const ValidationFailure('Pick at least 3 interests.');
    }
    _backend.saveUser(me.copyWith(interests: List.unmodifiable(unique)));
    return _backend.profileFor(me.id);
  }

  @override
  Future<ProfileCompleteness> getCompleteness() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final inAClub = _backend.clubs.clubs.any(
      (club) => _backend.clubs.isMember(club.id, me.id),
    );
    final done = {
      ChecklistItem.photo: me.photoUrl != null,
      ChecklistItem.bio: me.bio.trim().isNotEmpty,
      ChecklistItem.interests:
          me.interests.length >= OnboardingCatalog.minInterests,
      ChecklistItem.venture: me.venture != null,
      ChecklistItem.groups: me.intake != null && inAClub,
    };
    if (done.values.every((d) => d)) {
      _backend.checklistDone.add(me.id);
    }
    return ProfileCompleteness(
      done: done,
      hidden: _backend.checklistDone.contains(me.id),
    );
  }

  @override
  Future<UserProfile> saveVenture(ProfileVenture venture) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    final problem = venture.problem;
    if (problem != null) {
      throw ValidationFailure(problem);
    }
    final link = venture.url?.trim() ?? '';
    _backend.saveUser(
      me.copyWith(
        venture: () => ProfileVenture(
          id: me.venture?.id ?? 'pv_${me.id}',
          name: venture.name.trim(),
          oneLiner: venture.oneLiner.trim(),
          stage: venture.stage,
          logoUrl: venture.logoUrl,
          url: link.isEmpty ? null : link,
          lookingFor: venture.lookingFor.trim(),
        ),
      ),
    );
    return _backend.profileFor(me.id);
  }

  @override
  Future<UserProfile> deleteVenture() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _backend.saveUser(me.copyWith(venture: () => null));
    return _backend.profileFor(me.id);
  }

  @override
  Future<List<UserSummary>> previewByInterests(List<String> interests) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    if (interests.isEmpty) {
      return const [];
    }
    return [
      for (final user in _backend.users.values)
        if (user.id != me.id &&
            !_backend.isBlockedEitherWay(me.id, user.id) &&
            user.interests.any(interests.contains))
          user.toSummary(),
    ].take(4).toList();
  }

  @override
  Future<void> block(String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    if (me.id == userId) {
      throw const ValidationFailure("You can't block yourself.");
    }
    _backend.requireUser(userId);
    if (_backend.isFollowing(me.id, userId)) {
      await unfollow(userId);
    }
    if (_backend.isFollowing(userId, me.id)) {
      _backend.following[userId]?.remove(me.id);
      final them = _backend.requireUser(userId);
      final mine = _backend.requireUser(me.id);
      _backend.saveUser(
        them.copyWith(followingCount: _floor(them.followingCount - 1)),
      );
      _backend.saveUser(
        mine.copyWith(followersCount: _floor(mine.followersCount - 1)),
      );
    }
    final list = _backend.blocked.putIfAbsent(me.id, () => []);
    if (!list.contains(userId)) {
      list.add(userId);
    }
  }

  @override
  Future<void> unblock(String userId) async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    _backend.blocked[me.id]?.remove(userId);
  }

  @override
  Future<List<UserSummary>> blockedAccounts() async {
    await _backend.simulateCall();
    final me = _backend.requireCurrentUser();
    return [
      for (final id in (_backend.blocked[me.id] ?? const <String>[]).reversed)
        if (_backend.users[id] case final user?) user.toSummary(),
    ];
  }

  int _floor(int count) => count < 0 ? 0 : count;

  void _throwIfInvalid(String? error) {
    if (error != null) {
      throw ValidationFailure(error);
    }
  }

  void _requireIntake(String universityId, String intakeId) {
    final university = Universities.byId(universityId);
    final intake = Intake.tryParse(intakeId);
    if (university == null ||
        intake == null ||
        !university.intakes(now: _backend.clock()).contains(intake)) {
      throw const ValidationFailure('Choose your intake.');
    }
  }

  void _requireCountry(String countryCode) {
    if (Countries.byCode(countryCode) == null) {
      throw const ValidationFailure('Choose the country you are from.');
    }
  }

  void _requireProgramme(String universityId, String programme) {
    final university = Universities.byId(universityId);
    if (university == null) {
      throw const ValidationFailure('Choose your university.');
    }
    if (!university.programmes.contains(programme)) {
      throw const ValidationFailure('Choose your program of study.');
    }
  }
}
