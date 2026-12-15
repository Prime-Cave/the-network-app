import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/core/error/failure.dart';
import 'package:the_network_app/features/posts/data/mock_post_repository.dart';
import 'package:the_network_app/features/profile/data/mock_profile_repository.dart';
import 'package:the_network_app/features/safety/data/mock_safety_repository.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;
  late MockSafetyRepository safety;
  late MockPostRepository posts;

  setUp(() {
    backend = createBackend(now: DateTime(2026, 11, 11, 12));
    safety = MockSafetyRepository(backend);
    posts = MockPostRepository(backend);
  });

  Future<List<String>> feedIds() async =>
      (await posts.getFeed()).items.map((p) => p.id).toList();

  test('reporting a post hides it from me at once', () async {
    expect(await feedIds(), contains('p_6'));
    final receipt = await safety.report(
      const ReportRequest(
        target: ReportTarget.post,
        targetId: 'p_6',
        reason: ReportReason.spam,
      ),
    );
    expect(receipt.reviewWithinHours, 48);
    expect(receipt.blocked, isFalse);
    expect(await feedIds(), isNot(contains('p_6')));
    expect(backend.safety.reports.last.reporterId, demoUserId);
  });

  test('bullying with Block on blocks them: their profile is gone', () async {
    final receipt = await safety.report(
      const ReportRequest(
        target: ReportTarget.post,
        targetId: 'p_6',
        reason: ReportReason.bullying,
        aimedAt: AimedAt.me,
        block: true,
        hideAuthor: true,
      ),
    );
    expect(receipt.blocked, isTrue);
    expect(receipt.hidden, isTrue);
    expect(receipt.reviewWithinHours, 24);
    expect(backend.isBlockedEitherWay(demoUserId, 'u_maria'), isTrue);
    // Maria can't open my profile any more.
    backend.currentUserId = 'u_maria';
    await expectLater(
      MockProfileRepository(backend).getProfile(demoUserId),
      throwsA(isA<NotFoundFailure>()),
    );
  });

  test('Hide their posts without Block mutes the author', () async {
    final receipt = await safety.report(
      const ReportRequest(
        target: ReportTarget.user,
        targetId: 'u_kennys',
        reason: ReportReason.bullying,
        aimedAt: AimedAt.someoneIKnow,
        hideAuthor: true,
      ),
    );
    expect(receipt.blocked, isFalse);
    expect(receipt.hidden, isTrue);
    expect(await feedIds(), isNot(contains('p_5')));
  });

  test('Something else needs a few words', () async {
    await expectLater(
      safety.report(
        const ReportRequest(
          target: ReportTarget.user,
          targetId: 'u_kenny',
          reason: ReportReason.other,
          details: 'x',
        ),
      ),
      throwsA(isA<ValidationFailure>()),
    );
  });

  test(
    "can't report my own post, and a retry returns the same report",
    () async {
      await expectLater(
        safety.report(
          const ReportRequest(
            target: ReportTarget.post,
            targetId: 'p_1',
            reason: ReportReason.spam,
          ),
        ),
        throwsA(isA<ValidationFailure>()),
      );
      const request = ReportRequest(
        target: ReportTarget.user,
        targetId: 'u_kenny',
        reason: ReportReason.spam,
      );
      final a = await safety.report(request);
      final b = await safety.report(request);
      expect(b.reportId, a.reportId);
    },
  );

  test('logs nudges', () async {
    await safety.logNudge(NudgeOutcome.edited, NudgeSource.device);
    expect(backend.safety.nudges.single, (
      NudgeOutcome.edited,
      NudgeSource.device,
    ));
  });
}
