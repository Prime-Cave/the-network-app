import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/data/mock_safety_store.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/feedback/data/mock_feedback_repository.dart';
import 'package:the_network_app/features/feedback/domain/feedback.dart';
import 'package:the_network_app/features/moderation/data/live_moderation_repository.dart';
import 'package:the_network_app/features/moderation/data/mock_moderation_repository.dart';
import 'package:the_network_app/features/moderation/domain/moderation.dart';
import 'package:the_network_app/features/moderation/presentation/moderation_cubits.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';

import '../../fake_server.dart';
import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockModerationRepository moderation;
  final now = DateTime(2026, 11, 13, 9);

  void signInAs(String id, {UserRole role = UserRole.student}) {
    backend
      ..currentUserId = id
      ..users[id] = backend.users[id]!.copyWith(role: role);
  }

  MockReport addReport(
    QueueReason reason, {
    String targetType = 'post',
    String targetId = 'p_x',
    String? ownerId = 'u_shola',
    Duration age = const Duration(hours: 1),
  }) {
    final store = backend.safety;
    final report = MockReport(
      id: store.nextReportId(),
      reporterId: 'u_maria',
      targetType: targetType,
      targetId: targetId,
      ownerId: ownerId,
      reason: reason,
      createdAt: now.subtract(age),
    );
    store.reports.add(report);
    return report;
  }

  setUp(() {
    backend = createBackend(now: now);
    moderation = MockModerationRepository(backend);
  });

  group('access', () {
    test('students get Not found, as if the screens did not exist', () async {
      await expectLater(moderation.queue(), throwsA(isA<NotFoundFailure>()));
      await expectLater(moderation.stats(), throwsA(isA<NotFoundFailure>()));
      await expectLater(moderation.feedback(), throwsA(isA<NotFoundFailure>()));
    });

    test('nobody reviews a report about themselves', () async {
      signInAs(demoUserId, role: UserRole.moderator);
      final report = addReport(QueueReason.bullying, ownerId: demoUserId);
      await expectLater(
        moderation.detail(report.id),
        throwsA(isA<ValidationFailure>()),
      );
      await expectLater(
        moderation.act(report.id, ModeratorAction.dismiss),
        throwsA(isA<ValidationFailure>()),
      );
    });
  });

  group('queue', () {
    setUp(() => signInAs(demoUserId, role: UserRole.moderator));

    test('bullying comes before an older spam report', () async {
      backend.safety.reports.clear();
      addReport(QueueReason.spam, age: const Duration(days: 3));
      addReport(QueueReason.hate, age: const Duration(days: 2));
      addReport(QueueReason.bullying);
      final page = await moderation.queue();
      expect(page.items.map((r) => r.reason), [
        QueueReason.bullying,
        QueueReason.hate,
        QueueReason.spam,
      ]);
    });

    test(
      'more reports on the same thing come first within a priority',
      () async {
        backend.safety.reports.clear();
        addReport(
          QueueReason.spam,
          targetId: 'p_a',
          age: const Duration(days: 1),
        );
        addReport(QueueReason.spam, targetId: 'p_b');
        addReport(QueueReason.other, targetId: 'p_b');
        final page = await moderation.queue();
        expect(page.items.first.targetId, 'p_b');
        expect(page.items.first.targetReportCount, 2);
      },
    );

    test('opening a report marks it in review and starts the clock', () async {
      final report = addReport(QueueReason.bullying);
      await moderation.detail(report.id);
      expect(report.state, ReportState.inReview);
      expect(report.reviewedAt, now);
      final stats = await moderation.stats();
      expect(stats.first.priority, 0);
      expect(stats.first.reviewed, 1);
      expect(stats.first.withinTarget, 1);
    });

    test('closed reports leave the open queue', () async {
      final report = addReport(QueueReason.spam);
      await moderation.act(report.id, ModeratorAction.dismiss);
      final open = await moderation.queue();
      final closed = await moderation.queue(closed: true);
      expect(open.items.map((r) => r.id), isNot(contains(report.id)));
      expect(closed.items.map((r) => r.id), contains(report.id));
      expect(report.state, ReportState.dismissed);
    });
  });

  group('strike policy', () {
    setUp(() => signInAs(demoUserId, role: UserRole.moderator));

    Future<ActionResult> removeBullying(String postId) => moderation.act(
      addReport(QueueReason.bullying, targetId: postId).id,
      ModeratorAction.removeContent,
    );

    test('bullying: warn, then restrict 7 days, then suspend', () async {
      expect((await removeBullying('p_1')).consequence, 'warn');
      expect((await removeBullying('p_2')).consequence, 'restrict');
      expect((await removeBullying('p_3')).consequence, 'suspend');
      final logged = backend.safety.actions.map((a) => a.action).toList();
      expect(logged, contains(ModeratorAction.escalate));
      final restrict = backend.safety.actions.firstWhere(
        (a) => a.action == ModeratorAction.restrict,
      );
      expect(restrict.durationDays, 7);
    });

    test('threats suspend at once and go to Student Support', () async {
      final result = await moderation.act(
        addReport(QueueReason.threats).id,
        ModeratorAction.removeContent,
      );
      expect(result.consequence, 'suspend');
      expect(
        backend.safety.actions.map((a) => a.action),
        containsAll([ModeratorAction.suspend, ModeratorAction.escalate]),
      );
    });

    test('one action closes every open report on the same thing', () async {
      addReport(QueueReason.spam, targetId: 'p_9');
      final result = await moderation.act(
        addReport(QueueReason.bullying, targetId: 'p_9').id,
        ModeratorAction.removeContent,
      );
      expect(result.resolved, 2);
    });

    test('restrict and suspend need a number of days', () async {
      final report = addReport(QueueReason.bullying);
      await expectLater(
        moderation.act(report.id, ModeratorAction.restrict),
        throwsA(isA<ValidationFailure>()),
      );
      final result = await moderation.act(
        report.id,
        ModeratorAction.restrict,
        durationDays: 1,
      );
      expect(result.consequence, 'restrict');
    });
  });

  group('held posts', () {
    test('approving publishes it into feeds; dismiss is not offered', () async {
      signInAs('u_kenny');
      final created = await MockPostRepository(backend).createPost(
        const NewPost(text: "you're so stupid", sendForReview: true),
      );
      expect(created.held, isTrue);

      signInAs(demoUserId, role: UserRole.moderator);
      final held = backend.safety.reports.last;
      final page = await moderation.queue();
      final row = page.items.firstWhere((r) => r.id == held.id);
      expect(actionsFor(row), [
        ModeratorAction.approve,
        ModeratorAction.removeContent,
      ]);
      await expectLater(
        moderation.act(held.id, ModeratorAction.dismiss),
        throwsA(isA<ValidationFailure>()),
      );

      final result = await moderation.act(held.id, ModeratorAction.approve);
      expect(result.consequence, 'none');
      final feed = await MockPostRepository(backend).getFeed();
      expect(feed.items.map((p) => p.id), contains(created.post.id));
    });

    test('removing a held post gives no strike', () async {
      signInAs(demoUserId, role: UserRole.moderator);
      final report = addReport(QueueReason.heldPost);
      final result = await moderation.act(
        report.id,
        ModeratorAction.removeContent,
      );
      expect(result.consequence, 'none');
      expect(backend.safety.strikes['u_shola'], isNull);
    });
  });

  group('feedback inbox', () {
    Future<void> seedFeedback() async {
      final send = MockFeedbackRepository(backend).send;
      await send(const NewFeedback(type: FeedbackType.bug, text: 'It broke'));
      await send(
        const NewFeedback(type: FeedbackType.report, text: 'Someone is mean'),
      );
    }

    test('moderators (Student Support) see Report feedback', () async {
      await seedFeedback();
      signInAs(demoUserId, role: UserRole.moderator);
      final inbox = await moderation.feedback();
      expect(
        inbox.items.map((f) => f.item.type),
        containsAll([FeedbackType.bug, FeedbackType.report]),
      );
    });

    test('admins see the count of Report feedback, not the items', () async {
      await seedFeedback();
      signInAs(demoUserId, role: UserRole.admin);
      final inbox = await moderation.feedback();
      expect(inbox.items.map((f) => f.item.type), [FeedbackType.bug]);
      expect(inbox.countsByType[FeedbackType.report], 1);
      final report = backend.safety.feedback.firstWhere(
        (f) => f.type == FeedbackType.report,
      );
      await expectLater(
        moderation.updateFeedback(report.id, status: FeedbackStatus.read),
        throwsA(isA<NotFoundFailure>()),
      );
    });

    test('InboxCubit marks an item Planned in place', () async {
      await seedFeedback();
      signInAs(demoUserId, role: UserRole.moderator);
      final cubit = InboxCubit(moderation);
      addTearDown(cubit.close);
      await cubit.load();
      final bug = cubit.state.inbox.items.firstWhere(
        (f) => f.item.type == FeedbackType.bug,
      );
      await cubit.setStatus(bug.item.id, FeedbackStatus.planned);
      expect(
        cubit.state.inbox.items
            .firstWhere((f) => f.item.id == bug.item.id)
            .item
            .status,
        FeedbackStatus.planned,
      );
      // The student sees it in their own list.
      signInAs(demoUserId);
      final mine = await MockFeedbackRepository(backend).mine();
      expect(
        mine.firstWhere((i) => i.id == bug.item.id).status,
        FeedbackStatus.planned,
      );
    });
  });

  group('cubits', () {
    setUp(() => signInAs(demoUserId, role: UserRole.moderator));

    test('QueueCubit loads open reports and switches to closed', () async {
      final cubit = QueueCubit(moderation);
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.status, LoadStatus.loaded);
      expect(cubit.state.items, isNotEmpty);
      await cubit.showClosed(closed: true);
      expect(cubit.state.closed, isTrue);
      expect(cubit.state.items, isEmpty);
    });

    test('QueueCubit shows the failure for a student', () async {
      signInAs(demoUserId);
      final cubit = QueueCubit(moderation);
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.status, LoadStatus.failure);
    });

    test('ReportDetailCubit acts once and keeps the result', () async {
      final report = addReport(QueueReason.spam);
      final cubit = ReportDetailCubit(moderation, report.id);
      addTearDown(cubit.close);
      await cubit.load();
      expect(cubit.state.detail!.report.state, ReportState.inReview);
      await cubit.act(ModeratorAction.warn, note: 'Rule 3');
      expect(cubit.state.result!.consequence, 'warn');
      expect(backend.safety.actions.last.note, 'Rule 3');
    });

    test('ReportDetailCubit shows an action failure and stays open', () async {
      final report = addReport(QueueReason.spam);
      final cubit = ReportDetailCubit(moderation, report.id);
      addTearDown(cubit.close);
      await cubit.load();
      await cubit.act(ModeratorAction.approve);
      expect(cubit.state.result, isNull);
      expect(cubit.state.actionFailure, isA<ValidationFailure>());
      expect(cubit.state.acting, isFalse);
    });
  });

  group('live', () {
    late FakeServer server;
    late LiveModerationRepository live;

    setUp(() {
      server = FakeServer();
      live = LiveModerationRepository(server.signedIn().api);
    });

    test('reads the queue', () async {
      server.routes['GET /admin/reports'] = (_) => ok({
        'items': [
          {
            'id': 'r1',
            'targetType': 'post',
            'targetId': 'p1',
            'reason': 'bullying',
            'priority': 0,
            'status': 'in_review',
            'createdAt': '2026-11-13T08:00:00Z',
            'aimedAt': 'me',
            'targetReportCount': 3,
            'target': {'text': 'mean words'},
            'owner': {
              'id': 'u2',
              'username': 'sam',
              'name': 'Sam',
              'status': 'restricted',
            },
          },
        ],
        'nextPage': 1,
      });
      final page = await live.queue(closed: true, page: 2);
      expect(server.sent.single.query, {'status': 'closed', 'page': '2'});
      final r = page.items.single;
      expect(r.reason, QueueReason.bullying);
      expect(r.state, ReportState.inReview);
      expect(r.preview, 'mean words');
      expect(r.targetReportCount, 3);
      expect(r.owner!.username, 'sam');
      expect(r.ownerStatus, 'restricted');
      expect(page.nextPage, 1);
    });

    test('sends an action with its days and note', () async {
      server.routes['POST /admin/reports/r%201/actions'] = (_) =>
          ok({'resolved': 2, 'consequence': 'restrict'});
      final result = await live.act(
        'r 1',
        ModeratorAction.restrict,
        durationDays: 7,
        note: ' Rule 2 ',
      );
      expect(server.sent.single.json, {
        'action': 'restrict',
        'durationDays': 7,
        'note': 'Rule 2',
      });
      expect(result.resolved, 2);
      expect(result.consequence, 'restrict');
    });

    test('reads review-time stats', () async {
      server.routes['GET /admin/reports/stats'] = (_) => ok({
        'byPriority': [
          {
            'priority': 0,
            'targetMinutes': 1440,
            'received': 4,
            'reviewed': 3,
            'withinTarget': 2,
            'open': 1,
            'firstReviewMinutes': {'median': 30, 'p90': 2000},
            'oldestOpenMinutes': 90,
          },
        ],
      });
      final row = (await live.stats()).single;
      expect(row.medianMinutes, 30);
      expect(row.p90Minutes, 2000);
      expect(formatMinutes(row.p90Minutes), '33 h');
      expect(formatMinutes(row.oldestOpenMinutes), '2 h');
    });

    test('reads the feedback inbox with counts and the sender', () async {
      server.routes['GET /admin/feedback'] = (_) => ok({
        'items': [
          {
            'id': 'f1',
            'type': 'idea',
            'text': 'x',
            'status': 'read',
            'createdAt': '2026-11-13T08:00:00Z',
            'context': {'route': '/home', 'bad': 3},
            'tags': ['ux'],
            'screenshotMediaId': 'm1',
            'user': {'id': 'u3', 'username': 'lee'},
          },
        ],
        'counts': {
          'byType': {'idea': 1, 'report': 4},
        },
      });
      final inbox = await live.feedback(type: FeedbackType.idea);
      expect(server.sent.single.query['type'], 'idea');
      final f = inbox.items.single;
      expect(f.context, {'route': '/home'});
      expect(f.tags, ['ux']);
      expect(f.hasScreenshot, isTrue);
      expect(f.from!.username, 'lee');
      expect(inbox.countsByType[FeedbackType.report], 4);
    });
  });
}
