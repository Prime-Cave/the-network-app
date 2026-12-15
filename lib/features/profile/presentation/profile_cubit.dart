import 'dart:async';
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_completeness.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

enum ProfileStatus { loading, loaded, failure }

class ProfileState extends Equatable {
  const ProfileState({
    this.status = ProfileStatus.loading,
    this.profile,
    this.failure,
    this.isFollowBusy = false,
    this.actionFailure,
    this.completeness,
    this.blocked = false,
    this.isPhotoBusy = false,
  });

  final ProfileStatus status;
  final UserProfile? profile;

  /// Why the first load failed. Only set when there is no profile to show.
  final Failure? failure;

  final bool isFollowBusy;

  /// A failed follow, unfollow or refresh while a profile is on screen.
  /// Shown once as a snackbar.
  final Failure? actionFailure;

  /// The checklist, on your own profile only (spec F8.3).
  final ProfileCompleteness? completeness;

  /// True once you've blocked this student: the screen closes.
  final bool blocked;

  /// A new profile photo is uploading.
  final bool isPhotoBusy;

  ProfileState copyWith({
    ProfileStatus? status,
    UserProfile? profile,
    Failure? Function()? failure,
    bool? isFollowBusy,
    Failure? Function()? actionFailure,
    ProfileCompleteness? completeness,
    bool? blocked,
    bool? isPhotoBusy,
  }) {
    return ProfileState(
      status: status ?? this.status,
      profile: profile ?? this.profile,
      failure: failure != null ? failure() : this.failure,
      isFollowBusy: isFollowBusy ?? this.isFollowBusy,
      actionFailure: actionFailure != null
          ? actionFailure()
          : this.actionFailure,
      completeness: completeness ?? this.completeness,
      blocked: blocked ?? this.blocked,
      isPhotoBusy: isPhotoBusy ?? this.isPhotoBusy,
    );
  }

  @override
  List<Object?> get props => [
    status,
    profile,
    failure,
    isFollowBusy,
    actionFailure,
    completeness,
    blocked,
    isPhotoBusy,
  ];
}

/// Loads one profile and handles following and blocking it. On your own
/// profile ([isSelf]) it also loads the checklist.
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit({
    required ProfileRepository profileRepository,
    required this.userId,
    this.isSelf = false,
    MediaRepository? mediaRepository,
  }) : _profileRepository = profileRepository,
       _mediaRepository = mediaRepository,
       super(const ProfileState()) {
    _subscription = _profileRepository.profileUpdates.listen(_onUpdated);
  }

  final String userId;
  final bool isSelf;
  final ProfileRepository _profileRepository;
  final MediaRepository? _mediaRepository;
  late final StreamSubscription<UserProfile> _subscription;

  Future<void> load() async {
    final hadProfile = state.profile != null;
    if (!hadProfile) {
      emit(state.copyWith(status: ProfileStatus.loading, failure: () => null));
    }
    try {
      final profile = await _profileRepository.getProfile(userId);
      final completeness = isSelf ? await _completenessOrNull() : null;
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          status: ProfileStatus.loaded,
          profile: profile,
          completeness: completeness,
          failure: () => null,
          actionFailure: () => null,
        ),
      );
    } catch (error) {
      if (isClosed) {
        return;
      }
      final failure = asFailure(error);
      // A failed refresh keeps the profile that is already on screen.
      emit(
        state.profile != null
            ? state.copyWith(actionFailure: () => failure)
            : state.copyWith(
                status: ProfileStatus.failure,
                failure: () => failure,
              ),
      );
    }
  }

  /// Follows or unfollows, updating the button and count immediately and
  /// rolling back if the request fails.
  Future<void> toggleFollow() async {
    final before = state.profile;
    if (before == null || state.isFollowBusy) {
      return;
    }
    final wasFollowing = before.isFollowedByMe;
    final followers = before.followersCount + (wasFollowing ? -1 : 1);

    emit(
      state.copyWith(
        isFollowBusy: true,
        actionFailure: () => null,
        profile: before.copyWith(
          isFollowedByMe: !wasFollowing,
          followersCount: followers < 0 ? 0 : followers,
        ),
      ),
    );
    try {
      final updated = wasFollowing
          ? await _profileRepository.unfollow(userId)
          : await _profileRepository.follow(userId);
      if (isClosed) {
        return;
      }
      emit(state.copyWith(profile: updated, isFollowBusy: false));
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          profile: before,
          isFollowBusy: false,
          actionFailure: () => asFailure(error),
        ),
      );
    }
  }

  /// Blocks this student. On success [ProfileState.blocked] turns true and
  /// the screen goes back; they can't see each other any more.
  Future<void> block() async {
    if (isSelf || state.blocked) {
      return;
    }
    try {
      await _profileRepository.block(userId);
      if (!isClosed) {
        emit(state.copyWith(blocked: true));
      }
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(actionFailure: () => asFailure(error)));
      }
    }
  }

  /// Uploads [bytes] and makes it your profile photo.
  Future<void> changePhoto(Uint8List bytes) async {
    final media = _mediaRepository;
    if (!isSelf || media == null || state.isPhotoBusy) {
      return;
    }
    emit(state.copyWith(isPhotoBusy: true, actionFailure: () => null));
    try {
      final mediaId = await media.uploadPhoto(bytes);
      final profile = await _profileRepository.setAvatar(mediaId);
      final completeness = await _completenessOrNull();
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          profile: profile,
          completeness: completeness,
          isPhotoBusy: false,
        ),
      );
    } catch (error) {
      if (isClosed) {
        return;
      }
      emit(
        state.copyWith(
          isPhotoBusy: false,
          actionFailure: () => asFailure(error),
        ),
      );
    }
  }

  /// Your profile colour (banner and avatar fallback).
  Future<void> setProfileColor(int color) async {
    if (!isSelf) return;
    try {
      final profile = await _profileRepository.setProfileColor(color);
      if (!isClosed) emit(state.copyWith(profile: profile));
    } catch (error) {
      if (!isClosed) {
        emit(state.copyWith(actionFailure: () => asFailure(error)));
      }
    }
  }

  /// The checklist is a nice-to-have: if it can't load, the profile still
  /// shows, without it.
  Future<ProfileCompleteness?> _completenessOrNull() async {
    try {
      return await _profileRepository.getCompleteness();
    } on Failure {
      return null;
    }
  }

  Future<void> _onUpdated(UserProfile profile) async {
    if (profile.id == userId && state.profile != null) {
      emit(state.copyWith(profile: profile));
      if (isSelf) {
        final completeness = await _completenessOrNull();
        if (completeness != null && !isClosed) {
          emit(state.copyWith(completeness: completeness));
        }
      }
    }
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
