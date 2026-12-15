import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/config/app_config.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/feed/presentation/create_post_cubit.dart';
import 'package:the_network_app/features/media/data/mock_media_repository.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  final now = DateTime(2026, 11, 11, 12);

  CreatePostCubit create() {
    final cubit = CreatePostCubit(
      posts: MockPostRepository(backend),
      media: MockMediaRepository(backend),
      clock: () => now,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  setUp(() => backend = createBackend(now: now));

  test('loads the intent tags from the server, in order', () async {
    final cubit = create();
    await cubit.loadIntents();

    expect(cubit.state.intentsStatus, IntentsStatus.loaded);
    expect(cubit.state.intents.first.label, 'Looking for');
    expect(cubit.state.intents, hasLength(12));
  });

  test('tapping a tag picks it; tapping it again clears it', () async {
    final cubit = create();
    await cubit.loadIntents();
    final lookingFor = cubit.state.intents.first;

    cubit.toggleIntent(lookingFor);
    expect(cubit.state.intent, lookingFor);
    expect(cubit.state.intent!.lead, 'Looking for…');

    cubit.toggleIntent(lookingFor);
    expect(cubit.state.intent, isNull);
  });

  test('Post is off until there is text or a photo', () async {
    final cubit = create();
    expect(cubit.state.canPost, isFalse);
    cubit.setText('  ');
    expect(cubit.state.canPost, isFalse);
    cubit.setPhoto(Uint8List.fromList([1, 2, 3]));
    expect(cubit.state.canPost, isTrue);
  });

  test('over 300 characters says why instead of posting', () async {
    final cubit = create();
    cubit.setText('a' * (AppConfig.postMaxLength + 1));

    await cubit.submit();

    expect(cubit.state.problem, contains('300'));
    expect(cubit.state.created, isNull);
  });

  test('Going to asks for the event, then posts it', () async {
    final cubit = create();
    await cubit.loadIntents();
    cubit
      ..toggleIntent(cubit.state.intents.firstWhere((i) => i.id == 'going_to'))
      ..setText('Who else is coming?');
    expect(cubit.state.showsEvent, isTrue);

    await cubit.submit();
    expect(cubit.state.problem, isNotNull);

    cubit
      ..setEventTitle('Debate night')
      ..setEventPlace('Hall A')
      ..setEventStartsAt(now.add(const Duration(days: 2)));
    await cubit.submit();

    final post = cubit.state.created!.post;
    expect(post.event?.title, 'Debate night');
    expect(post.event?.going, isTrue);
    expect(post.intent?.id, 'going_to');
  });

  test('uploads the photo, then posts with it', () async {
    final cubit = create();
    cubit
      ..setText('New poster')
      ..setPhoto(Uint8List.fromList([1, 2, 3]));

    await cubit.submit();

    expect(cubit.state.created!.post.photo, isNotNull);
    expect(cubit.state.created!.post.photo!.alt, isNull);
    expect(cubit.state.submitting, isFalse);
  });

  test('posts the photo description; removing the photo clears it', () async {
    final cubit = create();
    cubit
      ..setText('New poster')
      ..setPhoto(Uint8List.fromList([1, 2, 3]))
      ..setPhotoAlt('Old text')
      ..removePhoto();
    expect(cubit.state.photoAlt, '');

    cubit
      ..setPhoto(Uint8List.fromList([4, 5, 6]))
      ..setPhotoAlt(' A hand-drawn poster ');
    await cubit.submit();

    expect(cubit.state.created!.post.photo!.alt, 'A hand-drawn poster');
  });

  test('offline keeps the draft and says why', () async {
    final cubit = create();
    cubit.setText('Hello');
    backend.offline = true;

    await cubit.submit();

    expect(cubit.state.created, isNull);
    expect(cubit.state.failure, isNotNull);
    expect(cubit.state.text, 'Hello');
  });

  test('photos are scaled to 1600px at quality 80 (spec F4)', () {
    expect(CreatePostCubit.photoMaxEdge, 1600);
    expect(CreatePostCubit.photoQuality, 80);
  });
}
