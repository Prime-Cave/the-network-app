import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/presentation/profile_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockProfileRepository repository;

  ProfileCubit cubitFor(String userId) {
    final cubit = ProfileCubit(profileRepository: repository, userId: userId);
    addTearDown(cubit.close);
    return cubit;
  }

  setUp(() {
    backend = createBackend();
    repository = MockProfileRepository(backend);
  });

  group('load', () {
    test('shows the profile', () async {
      final cubit = cubitFor('u_shola');

      await cubit.load();

      expect(cubit.state.status, ProfileStatus.loaded);
      expect(cubit.state.profile?.username, 'sholahomes');
      expect(cubit.state.profile?.isFollowedByMe, isFalse);
    });

    test('knows who the signed-in user already follows', () async {
      final cubit = cubitFor('u_kenny');

      await cubit.load();

      expect(cubit.state.profile?.isFollowedByMe, isTrue);
    });

    test('reports a failure when offline', () async {
      backend.offline = true;
      final cubit = cubitFor('u_shola');

      await cubit.load();

      expect(cubit.state.status, ProfileStatus.failure);
      expect(cubit.state.failure, isA<NetworkFailure>());
    });

    test('reports a missing profile', () async {
      final cubit = cubitFor('nobody');

      await cubit.load();

      expect(cubit.state.status, ProfileStatus.failure);
      expect(cubit.state.failure, isA<NotFoundFailure>());
    });

    test('keeps the profile on screen when a refresh fails', () async {
      final cubit = cubitFor('u_shola');
      await cubit.load();
      backend.offline = true;

      await cubit.load();

      expect(cubit.state.status, ProfileStatus.loaded);
      expect(cubit.state.profile, isNotNull);
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
    });
  });

  group('toggleFollow', () {
    test('updates the button and count at once, then confirms', () async {
      final cubit = cubitFor('u_shola');
      await cubit.load();
      final followersBefore = cubit.state.profile!.followersCount;

      final request = cubit.toggleFollow();

      // Optimistic: visible before the request finishes.
      expect(cubit.state.profile!.isFollowedByMe, isTrue);
      expect(cubit.state.profile!.followersCount, followersBefore + 1);
      expect(cubit.state.isFollowBusy, isTrue);

      await request;

      expect(cubit.state.profile!.isFollowedByMe, isTrue);
      expect(cubit.state.profile!.followersCount, followersBefore + 1);
      expect(cubit.state.isFollowBusy, isFalse);
      expect(backend.isFollowing(demoUserId, 'u_shola'), isTrue);
    });

    test('unfollows someone already followed', () async {
      final cubit = cubitFor('u_kenny');
      await cubit.load();
      final followersBefore = cubit.state.profile!.followersCount;

      await cubit.toggleFollow();

      expect(cubit.state.profile!.isFollowedByMe, isFalse);
      expect(cubit.state.profile!.followersCount, followersBefore - 1);
      expect(backend.isFollowing(demoUserId, 'u_kenny'), isFalse);
    });

    test('rolls back and reports the failure when offline', () async {
      final cubit = cubitFor('u_shola');
      await cubit.load();
      final before = cubit.state.profile;
      backend.offline = true;

      await cubit.toggleFollow();

      expect(cubit.state.profile, before);
      expect(cubit.state.isFollowBusy, isFalse);
      expect(cubit.state.actionFailure, isA<NetworkFailure>());
      expect(backend.isFollowing(demoUserId, 'u_shola'), isFalse);
    });
  });

  test(
    "following someone also updates the signed-in user's own profile",
    () async {
      final own = cubitFor(demoUserId);
      await own.load();
      final followingBefore = own.state.profile!.followingCount;

      await repository.follow('u_shola');
      await settle();

      expect(own.state.profile!.followingCount, followingBefore + 1);
    },
  );
}
