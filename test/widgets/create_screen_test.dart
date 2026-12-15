import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/compass/data/mock_compass_repository.dart';
import 'package:the_network_app/features/feed/presentation/create_post_cubit.dart';
import 'package:the_network_app/features/feed/presentation/create_screen.dart';
import 'package:the_network_app/features/media/data/mock_media_repository.dart';
import 'package:the_network_app/features/media/domain/media_repository.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/safety/data/mock_safety_repository.dart';

import '../helpers.dart';

void main() {
  late MockBackend backend;
  final now = DateTime(2026, 11, 11, 12);

  Future<void> pumpCreate(WidgetTester tester) async {
    tester.view
      ..physicalSize = const Size(800, 2400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(
          path: '/home',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/create'),
              child: const Text('open'),
            ),
          ),
        ),
        GoRoute(
          path: '/create',
          builder: (context, state) => BlocProvider(
            create: (_) => CreatePostCubit(
              posts: MockPostRepository(backend),
              media: MockMediaRepository(backend),
              safety: MockSafetyRepository(backend),
              compass: MockCompassRepository(backend),
              clock: () => now,
            )..loadIntents(),
            child: CreateScreen(universityName: 'ALU', now: now),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      RepositoryProvider<PhotoPicker>.value(
        value: _FakePicker(),
        child: MaterialApp.router(
          theme: AppTheme.light(),
          routerConfig: router,
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  setUp(() => backend = createBackend(now: now));

  testWidgets('says who sees it and where replies go', (tester) async {
    await pumpCreate(tester);

    expect(find.text('To everyone at ALU'), findsOneWidget);
    // Public comments, on by default (owner decision, 13 November).
    expect(find.byKey(const Key('create-allow-comments')), findsOneWidget);
    expect(find.text('Allow comments'), findsOneWidget);
    expect(find.text('Looking for'), findsOneWidget);
  });

  testWidgets('a tag changes the lead line and placeholder', (tester) async {
    await pumpCreate(tester);

    await tester.tap(find.text('Looking for'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('create-lead')), findsOneWidget);
    expect(find.text('Looking for…'), findsOneWidget);
    expect(
      find.text('A designer for a fintech idea, 5 hours a week'),
      findsOneWidget,
    );
  });

  testWidgets('the counter appears from 250 characters', (tester) async {
    await pumpCreate(tester);

    await tester.enterText(find.byKey(const Key('create-text')), 'a' * 249);
    await tester.pump();
    expect(find.byKey(const Key('create-counter')), findsNothing);

    await tester.enterText(find.byKey(const Key('create-text')), 'a' * 250);
    await tester.pump();
    expect(find.text('250 / 300'), findsOneWidget);
  });

  testWidgets('Going to shows the event fields', (tester) async {
    await pumpCreate(tester);
    expect(find.byKey(const Key('create-event')), findsNothing);

    await tester.ensureVisible(find.text('Going to'));
    await tester.tap(find.text('Going to'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('create-event')), findsOneWidget);
  });

  testWidgets('"you\'re so stupid" shows the nudge instead of posting', (
    tester,
  ) async {
    await pumpCreate(tester);
    final before = backend.posts.length;

    await tester.enterText(
      find.byKey(const Key('create-text')),
      "you're so stupid",
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('create-post')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('create-nudge')), findsOneWidget);
    expect(find.byKey(const Key('nudge-edit')), findsOneWidget);
    expect(find.byKey(const Key('nudge-review')), findsOneWidget);
    expect(backend.posts.length, before);
    // Still on the Create screen.
    expect(find.byKey(const Key('create-text')), findsOneWidget);

    await tester.tap(find.byKey(const Key('nudge-edit')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('create-nudge')), findsNothing);
  });

  testWidgets('Send for review holds the post and says so', (tester) async {
    await pumpCreate(tester);
    await tester.enterText(
      find.byKey(const Key('create-text')),
      "you're so stupid",
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('create-post')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('nudge-review')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text("Held for review. We'll let you know."), findsOneWidget);
    expect(backend.posts.last.status, PostStatus.held);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('Help me write suggests; the draft changes only on Use this', (
    tester,
  ) async {
    await pumpCreate(tester);
    const mine = 'i am  just really looking for a designer!!!';
    await tester.enterText(find.byKey(const Key('create-text')), mine);
    await tester.pump();
    await tester.tap(find.byKey(const Key('create-help-write')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('create-suggestion')), findsOneWidget);
    expect(find.text('I am looking for a designer!'), findsOneWidget);
    TextField field() =>
        tester.widget<TextField>(find.byKey(const Key('create-text')));
    expect(field().controller!.text, mine);

    await tester.tap(find.byKey(const Key('suggestion-use')));
    await tester.pumpAndSettle();
    expect(field().controller!.text, 'I am looking for a designer!');
    expect(find.byKey(const Key('create-suggestion')), findsNothing);
    // Nothing was posted.
    expect(find.byKey(const Key('create-text')), findsOneWidget);
  });

  testWidgets('Post publishes and closes the sheet', (tester) async {
    await pumpCreate(tester);

    await tester.enterText(find.byKey(const Key('create-text')), 'Hello');
    await tester.pump();
    await tester.tap(find.byKey(const Key('create-post')));
    await tester.pumpAndSettle();

    expect(find.text('open'), findsOneWidget);
    expect(backend.posts.last.text, 'Hello');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Allow comments off posts with comments turned off', (
    tester,
  ) async {
    await pumpCreate(tester);

    await tester.enterText(find.byKey(const Key('create-text')), 'Update');
    await tester.ensureVisible(find.byKey(const Key('create-allow-comments')));
    await tester.tap(find.byKey(const Key('create-allow-comments')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('create-post')));
    await tester.pumpAndSettle();

    expect(backend.posts.last.text, 'Update');
    expect(backend.posts.last.commentsOff, isTrue);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a photo is asked for at 1600px, quality 80', (tester) async {
    await pumpCreate(tester);
    final picker =
        tester.element(find.byType(CreateScreen)).read<PhotoPicker>()
            as _FakePicker;

    await tester.tap(find.byKey(const Key('create-photo')));
    await tester.pumpAndSettle();

    expect(picker.asked, [(1600, 80)]);
    expect(find.byTooltip('Remove photo'), findsOneWidget);
  });

  testWidgets('an attached photo can be described; removing it hides that', (
    tester,
  ) async {
    await pumpCreate(tester);
    expect(find.byKey(const Key('create-photo-alt')), findsNothing);

    await tester.tap(find.byKey(const Key('create-photo')));
    await tester.pumpAndSettle();
    expect(find.text('Describe this photo'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byKey(const Key('create-photo-alt')),
        matching: find.byType(TextField),
      ),
      'A poster',
    );
    expect(
      tester
          .element(find.byType(CreateScreen))
          .read<CreatePostCubit>()
          .state
          .photoAlt,
      'A poster',
    );

    await tester.tap(find.byTooltip('Remove photo'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('create-photo-alt')), findsNothing);
  });
}

class _FakePicker implements PhotoPicker {
  final List<(int, int)> asked = [];

  @override
  Future<Uint8List?> pickPhoto({int maxEdge = 2400, int quality = 90}) async {
    asked.add((maxEdge, quality));
    // A 1x1 transparent PNG.
    return Uint8List.fromList(const [
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0x00,
      0x00,
      0x00,
      0x0D,
      0x49,
      0x48,
      0x44,
      0x52,
      0x00,
      0x00,
      0x00,
      0x01,
      0x00,
      0x00,
      0x00,
      0x01,
      0x08,
      0x06,
      0x00,
      0x00,
      0x00,
      0x1F,
      0x15,
      0xC4,
      0x89,
      0x00,
      0x00,
      0x00,
      0x0A,
      0x49,
      0x44,
      0x41,
      0x54,
      0x78,
      0x9C,
      0x63,
      0x00,
      0x01,
      0x00,
      0x00,
      0x05,
      0x00,
      0x01,
      0x0D,
      0x0A,
      0x2D,
      0xB4,
      0x00,
      0x00,
      0x00,
      0x00,
      0x49,
      0x45,
      0x4E,
      0x44,
      0xAE,
      0x42,
      0x60,
      0x82,
    ]);
  }
}
