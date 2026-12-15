import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/feed/presentation/create_post_cubit.dart';
import 'package:the_network_app/features/media/data/mock_media_repository.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/safety/data/mock_safety_repository.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/domain/safety_repository.dart';

import '../../helpers.dart';

/// A safety repository whose word list is empty, so only the server
/// (the mock post repository) can raise the nudge.
class _NoWordList extends MockSafetyRepository {
  _NoWordList(super.backend);

  @override
  Future<WordList> getWordList() async => WordList.empty;
}

class _OfflineWordList extends MockSafetyRepository {
  _OfflineWordList(super.backend);

  @override
  Future<WordList> getWordList() async => throw const NetworkFailure();
}

void main() {
  late MockBackend backend;
  final now = DateTime(2026, 11, 11, 12);

  CreatePostCubit create({SafetyRepository? safety}) {
    final cubit = CreatePostCubit(
      posts: MockPostRepository(backend),
      media: MockMediaRepository(backend),
      safety: safety ?? MockSafetyRepository(backend),
      clock: () => now,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  setUp(() => backend = createBackend(now: now));

  int postCount() => backend.posts.length;

  test('"you\'re so stupid" shows the nudge and posts nothing', () async {
    final before = postCount();
    final cubit = create()..setText("you're so stupid");
    await cubit.submit();

    expect(cubit.state.nudge, NudgeSource.device);
    expect(cubit.state.created, isNull);
    expect(cubit.state.submitting, isFalse);
    expect(postCount(), before);
  });

  test('the server nudges what the phone missed', () async {
    final cubit = create(safety: _NoWordList(backend))
      ..setText("you're so stupid");
    await cubit.submit();

    expect(cubit.state.nudge, NudgeSource.server);
    expect(cubit.state.failure, isNull);
  });

  test('a hurtful photo description is nudged too, on the phone', () async {
    final cubit = create()
      ..setText('Poster for Friday')
      ..setPhoto(Uint8List.fromList([1, 2, 3]))
      ..setPhotoAlt("you're so stupid");
    await cubit.submit();

    expect(cubit.state.nudge, NudgeSource.device);
    expect(cubit.state.created, isNull);
  });

  test('and by the server when the phone misses it', () async {
    final cubit = create(safety: _NoWordList(backend))
      ..setText('Poster for Friday')
      ..setPhoto(Uint8List.fromList([1, 2, 3]))
      ..setPhotoAlt("you're so stupid");
    await cubit.submit();

    expect(cubit.state.nudge, NudgeSource.server);
  });

  test('without the word list (offline) the server still checks', () async {
    final cubit = create(safety: _OfflineWordList(backend))
      ..setText('what an idiot');
    await cubit.submit();
    expect(cubit.state.nudge, NudgeSource.server);
  });

  test('Edit post closes the nudge and logs "edited"', () async {
    final cubit = create()..setText("you're so stupid");
    await cubit.submit();
    cubit.editAfterNudge();

    expect(cubit.state.nudge, isNull);
    expect(backend.safety.nudges, [(NudgeOutcome.edited, NudgeSource.device)]);
  });

  test('typing after the nudge counts as editing', () async {
    final cubit = create()..setText("you're so stupid");
    await cubit.submit();
    cubit.setText("you're so kind");

    expect(cubit.state.nudge, isNull);
    expect(backend.safety.nudges.single.$1, NudgeOutcome.edited);
    await cubit.submit();
    expect(cubit.state.created!.held, isFalse);
  });

  test('Send for review holds the post and queues it for moderators', () async {
    final cubit = create(safety: _NoWordList(backend))
      ..setText("you're so stupid");
    await cubit.submit();
    await cubit.sendForReview();

    final created = cubit.state.created!;
    expect(created.held, isTrue);
    expect(created.post.status, PostStatus.held);
    expect(backend.safety.nudges.single, (
      NudgeOutcome.sentForReview,
      NudgeSource.server,
    ));
    final queued = backend.safety.reports.last;
    expect(queued.reason, QueueReason.heldPost);
    expect(queued.targetId, created.post.id);
    // Never in anyone's feed until approved.
    backend.currentUserId = 'u_kenny';
    final feed = await MockPostRepository(backend).getFeed();
    expect(feed.items.map((p) => p.id), isNot(contains(created.post.id)));
  });

  test('leaving with the nudge open logs "abandoned"', () async {
    final cubit = create()..setText("you're so stupid");
    await cubit.submit();
    cubit.abandon();
    expect(backend.safety.nudges.single.$1, NudgeOutcome.abandoned);
  });

  test('leaving without a nudge logs nothing', () async {
    create()
      ..setText('hello')
      ..abandon();
    expect(backend.safety.nudges, isEmpty);
  });

  test('event titles are checked too', () async {
    final cubit = create();
    await cubit.loadIntents();
    cubit
      ..toggleIntent(cubit.state.intents.firstWhere((i) => i.takesEvent))
      ..setText('Come along')
      ..setEventTitle('Roast the idiot night')
      ..setEventStartsAt(now.add(const Duration(days: 2)))
      ..setEventPlace('Hall A');
    await cubit.submit();
    expect(cubit.state.nudge, NudgeSource.device);
  });
}
