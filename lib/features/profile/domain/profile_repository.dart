import 'package:the_network_app/features/profile/domain/profile_completeness.dart';
import 'package:the_network_app/features/profile/domain/profile_inputs.dart';
import 'package:the_network_app/features/profile/domain/profile_venture.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

/// Reads and writes student profiles and the relationships between them.
///
/// Every method throws a `Failure` subtype on error.
abstract interface class ProfileRepository {
  /// Emits a profile every time it changes, whichever screen changed it.
  /// Cubits subscribe to this so that, for example, following someone updates
  /// both their follower count and your own following count.
  Stream<UserProfile> get profileUpdates;

  /// Throws `NotFoundFailure` when either of you has blocked the other.
  Future<UserProfile> getProfile(String userId);

  Future<bool> isUsernameAvailable(String username);

  /// Saves the onboarding answers to the signed-in user's profile and marks
  /// onboarding as complete. The server adds the student to their intake
  /// group, and to their country's group when [OnboardingData.countryCode]
  /// is set.
  Future<UserProfile> completeOnboarding(OnboardingData data);

  Future<UserProfile> updateProfile(ProfileUpdate update);

  /// Returns the followed user's updated profile.
  Future<UserProfile> follow(String userId);

  /// Returns the unfollowed user's updated profile.
  Future<UserProfile> unfollow(String userId);

  /// Makes the uploaded photo [mediaId] the signed-in student's avatar.
  Future<UserProfile> setAvatar(String mediaId);

  Future<UserProfile> removeAvatar();

  /// Sets the signed-in student's profile colour, `person-1` … `person-12`
  /// (spec F8 AC). It fills their banner and avatar fallback.
  Future<UserProfile> setProfileColor(int color);

  /// Replaces the signed-in student's interests. At least 3 (spec F2).
  Future<UserProfile> setInterests(List<String> interests);

  /// The signed-in student's checklist (spec F8.3).
  Future<ProfileCompleteness> getCompleteness();

  /// Creates or replaces the signed-in student's venture (spec F18).
  Future<UserProfile> saveVenture(ProfileVenture venture);

  Future<UserProfile> deleteVenture();

  /// Up to 4 students who like any of [interests] and allow discovery: the
  /// onboarding tray (spec F2).
  Future<List<UserSummary>> previewByInterests(List<String> interests);

  /// Blocks [userId]: neither of you can see the other, and any follows
  /// between you end (spec F13).
  Future<void> block(String userId);

  Future<void> unblock(String userId);

  /// The people the signed-in student has blocked, newest first.
  Future<List<UserSummary>> blockedAccounts();
}
