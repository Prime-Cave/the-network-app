import 'dart:async';

import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/posts/presentation/post_list_cubit.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

/// The Home feed (spec F3): your people (you, people you follow, people in
/// your groups) newest first, then More from ALU, one page at a time.
class FeedCubit extends PostsCubit {
  FeedCubit({
    required PostRepository postRepository,
    required ProfileRepository profileRepository,
  }) : super(postRepository) {
    _profileSubscription = profileRepository.profileUpdates.listen(
      _onProfileUpdated,
    );
  }

  late final StreamSubscription<UserProfile> _profileSubscription;
  bool _refreshQueued = false;

  @override
  Future<FeedPage> fetchPage(String? cursor) {
    return postRepository.getFeed(cursor: cursor);
  }

  /// Following or unfollowing someone changes whose posts belong here, and a
  /// profile edit changes how its author is shown, so the feed refreshes in
  /// place. One action can update several profiles at once (a follow changes
  /// both people's counts), so those updates share a single refresh.
  void _onProfileUpdated(UserProfile profile) {
    if (state.status != PostListStatus.loaded || _refreshQueued) {
      return;
    }
    _refreshQueued = true;
    unawaited(
      Future<void>(() async {
        _refreshQueued = false;
        if (!isClosed) {
          await load();
        }
      }),
    );
  }

  @override
  Future<void> close() async {
    await _profileSubscription.cancel();
    return super.close();
  }
}
