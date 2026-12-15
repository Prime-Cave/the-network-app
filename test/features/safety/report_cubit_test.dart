import 'package:flutter_test/flutter_test.dart';
import 'package:the_network_app/core/data/mock_backend.dart';
import 'package:the_network_app/features/safety/data/mock_safety_repository.dart';
import 'package:the_network_app/features/safety/domain/safety.dart';
import 'package:the_network_app/features/safety/presentation/report_cubit.dart';

import '../../helpers.dart';

void main() {
  late MockBackend backend;

  ReportCubit create({
    ReportTarget target = ReportTarget.post,
    String id = 'p_6',
    bool hasOwner = true,
  }) {
    final cubit = ReportCubit(
      safety: MockSafetyRepository(backend),
      target: target,
      targetId: id,
      hasOwner: hasOwner,
    );
    addTearDown(cubit.close);
    return cubit;
  }

  setUp(() => backend = createBackend(now: DateTime(2026, 11, 11, 12)));

  test('Next is off until a reason is picked', () async {
    final cubit = create();
    await cubit.next();
    expect(cubit.state.step, ReportStep.reason);
    expect(backend.safety.reports.length, 2); // only the seeded ones
  });

  test('plain reasons send at once', () async {
    final cubit = create()..chooseReason(ReportReason.hate);
    await cubit.next();
    expect(cubit.state.step, ReportStep.done);
    expect(cubit.state.receipt!.reviewWithinHours, 48);
    expect(backend.safety.reports.last.reason.apiName, 'hate');
  });

  test('bullying asks who it is aimed at, with Block and Hide on', () async {
    final cubit = create()..chooseReason(ReportReason.bullying);
    await cubit.next();
    expect(cubit.state.step, ReportStep.bullying);
    expect(cubit.state.block, isTrue);
    expect(cubit.state.hideAuthor, isTrue);
    cubit.setAimedAt(AimedAt.group);
    await cubit.send();
    expect(cubit.state.step, ReportStep.done);
    expect(cubit.state.receipt!.blocked, isTrue);
    expect(backend.safety.reports.last.aimedAt, 'group');
  });

  test('turning Block off still hides their posts', () async {
    final cubit = create()..chooseReason(ReportReason.bullying);
    await cubit.next();
    cubit.setBlock(false);
    await cubit.send();
    expect(cubit.state.receipt!.blocked, isFalse);
    expect(cubit.state.receipt!.hidden, isTrue);
    expect(backend.safety.isMuted(demoUserId, 'u_maria'), isTrue);
  });

  test('Something else needs 3 to 500 characters; Back returns', () async {
    final cubit = create()..chooseReason(ReportReason.other);
    await cubit.next();
    expect(cubit.state.step, ReportStep.details);
    cubit.setDetails('no');
    expect(cubit.state.detailsOk, isFalse);
    await cubit.send();
    expect(cubit.state.step, ReportStep.details);
    cubit.back();
    expect(cubit.state.step, ReportStep.reason);
    cubit
      ..chooseReason(ReportReason.other)
      ..setDetails('Pretending to be a lecturer');
    await cubit.next();
    await cubit.send();
    expect(cubit.state.step, ReportStep.done);
    expect(backend.safety.reports.last.details, 'Pretending to be a lecturer');
  });

  test('a group has no one to block', () async {
    final cubit = create(target: ReportTarget.group, id: 'g1', hasOwner: false)
      ..chooseReason(ReportReason.bullying);
    await cubit.next();
    await cubit.send();
    expect(cubit.state.receipt!.blocked, isFalse);
  });

  test('a failure keeps the sheet open with the message', () async {
    backend.offline = true;
    final cubit = create()..chooseReason(ReportReason.spam);
    await cubit.next();
    expect(cubit.state.step, ReportStep.reason);
    expect(cubit.state.failure, isNotNull);
    expect(cubit.state.sending, isFalse);
  });
}
