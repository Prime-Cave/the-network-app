import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/navigation/routes.dart';
import 'package:the_network_app/core/platform/link_sharer.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/auth/data/mock_auth_repository.dart';
import 'package:the_network_app/features/auth/presentation/auth_cubit.dart';
import 'package:the_network_app/features/chat/data/mock_chat_repository.dart';
import 'package:the_network_app/features/chat/domain/chat.dart';
import 'package:the_network_app/features/chat/domain/chat_repository.dart';
import 'package:the_network_app/features/feed/presentation/feed_cubit.dart';
import 'package:the_network_app/features/feed/presentation/home_screen.dart';
import 'package:the_network_app/features/people/data/mock_people_repository.dart';
import 'package:the_network_app/features/people/domain/people_repository.dart';
import 'package:the_network_app/features/people/presentation/intros_cubit.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post_repository.dart';
import 'package:the_network_app/features/posts/presentation/widgets/post_list_sliver.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/profile/domain/profile_repository.dart';

import '../helpers.dart';

void main() {
  late MockBackend backend;
  late _RecordingSharer sharer;

  /// Home inside a router whose other routes just name themselves, so a test
  /// can see where a tap went.
  Future<void> pumpHome(
    WidgetTester tester, {
    int pageSize = 20,
    FeedCubit? cubit,
    bool settle = true,
  }) async {
    // Tall enough for the whole seeded feed, which the test font draws large.
    tester.view
      ..physicalSize = const Size(800, 6000)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final profiles = MockProfileRepository(backend);
    final posts = MockPostRepository(backend, pageSize: pageSize);
    final auth = AuthCubit(
      authRepository: MockAuthRepository(backend),
      profileRepository: profiles,
    )..setSignedIn(backend.profileFor(demoUserId));
    addTearDown(auth.close);

    Widget named(String name) => Scaffold(body: Text('route: $name'));

    final router = GoRouter(
      initialLocation: Routes.home,
      routes: [
        GoRoute(
          path: Routes.home,
          builder: (context, state) => cubit != null
              ? BlocProvider.value(value: cubit, child: const HomeScreen())
              : BlocProvider(
                  create: (context) => FeedCubit(
                    postRepository: posts,
                    profileRepository: profiles,
                  )..load(),
                  child: const HomeScreen(),
                ),
        ),
        GoRoute(
          path: Routes.userPattern,
          builder: (context, state) =>
              named('user ${state.pathParameters['userId']}'),
        ),
        GoRoute(
          path: Routes.directChatPattern,
          builder: (context, state) => named(
            'chat with ${state.pathParameters['userId']} quoting '
            '${(state.extra as SharedPost?)?.id}',
          ),
        ),
        GoRoute(path: Routes.me, builder: (_, _) => named('profile')),
        GoRoute(path: Routes.people, builder: (_, _) => named('people')),
        GoRoute(path: Routes.peopleFind, builder: (_, _) => named('find')),
        GoRoute(path: Routes.chat, builder: (_, _) => named('chats')),
        GoRoute(
          path: Routes.notifications,
          builder: (_, _) => named('notifications'),
        ),
      ],
    );
    addTearDown(router.dispose);

    // Not loaded: these tests are about the feed, not Meet today (see
    // test/widgets/people_screens_test.dart).
    final intros = IntrosCubit(MockPeopleRepository(backend));
    addTearDown(intros.close);

    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<PostRepository>.value(value: posts),
          RepositoryProvider<ProfileRepository>.value(value: profiles),
          RepositoryProvider<ChatRepository>.value(
            value: MockChatRepository(backend),
          ),
          RepositoryProvider<PeopleRepository>.value(
            value: MockPeopleRepository(backend),
          ),
          RepositoryProvider<LinkSharer>.value(value: sharer),
        ],
        child: MultiBlocProvider(
          providers: [
            BlocProvider.value(value: auth),
            BlocProvider.value(value: intros),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light(),
            routerConfig: router,
          ),
        ),
      ),
    );
    if (settle) await tester.pumpAndSettle();
  }

  Finder text(String part) => find.textContaining(part, findRichText: true);

  setUp(() {
    backend = createBackend(now: DateTime(2026, 11, 11, 12));
    sharer = _RecordingSharer();
  });

  testWidgets('your people first, the divider, then More from ALU', (
    tester,
  ) async {
    await pumpHome(tester);

    expect(find.text('Familiar'), findsOneWidget);
    expect(text('capstone sprint'), findsOneWidget);
    expect(text('Hackathon kickoff'), findsOneWidget);
    expect(find.text("You're caught up with your people"), findsOneWidget);
    expect(find.text('More from ALU'), findsOneWidget);
    // Maria is not one of your people, so her post sits below the divider.
    final divider = tester.getTopLeft(find.byKey(const Key('feed-caught-up')));
    final maria = tester.getTopLeft(text('print posters'));
    expect(maria.dy, greaterThan(divider.dy));
  });

  testWidgets('three skeleton cards while loading', (tester) async {
    final cubit = FeedCubit(
      postRepository: MockPostRepository(backend),
      profileRepository: MockProfileRepository(backend),
    );
    addTearDown(cubit.close);
    await pumpHome(tester, cubit: cubit, settle: false);

    expect(find.byType(PostSkeleton), findsNWidgets(3));
  });

  testWidgets('an empty feed points to Find', (tester) async {
    backend.posts.clear();
    await pumpHome(tester);

    expect(
      find.text('Posts from people you meet show up here.'),
      findsOneWidget,
    );
    // The shared dashed card, one line and one button (audit item 24).
    expect(find.byKey(const Key('posts-empty')), findsOneWidget);

    await tester.tap(find.text('Find someone'));
    await tester.pumpAndSettle();

    expect(find.text('route: find'), findsOneWidget);
  });

  testWidgets('tapping an author opens their profile', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.bySemanticsLabel("Open Kenny Larry's profile"));
    await tester.pumpAndSettle();

    expect(find.text('route: user u_kenny'), findsOneWidget);
  });

  testWidgets('tapping your own name opens the Profile tab', (tester) async {
    await pumpHome(tester);
    final me = backend.users[demoUserId]!.toSummary().displayName;

    await tester.tap(find.bySemanticsLabel("Open $me's profile").first);
    await tester.pumpAndSettle();

    expect(find.text('route: profile'), findsOneWidget);
  });

  testWidgets('the bell opens notifications', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byTooltip('Notifications'));
    await tester.pumpAndSettle();

    expect(find.text('route: notifications'), findsOneWidget);
  });

  testWidgets('Reply opens a private chat with the post quoted', (
    tester,
  ) async {
    await pumpHome(tester);

    final kennyPost = find.byKey(const Key('post-p_3'));
    await tester.tap(
      find.descendant(
        of: kennyPost,
        matching: find.byKey(const Key('post-reply')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('route: chat with u_kenny quoting p_3'), findsOneWidget);
  });

  testWidgets('Hide removes the post, and Undo brings it back', (tester) async {
    await pumpHome(tester);
    final kennyPost = find.byKey(const Key('post-p_3'));

    await tester.tap(
      find.descendant(
        of: kennyPost,
        matching: find.byKey(const Key('post-menu')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hide this post'));
    await tester.pumpAndSettle();

    expect(kennyPost, findsNothing);
    expect(find.text('Post hidden'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(kennyPost, findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('Like fills the heart straight away', (tester) async {
    await pumpHome(tester);
    final mariaPost = find.byKey(const Key('post-p_6'));
    final like = find.descendant(
      of: mariaPost,
      matching: find.byKey(const Key('post-like')),
    );

    await tester.tap(like);
    await tester.pump();

    expect(
      find.descendant(of: like, matching: find.byIcon(Icons.favorite_rounded)),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(backend.requirePost('p_6').likedBy, contains(demoUserId));
  });

  testWidgets('Send: pick a chat, add a note, Send to 1', (tester) async {
    await pumpHome(tester);

    await tester.tap(
      find.descendant(
        of: find.byKey(const Key('post-p_6')),
        matching: find.byKey(const Key('post-send')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Copy link'), findsOneWidget);
    await tester.tap(find.byKey(const Key('share-more')));
    expect(sharer.links.single, endsWith('/p/p_6'));

    await tester.tap(find.byKey(const Key('share-target-c:c_kenny')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('share-note')), 'Look!');
    await tester.tap(find.text('Send to 1'));
    await tester.pumpAndSettle();

    expect(find.text('Sent to Kenny'), findsOneWidget);
    expect(find.text('Open chats'), findsOneWidget);
    final shared = backend.chat.messages.where(
      (m) => m.type == MessageType.postShare && m.postId == 'p_6',
    );
    expect(shared.single.text, 'Look!');
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('loads the next page without needing a scroll', (tester) async {
    await pumpHome(tester, pageSize: 1);

    expect(text('Hackathon kickoff'), findsOneWidget);
    expect(text('mock interviews'), findsOneWidget);
    expect(text('print posters'), findsOneWidget);
  });

  testWidgets('a failed load offers a retry', (tester) async {
    backend.offline = true;
    await pumpHome(tester);

    expect(find.text('Try again'), findsOneWidget);

    backend.offline = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(text('capstone sprint'), findsOneWidget);
  });

  Finder inPost(String postId, String key) => find.descendant(
    of: find.byKey(Key('post-$postId')),
    matching: find.byKey(Key(key)),
  );

  testWidgets('Comments: read them, add one, and the count goes up', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(inPost('p_3', 'post-comments'));
    await tester.pumpAndSettle();
    expect(find.text('See you there!'), findsOneWidget);
    expect(find.text('Comments · 1'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('comment-field')), 'On my way');
    await tester.tap(find.byKey(const Key('comment-send')));
    await tester.pumpAndSettle();

    expect(find.text('On my way'), findsOneWidget);
    expect(find.text('Comments · 2'), findsOneWidget);
    expect(
      backend.comments.where((c) => c.postId == 'p_3').map((c) => c.text),
      contains('On my way'),
    );
    // Kenny hears about it, without the comment's text.
    final notice = backend.notifications['u_kenny']!.first;
    expect(notice.payload.toString(), isNot(contains('On my way')));
  });

  testWidgets('a hurtful comment is turned back with the nudge', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(inPost('p_3', 'post-comments'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('comment-field')),
      "you're so stupid",
    );
    await tester.tap(find.byKey(const Key('comment-send')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('comment-nudge')), findsOneWidget);
    expect(backend.comments.where((c) => c.text.contains('stupid')), isEmpty);
  });

  testWidgets('on your post you can delete any comment', (tester) async {
    await pumpHome(tester);

    await tester.tap(inPost('p_2', 'post-comments'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('comment-menu-cm_1')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete comment'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('comment-cm_1')), findsNothing);
    expect(find.text('Comments · 1'), findsOneWidget);
    expect(backend.comments.firstWhere((c) => c.id == 'cm_1').removed, isTrue);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets("you can't delete someone else's comment on their post", (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(inPost('p_3', 'post-comments'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('comment-menu-cm_3')));
    await tester.pumpAndSettle();

    expect(find.text('Delete comment'), findsNothing);
    expect(find.text('Report'), findsOneWidget);
  });

  testWidgets('turn comments off on your post from the ••• menu', (
    tester,
  ) async {
    await pumpHome(tester);

    await tester.tap(inPost('p_2', 'post-menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn off comments'));
    await tester.pumpAndSettle();
    expect(backend.requirePost('p_2').commentsOff, isTrue);
    expect(find.text('Comments turned off'), findsOneWidget);

    await tester.tap(inPost('p_2', 'post-comments'));
    await tester.pumpAndSettle();
    // Existing comments stay; nobody can add more.
    expect(find.byKey(const Key('comment-cm_1')), findsOneWidget);
    expect(find.byKey(const Key('comments-off')), findsOneWidget);
    expect(find.byKey(const Key('comment-field')), findsNothing);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('offline on refresh keeps posts with an Offline strip', (
    tester,
  ) async {
    final cubit = FeedCubit(
      postRepository: MockPostRepository(backend),
      profileRepository: MockProfileRepository(backend),
    );
    addTearDown(cubit.close);
    await tester.runAsync(cubit.load);
    backend.offline = true;
    await tester.runAsync(cubit.load);

    await pumpHome(tester, cubit: cubit);

    expect(find.byKey(const Key('feed-offline')), findsOneWidget);
    expect(text('capstone sprint'), findsOneWidget);
  });
}

class _RecordingSharer implements LinkSharer {
  final List<String> links = [];

  @override
  Future<void> shareLink(String link, {String? text}) async => links.add(link);
}
