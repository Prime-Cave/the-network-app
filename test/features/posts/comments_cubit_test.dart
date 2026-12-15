import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/notifications/domain/app_notification.dart';
import 'package:the_network_app/features/notifications/domain/notification_presentation.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/presentation/comments_cubit.dart';
import 'package:the_network_app/features/safety/data/mock_safety_repository.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockPostRepository posts;

  CommentsCubit create(String postId) {
    final cubit = CommentsCubit(posts: posts, postId: postId);
    addTearDown(cubit.close);
    return cubit;
  }

  setUp(() {
    backend = createBackend(now: DateTime(2026, 11, 13, 12));
    posts = MockPostRepository(backend);
  });

  test('loads oldest first with the count', () async {
    final cubit = create('p_2');
    await cubit.load();

    expect(cubit.state.status, CommentsStatus.ready);
    expect(cubit.state.items.map((c) => c.id), ['cm_1', 'cm_2']);
    expect(cubit.state.commentCount, 2);
    // The demo account wrote p_2, so it can delete both.
    expect(cubit.state.items.every((c) => c.canDelete), isTrue);
  });

  test('hides comments from people blocked either way', () async {
    backend.blocked[MockBackend.demoUserId] = ['u_maria'];
    final cubit = create('p_2');
    await cubit.load();

    expect(cubit.state.items.map((c) => c.id), ['cm_1']);
  });

  test('an empty or too-long draft is caught before sending', () async {
    final cubit = create('p_6');
    await cubit.load();

    expect(await cubit.send('   '), isFalse);
    expect(cubit.state.problem, 'Write something first.');
    expect(await cubit.send('x' * 501), isFalse);
    expect(backend.comments.where((c) => c.postId == 'p_6'), isEmpty);
  });

  test('a flagged comment gets the nudge and is not saved', () async {
    final cubit = create('p_6');
    await cubit.load();

    expect(await cubit.send('you are trash'), isFalse);
    expect(cubit.state.nudge, isNotNull);
    expect(backend.comments.where((c) => c.postId == 'p_6'), isEmpty);

    cubit.draftChanged();
    expect(cubit.state.nudge, isNull);
  });

  test('comments off: no new ones, and the state says so', () async {
    backend.requirePost('p_6').commentsOff = true;
    final cubit = create('p_6');
    await cubit.load();

    expect(cubit.state.commentsOff, isTrue);
    expect(await cubit.send('Hello'), isFalse);
    expect(backend.comments.where((c) => c.postId == 'p_6'), isEmpty);
  });

  test('notifications batch per post and never carry the text', () async {
    // Kenny and Maria comment on the demo account's post p_1.
    backend.currentUserId = 'u_kenny';
    await posts.addComment('p_1', 'Well done');
    backend.currentUserId = 'u_maria';
    await posts.addComment('p_1', 'Congrats!');

    final rows = backend.notifications[MockBackend.demoUserId]!
        .where((n) => n.type == NotificationType.comment)
        .toList();
    expect(rows, hasLength(1));
    expect(
      notificationMessage(rows.single),
      'Maria and 1 other commented on your post.',
    );
    expect(rows.single.payload.toString(), isNot(contains('Congrats')));
  });

  test('a reported comment leaves the list for the reporter', () async {
    final cubit = create('p_3');
    await cubit.load();
    final safety = MockSafetyRepository(backend);

    await safety.report(
      const ReportRequest(
        target: ReportTarget.comment,
        targetId: 'cm_3',
        reason: ReportReason.spam,
      ),
    );
    cubit.hide('cm_3');

    expect(cubit.state.items, isEmpty);
    expect(
      backend.safety.reports.where((r) => r.targetType == 'comment'),
      hasLength(1),
    );
  });

  test("you can't report your own comment", () async {
    backend.currentUserId = 'u_shola';
    final safety = MockSafetyRepository(backend);
    await expectLater(
      safety.report(
        const ReportRequest(
          target: ReportTarget.comment,
          targetId: 'cm_3',
          reason: ReportReason.spam,
        ),
      ),
      throwsA(anything),
    );
  });
}
