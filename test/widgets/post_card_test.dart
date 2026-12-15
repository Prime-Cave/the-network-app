import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/theme/app_theme.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/posts/presentation/widgets/post_card.dart';
import 'package:the_network_app/features/profile/domain/user_summary.dart';

void main() {
  final now = DateTime(2026, 11, 11, 12);
  final post = Post(
    id: 'p_1',
    author: const UserSummary(
      id: 'u_kenny',
      username: 'kenny_larry',
      displayName: 'Kenny Larry',
    ),
    text: 'Sprint done. #kickstart',
    createdAt: DateTime(2026, 11, 11, 9),
    intent: const PostIntent(id: 'win', label: 'Win'),
    likeCount: 2600,
  );

  Future<void> pumpCard(
    WidgetTester tester,
    Post post, {
    VoidCallback? onLike,
    VoidCallback? onReply,
    VoidCallback? onSend,
    VoidCallback? onGoing,
    ValueChanged<PostMenuAction>? onMenu,
    VoidCallback? onOpenAuthor,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PostCard(
              post: post,
              now: now,
              onLike: onLike ?? () {},
              onReply: onReply,
              onSend: onSend,
              onGoing: onGoing,
              onMenu: onMenu,
              onOpenAuthor: onOpenAuthor,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('shows author, handle and age, intent badge and text', (
    tester,
  ) async {
    await pumpCard(tester, post);

    expect(find.text('Kenny Larry'), findsOneWidget);
    expect(find.text('@kenny_larry · 3 hrs ago'), findsOneWidget);
    expect(find.text('Win'), findsOneWidget);
    // The hashtag is styled text inside the post, with nothing to tap until
    // hashtag search exists.
    expect(
      find.text('Sprint done. #kickstart', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('2.6k'), findsOneWidget);
  });

  testWidgets('Like, Reply and Send call back', (tester) async {
    var liked = 0;
    var replied = 0;
    var sent = 0;
    await pumpCard(
      tester,
      post,
      onLike: () => liked++,
      onReply: () => replied++,
      onSend: () => sent++,
    );

    await tester.tap(find.byKey(const Key('post-like')));
    await tester.tap(find.byKey(const Key('post-reply')));
    await tester.tap(find.byKey(const Key('post-send')));

    expect([liked, replied, sent], [1, 1, 1]);
  });

  testWidgets('a liked post shows a filled heart', (tester) async {
    await pumpCard(tester, post.copyWith(liked: true, likeCount: 2601));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.favorite_rounded), findsOneWidget);
    expect(find.bySemanticsLabel('Unlike'), findsOneWidget);
  });

  testWidgets('the menu offers Hide, Block and Copy link', (tester) async {
    PostMenuAction? chosen;
    await pumpCard(tester, post, onMenu: (a) => chosen = a);

    await tester.tap(find.byKey(const Key('post-menu')));
    await tester.pumpAndSettle();

    expect(find.text('Hide this post'), findsOneWidget);
    expect(find.text('Block @kenny_larry'), findsOneWidget);
    expect(find.text('Copy link'), findsOneWidget);
    expect(find.text('Delete post'), findsNothing);

    await tester.tap(find.text('Hide this post'));
    await tester.pumpAndSettle();
    expect(chosen, PostMenuAction.hide);
  });

  testWidgets('the menu offers Report on other people\'s posts', (
    tester,
  ) async {
    PostMenuAction? chosen;
    await pumpCard(tester, post, onMenu: (a) => chosen = a);

    await tester.tap(find.byKey(const Key('post-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Report'));
    await tester.pumpAndSettle();
    expect(chosen, PostMenuAction.report);
  });

  testWidgets('your own post offers Delete instead', (tester) async {
    final mine = Post(
      id: 'p_9',
      author: post.author,
      text: 'Mine',
      createdAt: post.createdAt,
      mine: true,
    );
    await pumpCard(tester, mine, onMenu: (_) {});

    await tester.tap(find.byKey(const Key('post-menu')));
    await tester.pumpAndSettle();

    expect(find.text('Delete post'), findsOneWidget);
    expect(find.text('Hide this post'), findsNothing);
    expect(find.text('Report'), findsNothing);
  });

  testWidgets('a held post says so and cannot be sent', (tester) async {
    final held = Post(
      id: 'p_9',
      author: post.author,
      text: 'Under review',
      createdAt: post.createdAt,
      mine: true,
      status: PostStatus.held,
    );
    await pumpCard(tester, held, onSend: () {});

    expect(find.text("Held for review. We'll let you know."), findsOneWidget);
    expect(find.byKey(const Key('post-send')), findsNothing);
  });

  testWidgets('an event post shows the event and a Going button', (
    tester,
  ) async {
    var going = 0;
    final withEvent = post.copyWith(
      event: PostEvent(
        id: 'e1',
        title: 'Debate night',
        startsAt: DateTime(2026, 11, 12, 18),
        place: 'Hall A',
        goingCount: 4,
      ),
    );
    await pumpCard(tester, withEvent, onGoing: () => going++);

    expect(find.text('Debate night'), findsOneWidget);
    expect(find.text('4 going'), findsOneWidget);

    await tester.tap(find.byKey(const Key('post-going')));
    expect(going, 1);
  });

  testWidgets('tapping the author opens their profile', (tester) async {
    var opened = 0;
    await pumpCard(tester, post, onOpenAuthor: () => opened++);

    await tester.tap(find.bySemanticsLabel("Open Kenny Larry's profile"));

    expect(opened, 1);
  });

  testWidgets('a photo is labelled with its description (WCAG 1.1.1)', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpCard(
      tester,
      Post(
        id: 'p_2',
        author: post.author,
        text: 'Poster',
        createdAt: post.createdAt,
        photo: const PostPhoto(
          url: '',
          thumbUrl: '',
          alt: 'A hand-drawn poster for debate night',
        ),
      ),
    );
    expect(
      find.bySemanticsLabel('A hand-drawn poster for debate night'),
      findsOneWidget,
    );
    handle.dispose();
  });

  testWidgets('a screen reader can open the photo full screen', (tester) async {
    final handle = tester.ensureSemantics();
    var opened = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: PostCard(
              post: Post(
                id: 'p_4',
                author: post.author,
                text: 'Poster',
                createdAt: post.createdAt,
                photo: const PostPhoto(url: '', thumbUrl: '', alt: 'A poster'),
              ),
              now: now,
              onLike: () {},
              onOpenPhoto: () => opened++,
            ),
          ),
        ),
      ),
    );
    final node = tester.getSemantics(find.bySemanticsLabel('A poster'));
    expect(node.getSemanticsData().hasAction(SemanticsAction.tap), isTrue);
    tester.semantics.tap(find.semantics.byLabel('A poster'));
    expect(opened, 1);
    handle.dispose();
  });

  testWidgets('a photo without a description says who shared it', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await pumpCard(
      tester,
      Post(
        id: 'p_3',
        author: post.author,
        text: 'Poster',
        createdAt: post.createdAt,
        photo: const PostPhoto(url: '', thumbUrl: ''),
      ),
    );
    expect(
      find.bySemanticsLabel('Photo shared by Kenny Larry'),
      findsOneWidget,
    );
    handle.dispose();
  });
}
