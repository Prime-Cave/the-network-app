import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/auth/data/user_json.dart';
import 'package:the_network_app/features/posts/data/live_post_repository.dart';
import 'package:the_network_app/features/posts/domain/post.dart';
import 'package:the_network_app/features/profile/domain/user_profile.dart';
import 'package:the_network_app/features/safety/data/live_safety_repository.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';

import '../../fake_server.dart';

void main() {
  late FakeServer server;
  late LiveSafetyRepository safety;

  setUp(() {
    server = FakeServer();
    safety = LiveSafetyRepository(server.signedIn().api);
  });

  test('downloads the word list once a session', () async {
    server.routes['GET /moderation/wordlist'] = (_) => ok({
      'version': 'abc123',
      'words': ['stupid', 'idiot'],
      'phrases': ['kil yourself'],
    });

    final list = await safety.getWordList();
    await safety.getWordList();

    expect(server.calls, ['GET /moderation/wordlist']);
    expect(list.version, 'abc123');
    expect(list.flags("you're so stupid"), isTrue);
    expect(list.flags('kill yourself'), isTrue);
  });

  test('tries the word list again after a failure', () async {
    server.routes['GET /moderation/wordlist'] = (_) => failWith(500, 'boom');
    await expectLater(safety.getWordList(), throwsA(isA<Failure>()));
    server.routes['GET /moderation/wordlist'] = (_) => ok({
      'version': 'v',
      'words': ['x'],
      'phrases': <String>[],
    });
    expect((await safety.getWordList()).words, {'x'});
  });

  test('sends a bullying report with who it is aimed at and Block', () async {
    server.routes['POST /reports'] = (_) => ok({
      'reportId': 'r1',
      'reviewWithinHours': 24,
      'blocked': true,
      'hidden': true,
    });

    final receipt = await safety.report(
      const ReportRequest(
        target: ReportTarget.post,
        targetId: 'p1',
        reason: ReportReason.bullying,
        aimedAt: AimedAt.someoneIKnow,
        block: true,
        hideAuthor: true,
      ),
    );

    expect(server.sent.single.json, {
      'targetType': 'post',
      'targetId': 'p1',
      'reason': 'bullying',
      'aimedAt': 'someone_i_know',
      'block': true,
      'hideAuthor': true,
    });
    expect(
      receipt,
      const ReportReceipt(
        reportId: 'r1',
        reviewWithinHours: 24,
        blocked: true,
        hidden: true,
      ),
    );
  });

  test(
    'sends details for Something else and the server names for targets',
    () async {
      server.routes['POST /reports'] = (_) => ok({'reportId': 'r2'});

      final receipt = await safety.report(
        const ReportRequest(
          target: ReportTarget.compassOutput,
          targetId: 'c1',
          reason: ReportReason.other,
          details: '  Gave a wrong deadline ',
          // Ignored without bullying.
          aimedAt: AimedAt.me,
        ),
      );

      expect(server.sent.single.json, {
        'targetType': 'compass_output',
        'targetId': 'c1',
        'reason': 'other',
        'details': 'Gave a wrong deadline',
      });
      expect(receipt.reviewWithinHours, 48);
    },
  );

  test('logging a nudge never throws', () async {
    server.routes['POST /moderation/nudges'] = (_) => failWith(500, 'down');
    await safety.logNudge(NudgeOutcome.sentForReview, NudgeSource.server);
    expect(server.sent.single.json, {
      'outcome': 'sent_for_review',
      'source': 'server',
    });
  });

  test('a flagged post comes back as a nudge failure', () async {
    final posts = LivePostRepository(server.signedIn().api);
    server.routes['POST /posts'] = (_) =>
        failWith(422, nudgeMessage, code: 'nudge');
    await expectLater(
      posts.createPost(const NewPost(text: 'mean words')),
      throwsA(isA<ValidationFailure>().having((f) => f.code, 'code', 'nudge')),
    );
    server.routes['POST /posts'] = (_) => ok({
      'post': {
        'id': 'p9',
        'author': {'id': 'u1', 'username': 'ada', 'name': 'Ada'},
        'text': 'mean words',
        'status': 'held',
        'createdAt': '2026-11-12T10:00:00.000Z',
      },
      'status': 'held',
      'reason': 'review',
    });
    final created = await posts.createPost(
      const NewPost(text: 'mean words', sendForReview: true),
    );
    expect(server.sent.last.json, {
      'text': 'mean words',
      'sendForReview': true,
    });
    expect(created.held, isTrue);
    expect(created.reason, 'review');
  });

  test('reads the role from /me', () {
    final me = userProfileFromJson({...meJson(), 'role': 'moderator'});
    expect(me.role, UserRole.moderator);
    expect(me.isModerator, isTrue);
    expect(userProfileFromJson(meJson()).isModerator, isFalse);
  });
}
